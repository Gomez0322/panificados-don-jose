import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../services/auth_service.dart';
import '../services/cart_service.dart';
import '../services/order_workflow_gateway.dart';

class OrderConfirmationPage extends StatefulWidget {
  const OrderConfirmationPage({super.key});

  @override
  State<OrderConfirmationPage> createState() => _OrderConfirmationPageState();
}

class _OrderConfirmationPageState extends State<OrderConfirmationPage> {
  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  final _numberController = TextEditingController();
  final _cityController = TextEditingController();
  final _referenceController = TextEditingController();
  late final Future<_ConfirmationData> _dataFuture;
  String? _selectedPaymentId;
  Direccion? _savedAddress;
  bool _isConfirming = false;
  final String _idempotencyKey = _newIdempotencyKey();
  final String _newAddressId =
      'direccion-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<_ConfirmationData> _loadData() async {
    final client = getIt<AuthService>().currentClient;
    if (client == null) throw StateError('No hay un cliente autenticado');

    final results = await Future.wait([
      getIt<DireccionRepository>().obtenerPrincipalPorCliente(client.id),
      getIt<MetodoPagoRepository>().obtenerActivos(),
      _loadCartLines(),
    ]);
    final address = results[0] as Direccion?;
    final paymentMethods = results[1] as List<MetodoPago>;
    final lines = results[2] as List<CartLine>;
    _selectedPaymentId = paymentMethods.isEmpty
        ? null
        : paymentMethods.first.id;
    _fillAddress(address);
    return _ConfirmationData(
      client: client,
      address: address,
      paymentMethods: paymentMethods,
      lines: lines,
    );
  }

  Future<List<CartLine>> _loadCartLines() async {
    final currentLines = getIt<CartService>().lines;
    final products = await Future.wait(
      currentLines.map(
        (line) => getIt<ProductoRepository>().obtenerPorId(line.product.id),
      ),
    );
    return [
      for (var index = 0; index < products.length; index++)
        if (products[index] != null)
          CartLine(
            product: products[index]!,
            quantity: currentLines[index].quantity,
          ),
    ];
  }

  void _fillAddress(Direccion? address) {
    if (address == null) return;
    _savedAddress = address;
    _streetController.text = address.calle;
    _numberController.text = address.numero ?? '';
    _cityController.text = address.ciudad;
    _referenceController.text = address.referencia ?? '';
  }

  @override
  void dispose() {
    _streetController.dispose();
    _numberController.dispose();
    _cityController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Confirmar pedido'),
        leading: IconButton(
          onPressed: () => context.go('/carrito'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: FutureBuilder<_ConfirmationData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text('Iniciá sesión para confirmar tu pedido.'),
            );
          }
          final data = snapshot.data!;
          if (data.lines.isEmpty) {
            return const Center(child: Text('Tu carrito está vacío.'));
          }
          return _buildForm(data);
        },
      ),
    );
  }

  Widget _buildForm(_ConfirmationData data) {
    final total = data.lines.fold<double>(
      0,
      (sum, line) => sum + line.product.precio * line.quantity,
    );
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          const Text(
            'Revisá tu pedido',
            style: TextStyle(
              color: Color(0xFF30251F),
              fontSize: 27,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Completá los datos de entrega y confirmá la compra.',
            style: TextStyle(color: Color(0xFF87766A)),
          ),
          const SizedBox(height: 22),
          _SectionCard(
            title: 'Datos del cliente',
            icon: Icons.person_outline,
            child: _clientData(data.client),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Dirección de entrega',
            icon: Icons.location_on_outlined,
            child: _addressFields(),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Productos',
            icon: Icons.shopping_bag_outlined,
            child: _productLines(data.lines),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Método de pago',
            icon: Icons.credit_card_outlined,
            child: _paymentSelector(data.paymentMethods),
          ),
          const SizedBox(height: 14),
          _buildTotal(total),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _isConfirming ? null : () => _confirmOrder(data),
            icon: _isConfirming
                ? const BakeryLoadingIndicator(
                    size: 18,
                    color: Colors.white,
                    label: null,
                    compact: true,
                  )
                : const Icon(Icons.check),
            label: Text(
              _isConfirming ? 'Guardando pedido...' : 'Confirmar pedido',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB9573F),
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
          ),
        ],
      ),
    );
  }

  Widget _clientData(Cliente client) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReadOnlyField(label: 'Nombre', value: client.nombre),
        const SizedBox(height: 10),
        _ReadOnlyField(label: 'Email', value: client.email),
      ],
    );
  }

  Widget _addressFields() {
    return Column(
      children: [
        TextFormField(
          controller: _streetController,
          decoration: const InputDecoration(
            labelText: 'Calle',
            prefixIcon: Icon(Icons.signpost_outlined),
          ),
          validator: _required,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _numberController,
                decoration: const InputDecoration(labelText: 'Número'),
                validator: _required,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _cityController,
                decoration: const InputDecoration(labelText: 'Ciudad'),
                validator: _required,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _referenceController,
          decoration: const InputDecoration(
            labelText: 'Referencia (opcional)',
            prefixIcon: Icon(Icons.notes_outlined),
          ),
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _productLines(List<CartLine> lines) {
    return Column(
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${line.quantity} x ${line.product.nombre}',
                    style: const TextStyle(
                      color: Color(0xFF30251F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '\$${(line.product.precio * line.quantity).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFFB9573F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _paymentSelector(List<MetodoPago> methods) {
    if (methods.isEmpty) {
      return const Text('No hay métodos de pago disponibles.');
    }
    return DropdownButtonFormField<String>(
      initialValue: _selectedPaymentId,
      decoration: const InputDecoration(
        labelText: 'Elegí cómo pagar',
        prefixIcon: Icon(Icons.payments_outlined),
      ),
      items: [
        for (final method in methods)
          DropdownMenuItem(value: method.id, child: Text(method.nombre)),
      ],
      onChanged: (value) => setState(() => _selectedPaymentId = value),
      validator: (value) => value == null ? 'Elegí un método de pago' : null,
    );
  }

  Widget _buildTotal(double total) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF30251F),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Text(
            'Total a pagar',
            style: TextStyle(color: Color(0xFFE7D9CB), fontSize: 16),
          ),
          const Spacer(),
          Text(
            '\$${total.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Color(0xFFE6A15C),
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmOrder(_ConfirmationData data) async {
    if (!_formKey.currentState!.validate() || _selectedPaymentId == null) {
      return;
    }
    setState(() => _isConfirming = true);
    final address = Direccion(
      id: _savedAddress?.id ?? _newAddressId,
      clienteId: data.client.id,
      calle: _streetController.text.trim(),
      numero: _numberController.text.trim(),
      ciudad: _cityController.text.trim(),
      referencia: _referenceController.text.trim(),
      principal: true,
    );
    try {
      await getIt<DireccionRepository>().guardar(address);
      final orderId = await getIt<OrderWorkflowGateway>().crearPedido(
        addressId: address.id,
        idempotencyKey: _idempotencyKey,
        items: [
          for (final line in data.lines)
            OrderItemInput(productId: line.product.id, quantity: line.quantity),
        ],
      );
      if (!mounted) return;
      context.go('/pago?pedidoId=${Uri.encodeComponent(orderId)}');
    } on OrderWorkflowException catch (error) {
      if (mounted) {
        final message = switch (error.code) {
          'failed-precondition' =>
            'El stock o la disponibilidad cambió. Revisá tu carrito.',
          'permission-denied' => 'No pudimos validar la dirección del pedido.',
          _ => 'No se pudo crear el pedido. Intentá nuevamente.',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Este campo es obligatorio'
      : null;

  static String _newIdempotencyKey() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }
}

class _ConfirmationData {
  const _ConfirmationData({
    required this.client,
    required this.address,
    required this.paymentMethods,
    required this.lines,
  });

  final Cliente client;
  final Direccion? address;
  final List<MetodoPago> paymentMethods;
  final List<CartLine> lines;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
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

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.person_outline),
    ),
    child: Text(value),
  );
}
