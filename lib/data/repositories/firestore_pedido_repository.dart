import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestorePedidoRepository implements PedidoRepository {
  FirestorePedidoRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('pedidos');

  final CollectionReference<Map<String, dynamic>> _col;

  Pedido _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Pedido(
      id: doc.id,
      clienteId: d['clienteId'] as String? ?? '',
      fecha: aFecha(d['fecha']) ?? DateTime.now(),
      estado: estadoPedidoDesdeWire(d['estado']),
      total: aDouble(d['total']),
      direccionId: d['direccionId'] as String?,
      metodoPagoId: d['metodoPagoId'] as String?,
      pago: _pagoDesdeMapa(d['pago']),
      stockReservationActive: d['stockReservationActive'] == true,
      stockConsumed: d['stockConsumed'] == true,
      stockStatus: d['stockStatus'] as String?,
    );
  }

  PagoPedido? _pagoDesdeMapa(Object? raw) {
    if (raw is! Map) return null;
    return PagoPedido(
      metodo: enumDesdeNombre(
        MetodoPagoPedido.values,
        raw['metodo'],
        MetodoPagoPedido.efectivo,
      ),
      estado: enumDesdeNombre(
        EstadoPago.values,
        raw['estado'],
        EstadoPago.pending,
      ),
      monto: aDouble(raw['monto']),
      mpPaymentId: raw['mpPaymentId'] as String?,
      mpStatusDetail: raw['mpStatusDetail'] as String?,
      requiereRevision: raw['requiereRevision'] == true,
    );
  }

  List<Pedido> _ordenados(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  @override
  Future<Pedido?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<Pedido>> obtenerTodos() async => _ordenados(await _col.get());

  @override
  Future<List<Pedido>> obtenerPorCliente(String clienteId) async {
    return _ordenados(
      await _col.where('clienteId', isEqualTo: clienteId).get(),
    );
  }

  @override
  Future<List<Pedido>> obtenerPorEstado(EstadoPedido estado) async {
    return _ordenados(
      await _col.where('estado', whereIn: estado.storedValues).get(),
    );
  }

  @override
  Stream<List<Pedido>> observarTodos() => _col.snapshots().map(_ordenados);

  @override
  Stream<Pedido?> observarPorId(String id) {
    return _col
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? _desdeDoc(doc) : null);
  }

  @override
  Stream<List<Pedido>> observarPorCliente(String clienteId) {
    return _col
        .where('clienteId', isEqualTo: clienteId)
        .snapshots()
        .map(_ordenados);
  }
}
