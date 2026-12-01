import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';

class AdminClientsPage extends StatefulWidget {
  const AdminClientsPage({super.key});

  @override
  State<AdminClientsPage> createState() => _AdminClientsPageState();
}

class _AdminClientsPageState extends State<AdminClientsPage> {
  final _searchController = TextEditingController();
  late Future<List<Cliente>> _clientsFuture;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _clientsFuture = _loadClients();
    _searchController.addListener(
      () =>
          setState(() => _query = _searchController.text.trim().toLowerCase()),
    );
  }

  Future<List<Cliente>> _loadClients() =>
      getIt<ClienteRepository>().obtenerTodos();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Gestionar clientes'),
        leading: IconButton(
          onPressed: () => context.go('/admin'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => _clientsFuture = _loadClients()),
            tooltip: 'Actualizar clientes',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Cliente>>(
        future: _clientsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('No pudimos cargar los clientes.'));
          }
          final clients = snapshot.data!.where(_matchesSearch).toList();
          return _buildClients(clients);
        },
      ),
    );
  }

  Widget _buildClients(List<Cliente> clients) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        const Text(
          'Clientes',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Consultá la información y el historial de compras.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Buscar por nombre o email',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    onPressed: _searchController.clear,
                    tooltip: 'Limpiar búsqueda',
                    icon: const Icon(Icons.close),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (clients.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text('No hay clientes que coincidan con la búsqueda.'),
            ),
          )
        else
          ...clients.map(
            (client) => _ClientCard(
              client: client,
              onView: () => _showClient(client),
              onOrders: () => _showOrders(client),
            ),
          ),
      ],
    );
  }

  bool _matchesSearch(Cliente client) {
    final searchable = '${client.nombre} ${client.apellido} ${client.email}'
        .toLowerCase();
    return searchable.contains(_query);
  }

  Future<void> _showClient(Cliente client) async {
    final result = await _loadClientData(client);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF9F5EF),
      builder: (context) =>
          _ClientDetailsSheet(data: result, showOrders: false),
    );
  }

  Future<void> _showOrders(Cliente client) async {
    final result = await _loadClientData(client);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF9F5EF),
      builder: (context) => _ClientDetailsSheet(data: result, showOrders: true),
    );
  }

  Future<_ClientData> _loadClientData(Cliente client) async {
    final results = await Future.wait([
      getIt<DireccionRepository>().obtenerPorCliente(client.id),
      getIt<PedidoRepository>().obtenerPorCliente(client.id),
    ]);
    final orders = List<Pedido>.of(results[1] as List<Pedido>)
      ..sort((first, second) => second.fecha.compareTo(first.fecha));
    return _ClientData(
      client: client,
      addresses: results[0] as List<Direccion>,
      orders: orders,
    );
  }
}

class _ClientData {
  const _ClientData({
    required this.client,
    required this.addresses,
    required this.orders,
  });

  final Cliente client;
  final List<Direccion> addresses;
  final List<Pedido> orders;
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.onView,
    required this.onOrders,
  });

  final Cliente client;
  final VoidCallback onView;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final fullName = '${client.nombre} ${client.apellido}'.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFF6E4D7),
            foregroundColor: const Color(0xFFB9573F),
            child: Text(
              client.nombre.isEmpty ? '?' : client.nombre[0].toUpperCase(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  client.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  client.activo ? 'Activo' : 'Inactivo',
                  style: TextStyle(
                    color: client.activo
                        ? const Color(0xFF3A8D68)
                        : const Color(0xFFB84343),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                onPressed: onView,
                tooltip: 'Ver cliente',
                icon: const Icon(Icons.visibility_outlined),
              ),
              IconButton(
                onPressed: onOrders,
                tooltip: 'Ver pedidos',
                icon: const Icon(
                  Icons.receipt_long_outlined,
                  color: Color(0xFFB9573F),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientDetailsSheet extends StatelessWidget {
  const _ClientDetailsSheet({required this.data, required this.showOrders});

  final _ClientData data;
  final bool showOrders;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    showOrders ? 'Pedidos del cliente' : 'Detalle del cliente',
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
            const SizedBox(height: 14),
            _InfoSection(
              title: 'Datos personales',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoRow(
                    label: 'Nombre',
                    value: '${data.client.nombre} ${data.client.apellido}'
                        .trim(),
                  ),
                  _InfoRow(label: 'Email', value: data.client.email),
                  if (data.client.telefono != null)
                    _InfoRow(label: 'Teléfono', value: data.client.telefono!),
                  if (data.client.documento != null)
                    _InfoRow(label: 'Documento', value: data.client.documento!),
                ],
              ),
            ),
            if (!showOrders) ...[
              const SizedBox(height: 12),
              _InfoSection(
                title: 'Direcciones',
                child: data.addresses.isEmpty
                    ? const Text(
                        'No tiene direcciones guardadas.',
                        style: TextStyle(color: Color(0xFF87766A)),
                      )
                    : Column(
                        children: [
                          for (final address in data.addresses)
                            _AddressRow(address: address),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              _InfoSection(
                title: 'Compras',
                child: Text(
                  '${data.orders.length} pedidos realizados',
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (showOrders) ...[
              const SizedBox(height: 12),
              _InfoSection(
                title: 'Historial de pedidos',
                child: data.orders.isEmpty
                    ? const Text(
                        'Este cliente todavía no tiene pedidos.',
                        style: TextStyle(color: Color(0xFF87766A)),
                      )
                    : Column(
                        children: [
                          for (final order in data.orders)
                            _OrderRow(order: order),
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.child});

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
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF87766A), fontSize: 12),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF30251F),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _AddressRow extends StatelessWidget {
  const _AddressRow({required this.address});

  final Direccion address;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        const Icon(
          Icons.location_on_outlined,
          color: Color(0xFFB9573F),
          size: 18,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '${address.calle} ${address.numero ?? ''}, ${address.ciudad}',
            style: const TextStyle(color: Color(0xFF30251F), fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});

  final Pedido order;

  @override
  Widget build(BuildContext context) => Padding(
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
          _formatDate(order.fecha),
          style: const TextStyle(color: Color(0xFF87766A), fontSize: 12),
        ),
        const SizedBox(width: 10),
        Text(
          '\$${order.total.toStringAsFixed(2)}',
          style: const TextStyle(
            color: Color(0xFFB9573F),
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
