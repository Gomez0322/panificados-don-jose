import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../services/auth_service.dart';

class OrderCompletedPage extends StatefulWidget {
  const OrderCompletedPage({required this.orderId, super.key});

  final String orderId;

  @override
  State<OrderCompletedPage> createState() => _OrderCompletedPageState();
}

class _OrderCompletedPageState extends State<OrderCompletedPage> {
  late final Future<_CompletedOrderData> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<_CompletedOrderData> _loadData() async {
    final client = getIt<AuthService>().currentClient;
    final results = await Future.wait([
      getIt<PedidoRepository>().obtenerPorId(widget.orderId),
      client == null
          ? Future<List<DetallePedido>>.value(const [])
          : getIt<DetallePedidoRepository>().obtenerPorPedidoYCliente(
              widget.orderId,
              client.id,
            ),
      getIt<FacturaRepository>().obtenerPorId('factura-${widget.orderId}'),
    ]);
    return _CompletedOrderData(
      order: results[0] as Pedido?,
      details: results[1] as List<DetallePedido>,
      invoice: results[2] as Factura?,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Pedido realizado'),
        automaticallyImplyLeading: false,
      ),
      body: FutureBuilder<_CompletedOrderData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError ||
              !snapshot.hasData ||
              snapshot.data!.order == null ||
              snapshot.data!.invoice == null) {
            return const Center(
              child: Text('No pudimos cargar la confirmación del pedido.'),
            );
          }
          return _buildContent(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildContent(_CompletedOrderData data) {
    final order = data.order!;
    final invoice = data.invoice!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF30251F),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 30,
                backgroundColor: Color(0xFFE6A15C),
                child: Icon(Icons.check, color: Color(0xFF30251F), size: 34),
              ),
              const SizedBox(height: 14),
              const Text(
                '¡Pedido confirmado!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                order.pago?.aprobado == true
                    ? 'Recibimos tu pedido y tu pago fue confirmado.'
                    : 'Recibimos tu pedido. El pago queda pendiente.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFE7D9CB)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _InfoCard(
          title: 'Resumen del pedido',
          icon: Icons.receipt_long_outlined,
          children: [
            _InfoRow(label: 'Número de pedido', value: order.id),
            _InfoRow(label: 'Fecha', value: _formatDate(order.fecha)),
            _InfoRow(label: 'Estado', value: _orderStatus(order.estado)),
            _InfoRow(
              label: 'Método de pago',
              value: _paymentName(order.metodoPagoId),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _InfoCard(
          title: 'Productos',
          icon: Icons.shopping_bag_outlined,
          children: [
            for (final detail in data.details)
              _InfoRow(
                label: '${detail.cantidad} x ${detail.productoId}',
                value: '\$${detail.total.toStringAsFixed(2)}',
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF30251F),
            borderRadius: BorderRadius.circular(18),
          ),
          child: _InfoRow(
            label: 'Total',
            value: '\$${invoice.total.toStringAsFixed(2)}',
            light: true,
            emphasized: true,
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => _showInvoice(data),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Ver factura'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => _downloadInvoice(data),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Descargar factura'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => context.go('/productos'),
          child: const Text('Volver a productos'),
        ),
      ],
    );
  }

  void _showInvoice(_CompletedOrderData data) {
    final invoice = data.invoice!;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Factura final'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('N.º ${invoice.id}'),
            const SizedBox(height: 8),
            Text('Fecha: ${_formatDate(invoice.fecha)}'),
            const SizedBox(height: 8),
            Text('Estado: ${_invoiceStatus(invoice.estado)}'),
            const SizedBox(height: 8),
            Text('Total: \$${invoice.total.toStringAsFixed(2)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadInvoice(_CompletedOrderData data) async {
    final document = pw.Document();
    final order = data.order!;
    final invoice = data.invoice!;
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'PANIFICADOS DON JOSE',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 20),
            pw.Text('Factura: ${invoice.id}'),
            pw.Text('Pedido: ${order.id}'),
            pw.Text('Fecha: ${_formatDate(invoice.fecha)}'),
            pw.SizedBox(height: 20),
            pw.TableHelper.fromTextArray(
              headers: ['Producto', 'Cantidad', 'Subtotal'],
              data: [
                for (final detail in data.details)
                  [
                    detail.productoId,
                    '${detail.cantidad}',
                    '\$${detail.total.toStringAsFixed(2)}',
                  ],
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Total: \$${invoice.total.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.sharePdf(
      bytes: await document.save(),
      filename: '${invoice.id}.pdf',
    );
  }

  String _paymentName(String? paymentId) {
    switch (paymentId) {
      case 'efectivo':
        return 'Efectivo';
      case 'mercadopago':
        return 'Mercado Pago';
      default:
        return paymentId ?? 'No informado';
    }
  }

  String _orderStatus(EstadoPedido status) => status.label;

  String _invoiceStatus(EstadoFactura status) =>
      status == EstadoFactura.pagada ? 'Pagada' : status.name;

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _CompletedOrderData {
  const _CompletedOrderData({
    required this.order,
    required this.details,
    required this.invoice,
  });

  final Pedido? order;
  final List<DetallePedido> details;
  final Factura? invoice;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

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
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
  Widget build(BuildContext context) {
    final color = light ? const Color(0xFFE7D9CB) : const Color(0xFF30251F);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: emphasized ? 18 : 13,
                fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: light ? const Color(0xFFE6A15C) : const Color(0xFFB9573F),
              fontSize: emphasized ? 19 : 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
