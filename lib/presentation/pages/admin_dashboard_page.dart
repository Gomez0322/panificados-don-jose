import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../data/seed/catalog_seeder.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../cubits/auth/auth_cubit.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late final Future<_DashboardData> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _loadDashboard();
  }

  Future<_DashboardData> _loadDashboard() async {
    await getIt<CatalogSeeder>().sembrarSiHaceFalta();
    final results = await Future.wait([
      getIt<FacturaRepository>().obtenerPorEstado(EstadoFactura.pagada),
      getIt<ProductoRepository>().obtenerTodos(),
      getIt<StockRepository>().obtenerTodos(),
      getIt<PedidoRepository>().obtenerTodos(),
    ]);

    final paidInvoices = results[0] as List<Factura>;
    final products = results[1] as List<Producto>;
    final stock = results[2] as List<Stock>;
    final allOrders = List<Pedido>.of(results[3] as List<Pedido>);
    final pendingOrders = allOrders
        .where((order) => order.estado == EstadoPedido.pendiente)
        .length;
    final productById = {for (final product in products) product.id: product};

    final lowStock = <LowStockItem>[];
    for (final item in stock) {
      final product = productById[item.productoId];
      if (product != null &&
          item.cantidadRealmenteDisponible <= product.stockMinimo) {
        lowStock.add(LowStockItem(product: product, stock: item));
      }
    }

    final today = DateTime.now();
    final salesToday = paidInvoices
        .where(
          (invoice) =>
              invoice.fecha.year == today.year &&
              invoice.fecha.month == today.month &&
              invoice.fecha.day == today.day,
        )
        .fold<double>(0, (total, invoice) => total + invoice.total);

    allOrders.sort((first, second) => second.fecha.compareTo(first.fecha));
    return _DashboardData(
      salesToday: salesToday,
      pendingOrders: pendingOrders,
      lowStock: lowStock,
      latestOrders: allOrders.take(5).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Dashboard'),
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () {
              context.read<AuthCubit>().logout();
              context.go('/login?redirect=/admin');
            },
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: FutureBuilder<_DashboardData>(
        future: _dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('No pudimos cargar el dashboard.'));
          }
          return _buildDashboard(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildDashboard(_DashboardData data) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const Text(
          'Resumen del negocio',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Una mirada rápida a la operación de hoy.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 22),
        OutlinedButton.icon(
          onPressed: () => context.go('/admin/productos'),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Gestionar productos'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.go('/admin/categorias'),
          icon: const Icon(Icons.category_outlined),
          label: const Text('Gestionar categorías'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.go('/admin/pedidos'),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Gestionar pedidos'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.go('/admin/clientes'),
          icon: const Icon(Icons.people_outline),
          label: const Text('Gestionar clientes'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.go('/admin/stock'),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Gestionar stock'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Ventas del día',
                value: '\$${data.salesToday.toStringAsFixed(2)}',
                icon: Icons.trending_up,
                color: const Color(0xFFB9573F),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                title: 'Pedidos pendientes',
                value: '${data.pendingOrders}',
                icon: Icons.pending_actions,
                color: const Color(0xFFE6A15C),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _DashboardSection(
          title: 'Productos con poco stock',
          icon: Icons.inventory_2_outlined,
          child: data.lowStock.isEmpty
              ? const _EmptySection(
                  text: 'No hay productos por debajo del stock mínimo.',
                )
              : Column(
                  children: [
                    for (final item in data.lowStock) _LowStockRow(item: item),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        _DashboardSection(
          title: 'Últimos pedidos',
          icon: Icons.receipt_long_outlined,
          child: data.latestOrders.isEmpty
              ? const _EmptySection(text: 'Todavía no hay pedidos registrados.')
              : Column(
                  children: [
                    for (final order in data.latestOrders)
                      _LatestOrderRow(order: order),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        const _AuditLogSection(),
      ],
    );
  }
}

class _AuditLogSection extends StatelessWidget {
  const _AuditLogSection();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AuditEvent>>(
      stream: getIt<AuditLogRepository>().observarUltimos(limite: 20),
      builder: (context, snapshot) {
        Widget content;
        if (snapshot.hasError) {
          content = const _EmptySection(
            text: 'No se pudo cargar la auditoría. Revisá los permisos.',
          );
        } else if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          content = const LinearProgressIndicator(
            color: Color(0xFFB9573F),
            minHeight: 2,
          );
        } else if ((snapshot.data ?? const []).isEmpty) {
          content = const _EmptySection(text: 'Todavía no hay eventos.');
        } else {
          content = Column(
            children: [
              for (final event in snapshot.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.accion
                            .replaceAll('.', ' · ')
                            .replaceAll('_', ' '),
                        style: const TextStyle(
                          color: Color(0xFF30251F),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_auditTimestamp(event.timestamp)} · ${event.entidadId}',
                        style: const TextStyle(
                          color: Color(0xFF87766A),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Actor: ${event.actorUid}',
                        style: const TextStyle(
                          color: Color(0xFF87766A),
                          fontSize: 11,
                        ),
                      ),
                      if (event.detalle.isNotEmpty)
                        Text(
                          jsonEncode(event.detalle),
                          style: const TextStyle(
                            color: Color(0xFF6D5D52),
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        }

        return _DashboardSection(
          title: 'Auditoría reciente',
          icon: Icons.fact_check_outlined,
          child: content,
        );
      },
    );
  }
}

String _auditTimestamp(DateTime timestamp) =>
    '${timestamp.day.toString().padLeft(2, '0')}/${timestamp.month.toString().padLeft(2, '0')} '
    '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';

class _DashboardData {
  const _DashboardData({
    required this.salesToday,
    required this.pendingOrders,
    required this.lowStock,
    required this.latestOrders,
  });

  final double salesToday;
  final int pendingOrders;
  final List<LowStockItem> lowStock;
  final List<Pedido> latestOrders;
}

class LowStockItem {
  const LowStockItem({required this.product, required this.stock});

  final Producto product;
  final Stock stock;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 132,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(color: Color(0xFF87766A), fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardSection extends StatelessWidget {
  const _DashboardSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFB9573F), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF30251F),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _LowStockRow extends StatelessWidget {
  const _LowStockRow({required this.item});

  final LowStockItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              item.product.nombre,
              style: const TextStyle(
                color: Color(0xFF30251F),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '${item.stock.cantidadRealmenteDisponible} disponibles',
            style: const TextStyle(
              color: Color(0xFFB84343),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestOrderRow extends StatelessWidget {
  const _LatestOrderRow({required this.order});

  final Pedido order;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              order.id.replaceFirst('pedido-', 'Pedido #'),
              style: const TextStyle(
                color: Color(0xFF30251F),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '\$${order.total.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Color(0xFFB9573F),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 10),
          _StatusText(status: order.estado),
        ],
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  const _StatusText({required this.status});

  final EstadoPedido status;

  @override
  Widget build(BuildContext context) => Text(
    status.label,
    style: const TextStyle(color: Color(0xFF87766A), fontSize: 12),
  );
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: Color(0xFF87766A), fontSize: 13),
  );
}
