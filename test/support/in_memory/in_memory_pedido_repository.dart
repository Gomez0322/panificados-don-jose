/*import 'dart:async';

import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

/// Repositorio en memoria. `guardar`/`eliminar` NO están en la interfaz de
/// producción (los pedidos los escribe el backend): aquí solo existen para que
/// los tests siembren datos o simulen lo que haría el webhook.
class InMemoryPedidoRepository implements PedidoRepository {
  final List<Pedido> _orders = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Future<Pedido?> obtenerPorId(String id) async {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  @override
  Future<List<Pedido>> obtenerTodos() async => List.unmodifiable(_orders);

  @override
  Future<List<Pedido>> obtenerPorCliente(String clienteId) async {
    return _orders.where((order) => order.clienteId == clienteId).toList();
  }

  @override
  Future<List<Pedido>> obtenerPorEstado(EstadoPedido estado) async {
    return _orders.where((order) => order.estado == estado).toList();
  }

  @override
  Stream<Pedido?> observarPorId(String id) async* {
    yield await obtenerPorId(id);
    await for (final _ in _changes.stream) {
      yield await obtenerPorId(id);
    }
  }

  @override
  Stream<List<Pedido>> observarPorCliente(String clienteId) async* {
    yield await obtenerPorCliente(clienteId);
    await for (final _ in _changes.stream) {
      yield await obtenerPorCliente(clienteId);
    }
  }

  /// Solo para tests: simula una escritura del backend.
  Future<Pedido> guardar(Pedido pedido) async {
    _orders.removeWhere((order) => order.id == pedido.id);
    _orders.add(pedido);
    _changes.add(null);
    return pedido;
  }

  Future<void> eliminar(String id) async {
    _orders.removeWhere((order) => order.id == id);
    _changes.add(null);
  }

  Future<void> limpiar() async {
    _orders.clear();
    _changes.add(null);
  }
}
*/

import 'dart:async';

import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

/// Repositorio en memoria. `guardar`/`eliminar` NO están en la interfaz de
/// producción (los pedidos los escribe el backend): aquí solo existen para que
/// los tests siembren datos o simulen lo que haría el webhook.
class InMemoryPedidoRepository implements PedidoRepository {
  final List<Pedido> _orders = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Future<Pedido?> obtenerPorId(String id) async {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  @override
  Future<List<Pedido>> obtenerTodos() async => List.unmodifiable(_orders);

  @override
  Future<List<Pedido>> obtenerPorCliente(String clienteId) async {
    return _orders.where((order) => order.clienteId == clienteId).toList();
  }

  @override
  Future<List<Pedido>> obtenerPorEstado(EstadoPedido estado) async {
    return _orders.where((order) => order.estado == estado).toList();
  }

  @override
  Stream<Pedido?> observarPorId(String id) {
    late StreamController<Pedido?> controller;
    StreamSubscription<void>? sub;

    Future<void> emitCurrent() async {
      if (!controller.isClosed) {
        controller.add(await obtenerPorId(id));
      }
    }

    controller = StreamController<Pedido?>(
      onListen: () {
        emitCurrent();
        sub = _changes.stream.listen((_) => emitCurrent());
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Stream<List<Pedido>> observarPorCliente(String clienteId) {
    late StreamController<List<Pedido>> controller;
    StreamSubscription<void>? sub;

    Future<void> emitCurrent() async {
      if (!controller.isClosed) {
        controller.add(await obtenerPorCliente(clienteId));
      }
    }

    controller = StreamController<List<Pedido>>(
      onListen: () {
        emitCurrent();
        sub = _changes.stream.listen((_) => emitCurrent());
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Stream<List<Pedido>> observarTodos() {
    late StreamController<List<Pedido>> controller;
    StreamSubscription<void>? subscription;

    Future<void> emitCurrent() async {
      if (!controller.isClosed) {
        controller.add(await obtenerTodos());
      }
    }

    controller = StreamController<List<Pedido>>(
      onListen: () {
        emitCurrent();
        subscription = _changes.stream.listen((_) => emitCurrent());
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  /// Solo para tests: simula una escritura del backend.
  Future<Pedido> guardar(Pedido pedido) async {
    _orders.removeWhere((order) => order.id == pedido.id);
    _orders.add(pedido);
    _changes.add(null);
    return pedido;
  }

  Future<void> eliminar(String id) async {
    _orders.removeWhere((order) => order.id == id);
    _changes.add(null);
  }

  Future<void> limpiar() async {
    _orders.clear();
    _changes.add(null);
  }
}
