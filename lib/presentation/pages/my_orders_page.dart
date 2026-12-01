import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../services/auth_service.dart';

class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});

  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage> {
  late final Stream<List<Pedido>> _ordersStream;

  @override
  void initState() {
    super.initState();
    final client = getIt<AuthService>().currentClient;
    _ordersStream = client == null
        ? Stream.value(const <Pedido>[])
        : getIt<PedidoRepository>().observarPorCliente(client.id);
  }

  Future<List<OrderSummary>> _loadOrderSummaries(List<Pedido> orders) async {
    final details = await Future.wait(
      orders.map(
        (order) => getIt<DetallePedidoRepository>().obtenerPorPedidoYCliente(
          order.id,
          order.clienteId,
        ),
      ),
    );

    return [
      for (var index = 0; index < orders.length; index++)
        OrderSummary(order: orders[index], details: details[index]),
    ]..sort((first, second) => second.order.fecha.compareTo(first.order.fecha));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Mis pedidos'),
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => context.go('/productos'),
            tooltip: 'Ver productos',
            icon: const Icon(Icons.storefront_outlined),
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
          if (snapshot.hasError) {
            return const Center(child: Text('No pudimos cargar tus pedidos.'));
          }
          final orders = snapshot.data ?? const <Pedido>[];
          if (orders.isEmpty) return _buildEmptyState();
          return FutureBuilder<List<OrderSummary>>(
            future: _loadOrderSummaries(orders),
            builder: (context, summariesSnapshot) {
              if (summariesSnapshot.connectionState != ConnectionState.done) {
                return const Center(child: BakeryLoadingIndicator());
              }
              if (summariesSnapshot.hasError) {
                return const Center(
                  child: Text('No pudimos cargar los detalles de tus pedidos.'),
                );
              }
              return _buildOrders(summariesSnapshot.data ?? const []);
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              color: Color(0xFFB9573F),
              size: 56,
            ),
            const SizedBox(height: 16),
            const Text(
              'Todavía no tenés pedidos',
              style: TextStyle(
                color: Color(0xFF30251F),
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tus compras confirmadas van a aparecer acá.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF87766A)),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.go('/productos'),
              child: const Text('Ver productos'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrders(List<OrderSummary> orders) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
      itemCount: orders.length,
      separatorBuilder: (context, index) => const SizedBox(height: 14),
      itemBuilder: (context, index) => _OrderCard(summary: orders[index]),
    );
  }
}

class OrderSummary {
  const OrderSummary({required this.order, required this.details});

  final Pedido order;
  final List<DetallePedido> details;
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.summary});

  final OrderSummary summary;

  @override
  Widget build(BuildContext context) {
    final order = summary.order;
    final statusColor = _statusColor(order.estado);
    final productCount = summary.details.fold<int>(
      0,
      (total, detail) => total + detail.cantidad,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  'Pedido N.º ${_shortOrderId(order.id)}',
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(
                label: _statusLabel(order.estado),
                color: statusColor,
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1),
          ),
          _OrderRow(label: 'Fecha', value: _formatDate(order.fecha)),
          const SizedBox(height: 8),
          _OrderRow(
            label: 'Productos',
            value: '$productCount ${productCount == 1 ? 'unidad' : 'unidades'}',
          ),
          const SizedBox(height: 8),
          _OrderRow(label: 'Stock', value: order.stockStatusLabel),
          const SizedBox(height: 8),
          _OrderRow(
            label: 'Total',
            value: '\$${order.total.toStringAsFixed(2)}',
            emphasized: true,
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () =>
                  context.go('/mis-pedidos/${order.id}/seguimiento'),
              icon: const Icon(Icons.location_searching, size: 17),
              label: const Text('Ver seguimiento'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFB9573F),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortOrderId(String id) => id.replaceFirst('pedido-', '#');

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _statusLabel(EstadoPedido status) => status.label;

  Color _statusColor(EstadoPedido status) {
    switch (status) {
      case EstadoPedido.cancelado:
        return const Color(0xFFB84343);
      case EstadoPedido.entregado:
        return const Color(0xFF3A8D68);
      default:
        return const Color(0xFFB9573F);
    }
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF87766A), fontSize: 13),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: const Color(0xFF30251F),
            fontSize: emphasized ? 17 : 13,
            fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
