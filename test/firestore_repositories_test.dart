import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:don_jose/data/repositories/firestore_cart_repository.dart';
import 'package:don_jose/data/repositories/firestore_pedido_repository.dart';
import 'package:don_jose/domain/entities.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> orderDoc({
  Map<String, dynamic>? pago,
  String clienteId = 'client1',
  String estado = 'pendiente',
}) => {
  'clienteId': clienteId,
  'fecha': Timestamp.fromDate(DateTime(2026, 11, 29)),
  'estado': estado,
  'total': 100,
  'direccionId': 'addr1',
  'metodoPagoId': 'mercadopago',
  'pago': ?pago,
};

void main() {
  group('FirestorePedidoRepository', () {
    late FakeFirebaseFirestore firestore;
    late FirestorePedidoRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = FirestorePedidoRepository(firestore);
    });

    test('deserializa el sub-objeto pago', () async {
      await firestore
          .collection('pedidos')
          .doc('o1')
          .set(
            orderDoc(
              pago: {
                'metodo': 'mercadopago',
                'estado': 'approved',
                'monto': 100,
                'mpPaymentId': '1001',
                'mpStatusDetail': 'accredited',
                'requiereRevision': true,
              },
            ),
          );
      final order = (await repository.obtenerPorId('o1'))!;
      expect(order.estado, EstadoPedido.pendiente);
      expect(order.total, 100);
      expect(order.pago!.metodo, MetodoPagoPedido.mercadopago);
      expect(order.pago!.estado, EstadoPago.approved);
      expect(order.pago!.aprobado, isTrue);
      expect(order.pago!.mpPaymentId, '1001');
      expect(order.pago!.requiereRevision, isTrue);
    });

    test(
      'pedidos sin pago (anteriores o recién creados) devuelven pago nulo',
      () async {
        await firestore.collection('pedidos').doc('o1').set(orderDoc());
        expect((await repository.obtenerPorId('o1'))!.pago, isNull);
      },
    );

    test(
      'lee los estados canónicos y el efecto de stock del servidor',
      () async {
        await firestore.collection('pedidos').doc('o1').set({
          ...orderDoc(estado: 'en_preparacion'),
          'stockReservationActive': false,
          'stockConsumed': true,
          'stockStatus': 'descontado',
        });

        final order = (await repository.obtenerPorId('o1'))!;

        expect(order.estado, EstadoPedido.preparado);
        expect(order.stockReservationActive, isFalse);
        expect(order.stockConsumed, isTrue);
        expect(order.stockStatusLabel, 'Stock descontado');
      },
    );

    test('valores desconocidos caen en defaults seguros', () async {
      await firestore
          .collection('pedidos')
          .doc('o1')
          .set(
            orderDoc(
              pago: {'metodo': 'raro', 'estado': 'rarisimo'},
              estado: 'otro',
            ),
          );
      final order = (await repository.obtenerPorId('o1'))!;
      expect(order.estado, EstadoPedido.pendiente);
      expect(order.pago!.estado, EstadoPago.pending);
    });

    test('obtenerPorId devuelve null si no existe', () async {
      expect(await repository.obtenerPorId('nope'), isNull);
    });

    test(
      'observarPorId emite en tiempo real cuando el backend actualiza el pago',
      () async {
        await firestore
            .collection('pedidos')
            .doc('o1')
            .set(
              orderDoc(pago: {'metodo': 'mercadopago', 'estado': 'pending'}),
            );
        final emitted = expectLater(
          repository.observarPorId('o1').map((order) => order?.pago?.estado),
          emitsInOrder([EstadoPago.pending, EstadoPago.approved]),
        );
        await Future<void>.delayed(Duration.zero);
        await firestore.collection('pedidos').doc('o1').update({
          'pago': {'metodo': 'mercadopago', 'estado': 'approved'},
          'estado': 'confirmado',
        });
        await emitted;
      },
    );

    test('observarPorCliente solo emite los pedidos del cliente', () async {
      await firestore.collection('pedidos').doc('o1').set(orderDoc());
      await firestore
          .collection('pedidos')
          .doc('o2')
          .set(orderDoc(clienteId: 'otro'));
      final orders = await repository.observarPorCliente('client1').first;
      expect(orders.map((o) => o.id), ['o1']);
    });
  });

  group('FirestoreCartRepository', () {
    late FakeFirebaseFirestore firestore;
    late FirestoreCartRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = FirestoreCartRepository(firestore);
    });

    test('guarda solo ids y cantidades en carritos/{uid}', () async {
      await repository.save('u1', [
        const CartItem(productId: 'pan', quantity: 2),
      ]);
      final data = (await firestore.collection('carritos').doc('u1').get())
          .data()!;
      expect(data['items'], [
        {'productId': 'pan', 'quantity': 2},
      ]);
      expect(data.keys.toSet(), {'items', 'updatedAt'});
    });

    test('guardar un carrito vacío elimina el documento', () async {
      await repository.save('u1', [
        const CartItem(productId: 'pan', quantity: 2),
      ]);
      await repository.save('u1', const []);
      expect(
        (await firestore.collection('carritos').doc('u1').get()).exists,
        isFalse,
      );
    });

    test(
      'watch emite los items válidos, descarta basura y limita la cantidad',
      () async {
        await firestore.collection('carritos').doc('u1').set({
          'items': [
            {'productId': 'pan', 'quantity': 500},
            {'productId': '', 'quantity': 1},
            {'productId': 'torta', 'quantity': 0},
            {'productId': 'tarta'},
            'basura',
          ],
        });
        final items = await repository.watch('u1').first;
        expect(items.length, 1);
        expect(items.single.productId, 'pan');
        expect(items.single.quantity, 99);
      },
    );

    test('watch de un carrito inexistente emite lista vacía', () async {
      expect(await repository.watch('u1').first, isEmpty);
    });
  });
}
