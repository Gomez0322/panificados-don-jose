import 'package:bloc_test/bloc_test.dart';
import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/presentation/cubits/checkout/checkout_cubit.dart';
import 'package:don_jose/presentation/cubits/checkout/checkout_state.dart';
import 'package:don_jose/presentation/services/order_workflow_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes/fake_order_workflow_gateway.dart';
import 'support/fakes/fake_url_opener.dart';
import 'support/in_memory/in_memory_metodo_pago_repository.dart';
import 'support/in_memory/in_memory_pedido_repository.dart';

Pedido buildOrder({
  EstadoPedido estado = EstadoPedido.pendiente,
  PagoPedido? pago,
}) {
  return Pedido(
    id: 'order1',
    clienteId: 'client1',
    fecha: DateTime(2026, 11, 29),
    estado: estado,
    total: 100,
    direccionId: 'addr1',
    pago: pago,
  );
}

PagoPedido mpPago(EstadoPago estado, {String? paymentId}) => PagoPedido(
  metodo: MetodoPagoPedido.mercadopago,
  estado: estado,
  monto: 100,
  mpPaymentId: paymentId,
);

void main() {
  late InMemoryPedidoRepository orders;
  late FakeOrderWorkflowGateway workflow;
  late FakeUrlOpener opener;
  late CheckoutCubit cubit;

  CheckoutCubit buildCubit() => CheckoutCubit(
    pedidos: orders,
    metodosPago: InMemoryMetodoPagoRepository(),
    workflow: workflow,
    urlOpener: opener,
  );

  setUp(() {
    orders = InMemoryPedidoRepository();
    workflow = FakeOrderWorkflowGateway(orders);
    opener = FakeUrlOpener();
    cubit = buildCubit();
  });

  tearDown(() => cubit.close());

  Future<void> approve({String paymentId = '1001'}) async {
    await orders.guardar(
      buildOrder(
        estado: EstadoPedido.confirmado,
        pago: mpPago(EstadoPago.approved, paymentId: paymentId),
      ),
    );
    await pumpEventQueue();
  }

  blocTest<CheckoutCubit, CheckoutState>(
    'load: carga la orden y deja lista la elección de método',
    setUp: () => orders.guardar(buildOrder()),
    build: buildCubit,
    act: (cubit) => cubit.load('order1'),
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.loading,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.ready)
          .having((s) => s.cashMethodId, 'cashMethodId', 'efectivo')
          .having((s) => s.order?.total, 'total', 100),
    ],
  );

  blocTest<CheckoutCubit, CheckoutState>(
    'load: pedido inexistente → failure notFound',
    build: buildCubit,
    act: (cubit) => cubit.load('nope'),
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.loading,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.failure)
          .having((s) => s.failure, 'failure', CheckoutFailure.notFound),
    ],
  );

  test('load: una orden ya aprobada se muestra como éxito', () async {
    await orders.guardar(
      buildOrder(
        estado: EstadoPedido.confirmado,
        pago: mpPago(EstadoPago.approved, paymentId: '1'),
      ),
    );
    await cubit.load('order1');
    expect(cubit.state.status, CheckoutStatus.success);
  });

  test('Mercado Pago: crea la preferencia, abre el checkout y espera; el webhook aprueba', () async {
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    final statuses = <CheckoutStatus>[];
    final subscription = cubit.stream.map((s) => s.status).listen(statuses.add);

    await cubit.pay();
    await pumpEventQueue();

    expect(statuses, [
      CheckoutStatus.processing,
      CheckoutStatus.redirecting,
      CheckoutStatus.awaitingConfirmation,
    ]);
    expect(workflow.preferenceRequests, ['order1']);
    expect(opener.opened.single.host, 'www.mercadopago.com.ar');

    await approve();
    expect(cubit.state.status, CheckoutStatus.success);
    expect(cubit.state.paidInCash, isFalse);

    // Un snapshot duplicado no genera más estados.
    final countAfterSuccess = statuses.length;
    await approve();
    expect(statuses.length, countAfterSuccess);
    await subscription.cancel();
  });

  test('no confía en el resultado del deep link: "success" sin pago aprobado sigue esperando', () async {
    await orders.guardar(buildOrder(pago: mpPago(EstadoPago.pending)));
    await cubit.resumeAfterReturn(orderId: 'order1', result: 'success');
    await pumpEventQueue();
    expect(cubit.state.status, CheckoutStatus.awaitingConfirmation);
    await approve();
    expect(cubit.state.status, CheckoutStatus.success);
  });

  test('deep link "failure": muestra cancelado, y una aprobación tardía igualmente confirma', () async {
    await orders.guardar(buildOrder());
    await cubit.resumeAfterReturn(orderId: 'order1', result: 'failure');
    await pumpEventQueue();
    expect(cubit.state.status, CheckoutStatus.cancelled);
    await approve();
    expect(cubit.state.status, CheckoutStatus.success);
  });

  test('deep link con pedido inexistente → failure notFound', () async {
    await cubit.resumeAfterReturn(orderId: 'nope', result: 'success');
    expect(cubit.state.status, CheckoutStatus.failure);
    expect(cubit.state.failure, CheckoutFailure.notFound);
  });

  test('rechazo: queda reintentable y el reintento no vuelve a mostrar el rechazo viejo', () async {
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    await cubit.pay();
    await pumpEventQueue();

    await orders.guardar(
      buildOrder(pago: mpPago(EstadoPago.rejected, paymentId: '1001')),
    );
    await pumpEventQueue();
    expect(cubit.state.status, CheckoutStatus.rejected);

    cubit.backToMethods();
    expect(cubit.state.status, CheckoutStatus.ready);
    await cubit.pay();
    await pumpEventQueue();
    expect(
      cubit.state.status,
      CheckoutStatus.awaitingConfirmation,
      reason: 'el snapshot viejo no pisa el nuevo intento',
    );
    expect(workflow.preferenceRequests.length, 2);

    await approve(paymentId: '1002');
    expect(cubit.state.status, CheckoutStatus.success);
  });

  test('pago en proceso (pending con payment id) → estado pending', () async {
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    await cubit.pay();
    await orders.guardar(
      buildOrder(pago: mpPago(EstadoPago.pending, paymentId: '1001')),
    );
    await pumpEventQueue();
    expect(cubit.state.status, CheckoutStatus.pending);
  });

  test(
    'reserva vencida (orden cancelada por el backend) → cancelled',
    () async {
      await orders.guardar(buildOrder());
      await cubit.load('order1');
      await cubit.pay();
      await orders.guardar(
        buildOrder(
          estado: EstadoPedido.cancelado,
          pago: mpPago(EstadoPago.cancelled),
        ),
      );
      await pumpEventQueue();
      expect(cubit.state.status, CheckoutStatus.cancelled);
    },
  );

  test(
    'cancelación del usuario durante la espera → cancelled y puede reintentar',
    () async {
      await orders.guardar(buildOrder());
      await cubit.load('order1');
      await cubit.pay();
      cubit.cancelByUser();
      expect(cubit.state.status, CheckoutStatus.cancelled);
      expect(cubit.state.canRetry, isTrue);
    },
  );

  test('no se pudo abrir el navegador → failure unavailable', () async {
    opener.result = false;
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    await cubit.pay();
    expect(cubit.state.status, CheckoutStatus.failure);
    expect(cubit.state.failure, CheckoutFailure.unavailable);
  });

  test(
    'error de red al crear la preferencia → failure network, reintentable',
    () async {
      workflow.preferenceError = const OrderWorkflowException('unavailable');
      await orders.guardar(buildOrder());
      await cubit.load('order1');
      await cubit.pay();
      expect(cubit.state.status, CheckoutStatus.failure);
      expect(cubit.state.failure, CheckoutFailure.network);
      expect(cubit.state.canRetry, isTrue);
      expect(opener.opened, isEmpty);
    },
  );

  test(
    'reserva vencida al crear la preferencia (failed-precondition) → expired',
    () async {
      workflow.preferenceError = const OrderWorkflowException(
        'failed-precondition',
      );
      await orders.guardar(buildOrder());
      await cubit.load('order1');
      await cubit.pay();
      expect(cubit.state.failure, CheckoutFailure.expired);
    },
  );

  test('efectivo: confirma el checkout sin pasarela', () async {
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    cubit.selectMethod(CheckoutMethod.efectivo);
    await cubit.pay();
    expect(workflow.finalizedCheckouts.single, (
      orderId: 'order1',
      methodId: 'efectivo',
    ));
    expect(workflow.preferenceRequests, isEmpty);
    expect(opener.opened, isEmpty);
    expect(cubit.state.status, CheckoutStatus.success);
    expect(cubit.state.paidInCash, isTrue);
  });

  test('efectivo: error del backend → failure y sin éxito', () async {
    workflow.finalizeError = const OrderWorkflowException(
      'failed-precondition',
    );
    await orders.guardar(buildOrder());
    await cubit.load('order1');
    cubit.selectMethod(CheckoutMethod.efectivo);
    await cubit.pay();
    expect(cubit.state.status, CheckoutStatus.failure);
  });

  test(
    'pay() es ignorado mientras hay una operación en curso o sin orden cargada',
    () async {
      await cubit.pay();
      expect(cubit.state.status, CheckoutStatus.initial);
      expect(workflow.preferenceRequests, isEmpty);
    },
  );

  test('CheckoutPreference solo acepta https de Mercado Pago', () {
    expect(
      CheckoutPreference.tryParse({
        'preferenceId': 'p',
        'checkoutUrl': 'https://www.mercadopago.com.ar/x',
      }),
      isNotNull,
    );
    expect(
      CheckoutPreference.tryParse({
        'preferenceId': 'p',
        'checkoutUrl': 'http://www.mercadopago.com.ar/x',
      }),
      isNull,
    );
    expect(
      CheckoutPreference.tryParse({
        'preferenceId': 'p',
        'checkoutUrl': 'https://evil.example.com/x',
      }),
      isNull,
    );
    expect(
      CheckoutPreference.tryParse({
        'preferenceId': 'p',
        'checkoutUrl': 'javascript:alert(1)',
      }),
      isNull,
    );
    expect(CheckoutPreference.tryParse('basura'), isNull);
  });
}
