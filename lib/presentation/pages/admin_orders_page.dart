import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../services/order_workflow_gateway.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  late Stream<List<Pedido>> _ordersStream;
  _OrderFilter _filter = _OrderFilter.todos;
  final Set<String> _updatingOrderIds = {};

  @override
  void initState() {
    super.initState();
    _ordersStream = _watchOrders();
  }

  Stream<List<Pedido>> _watchOrders() =>
      getIt<PedidoRepository>().observarTodos().map(
        (orders) =>
            List<Pedido>.of(orders)
              ..sort((first, second) => second.fecha.compareTo(first.fecha)),
      );

  void _refresh() {
    setState(() => _ordersStream = _watchOrders());
  }

  Future<void> _updateOrderStatus(Pedido order, EstadoPedido status) async {
    if (order.estado == status || _updatingOrderIds.contains(order.id)) return;

    setState(() => _updatingOrderIds.add(order.id));
    try {
      await getIt<OrderWorkflowGateway>().actualizarEstadoPedido(
        orderId: order.id,
        status: status.wireValue,
      );
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Estado actualizado: ${_statusLabel(status).label}'),
        ),
      );
      _refresh();
    } catch (error, stackTrace) {
      debugPrint(
        'No se pudo actualizar el estado del pedido ${order.id}: '
        '$error\n$stackTrace',
      );
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo actualizar el estado del pedido. Intentá nuevamente.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingOrderIds.remove(order.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Gestionar pedidos'),
        leading: IconButton(
          onPressed: () => context.go('/admin'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Actualizar pedidos',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: StreamBuilder<List<Pedido>>(
        stream: _ordersStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('No pudimos cargar los pedidos.'));
          }
          return _buildOrders(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildOrders(List<Pedido> orders) {
    final filtered = orders.where(_matchesFilter).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        const Text(
          'Pedidos',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Consultá el estado de cada compra y sus detalles.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 18),
        _buildFilters(),
        const SizedBox(height: 18),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No hay pedidos en este estado.')),
          )
        else
          ...filtered.map(
            (order) => _OrderAdminCard(
              order: order,
              onDetails: () => _showDetails(order),
              onStatusChanged: (status) => _updateOrderStatus(order, status),
              isUpdating: _updatingOrderIds.contains(order.id),
            ),
          ),
      ],
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _filterChip('Todos', _OrderFilter.todos),
          _filterChip('Pendientes de pago', _OrderFilter.pendientes),
          _filterChip('En preparación', _OrderFilter.preparacion),
          _filterChip('Listos', _OrderFilter.enviados),
          _filterChip('Entregados', _OrderFilter.entregados),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _OrderFilter filter) {
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = filter),
        selectedColor: const Color(0xFFB9573F),
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF6D5D52),
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Colors.white,
        side: BorderSide.none,
      ),
    );
  }

  bool _matchesFilter(Pedido order) {
    switch (_filter) {
      case _OrderFilter.todos:
        return true;
      case _OrderFilter.pendientes:
        return order.estado == EstadoPedido.pendiente;
      case _OrderFilter.preparacion:
        return order.estado == EstadoPedido.confirmado ||
            order.estado == EstadoPedido.preparado;
      case _OrderFilter.enviados:
        return order.estado == EstadoPedido.enviado;
      case _OrderFilter.entregados:
        return order.estado == EstadoPedido.entregado;
    }
  }

  Future<void> _showDetails(Pedido order) async {
    final results = await Future.wait([
      getIt<DetallePedidoRepository>().obtenerPorPedido(order.id),
      getIt<ClienteRepository>().obtenerPorId(order.clienteId),
      getIt<EntregaRepository>().obtenerPorPedido(order.id),
    ]);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF9F5EF),
      builder: (context) => _OrderDetailsSheet(
        order: order,
        details: results[0] as List<DetallePedido>,
        client: results[1] as Cliente?,
        delivery: results[2] as Entrega?,
      ),
    );
  }
}

enum _OrderFilter { todos, pendientes, preparacion, enviados, entregados }

class _OrderAdminCard extends StatelessWidget {
  const _OrderAdminCard({
    required this.order,
    required this.onDetails,
    required this.onStatusChanged,
    required this.isUpdating,
  });

  final Pedido order;
  final VoidCallback onDetails;
  final ValueChanged<EstadoPedido> onStatusChanged;
  final bool isUpdating;

  @override
  Widget build(BuildContext context) {
    final status = _statusLabel(order.estado);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                color: Color(0xFFB9573F),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _orderNumber(order.id),
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(label: status.label, color: status.color),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1),
          ),
          _DataRow(label: 'Fecha', value: _formatDate(order.fecha)),
          const SizedBox(height: 7),
          _DataRow(label: 'Cliente', value: order.clienteId),
          const SizedBox(height: 7),
          _DataRow(label: 'Stock', value: order.stockStatusLabel),
          const SizedBox(height: 7),
          _DataRow(
            label: 'Total',
            value: '\$${order.total.toStringAsFixed(2)}',
            emphasized: true,
          ),
          const SizedBox(height: 14),
          if (_orderStatusOptions(order.estado).length == 1)
            _DataRow(label: 'Estado del pedido', value: status.label)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estado del pedido',
                  style: TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<EstadoPedido>(
                  key: ValueKey('${order.id}-${order.estado.name}'),
                  initialValue: order.estado,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    for (final status in _orderStatusOptions(order.estado))
                      DropdownMenuItem(
                        value: status,
                        child: Text(_statusLabel(status).label),
                      ),
                  ],
                  onChanged: isUpdating
                      ? null
                      : (status) {
                          if (status != null) onStatusChanged(status);
                        },
                ),
                if (isUpdating) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(
                    color: Color(0xFFB9573F),
                    minHeight: 2,
                  ),
                ],
              ],
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: onDetails,
              icon: const Icon(Icons.visibility_outlined, size: 17),
              label: const Text('Ver detalles'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFB9573F),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderDetailsSheet extends StatelessWidget {
  const _OrderDetailsSheet({
    required this.order,
    required this.details,
    required this.client,
    required this.delivery,
  });

  final Pedido order;
  final List<DetallePedido> details;
  final Cliente? client;
  final Entrega? delivery;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Detalle ${_orderNumber(order.id)}',
                    style: const TextStyle(
                      color: Color(0xFF30251F),
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailSection(
              title: 'Cliente',
              child: Text(
                client == null
                    ? order.clienteId
                    : '${client!.nombre} ${client!.apellido}'.trim(),
                style: const TextStyle(
                  color: Color(0xFF30251F),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _DetailSection(
              title: 'Productos',
              child: Column(
                children: [
                  for (final detail in details)
                    _DataRow(
                      label: '${detail.cantidad} x ${detail.productoId}',
                      value: '\$${detail.total.toStringAsFixed(2)}',
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _DetailSection(
              title: 'Estado del pedido',
              child: Text(
                order.estado.label,
                style: const TextStyle(
                  color: Color(0xFFB9573F),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _DetailSection(
              title: 'Stock',
              child: Text(
                order.stockStatusLabel,
                style: const TextStyle(
                  color: Color(0xFF30251F),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _DetailSection(
              title: 'Entrega',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    delivery == null
                        ? 'Sin entrega asignada'
                        : 'Entrega asignada',
                    style: const TextStyle(
                      color: Color(0xFF30251F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (delivery?.fechaEstimada != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Estimada: ${_formatDateTime(delivery!.fechaEstimada!)}',
                      style: const TextStyle(color: Color(0xFF87766A)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF30251F),
                borderRadius: BorderRadius.circular(16),
              ),
              child: _DataRow(
                label: 'Total',
                value: '\$${order.total.toStringAsFixed(2)}',
                light: true,
                emphasized: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF87766A),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        child,
      ],
    ),
  );
}

class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.label,
    required this.value,
    this.light = false,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool light;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: light ? const Color(0xFFE7D9CB) : const Color(0xFF87766A),
            fontSize: emphasized ? 16 : 12,
          ),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          color: light ? const Color(0xFFE6A15C) : const Color(0xFF30251F),
          fontSize: emphasized ? 18 : 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

({String label, Color color}) _statusLabel(EstadoPedido status) => (
  label: status.label,
  color: switch (status) {
    EstadoPedido.pendiente => const Color(0xFFE6A15C),
    EstadoPedido.confirmado ||
    EstadoPedido.preparado => const Color(0xFFB9573F),
    EstadoPedido.enviado => const Color(0xFF4A78A8),
    EstadoPedido.entregado => const Color(0xFF3A8D68),
    EstadoPedido.cancelado => const Color(0xFFB84343),
  },
);

String _orderNumber(String id) => id.replaceFirst('pedido-', 'Pedido #');

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _formatDateTime(DateTime date) =>
    '${_formatDate(date)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

List<EstadoPedido> _orderStatusOptions(EstadoPedido status) {
  return switch (status) {
    EstadoPedido.pendiente => [
      EstadoPedido.pendiente,
      EstadoPedido.confirmado,
      EstadoPedido.cancelado,
    ],
    EstadoPedido.confirmado => [
      EstadoPedido.confirmado,
      EstadoPedido.preparado,
      EstadoPedido.cancelado,
    ],
    EstadoPedido.preparado => [
      EstadoPedido.preparado,
      EstadoPedido.enviado,
      EstadoPedido.cancelado,
    ],
    EstadoPedido.enviado => [
      EstadoPedido.enviado,
      EstadoPedido.entregado,
      EstadoPedido.cancelado,
    ],
    EstadoPedido.entregado => [EstadoPedido.entregado],
    EstadoPedido.cancelado => [EstadoPedido.cancelado],
  };
}
