import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';

class DeliveryTrackingPage extends StatefulWidget {
  const DeliveryTrackingPage({required this.orderId, super.key});

  final String orderId;

  @override
  State<DeliveryTrackingPage> createState() => _DeliveryTrackingPageState();
}

class _DeliveryTrackingPageState extends State<DeliveryTrackingPage> {
  late final Stream<Pedido?> _orderStream;
  late final Future<_TrackingData> _trackingFuture;

  @override
  void initState() {
    super.initState();
    _orderStream = getIt<PedidoRepository>().observarPorId(widget.orderId);
    _trackingFuture = _loadTracking();
  }

  Future<_TrackingData> _loadTracking() async {
    final delivery = await getIt<EntregaRepository>().obtenerPorPedido(
      widget.orderId,
    );
    final address =
        delivery?.direccionSnapshot ??
        (delivery == null
            ? null
            : _snapshotFromAddress(
                await getIt<DireccionRepository>().obtenerPorId(
                  delivery.direccionId,
                ),
              ));
    return _TrackingData(delivery: delivery, address: address);
  }

  DireccionSnapshot? _snapshotFromAddress(Direccion? address) {
    if (address == null) return null;
    return DireccionSnapshot(
      calle: address.calle,
      numero: address.numero,
      ciudad: address.ciudad,
      provincia: address.provincia,
      codigoPostal: address.codigoPostal,
      referencia: address.referencia,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Seguimiento'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: StreamBuilder<Pedido?>(
        stream: _orderStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return const Center(
              child: Text('No pudimos cargar el seguimiento.'),
            );
          }
          return FutureBuilder<_TrackingData>(
            future: _trackingFuture,
            builder: (context, trackingSnapshot) {
              if (trackingSnapshot.connectionState != ConnectionState.done) {
                return const Center(child: BakeryLoadingIndicator());
              }
              if (trackingSnapshot.hasError || !trackingSnapshot.hasData) {
                return const Center(
                  child: Text('No pudimos cargar los detalles de entrega.'),
                );
              }
              return _buildTracking(snapshot.data!, trackingSnapshot.data!);
            },
          );
        },
      ),
    );
  }

  Widget _buildTracking(Pedido order, _TrackingData data) {
    final delivery = data.delivery;
    final currentStep = _stepFor(order.estado);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        Text(
          'Pedido N.º ${_shortOrderId(order.id)}',
          style: const TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Realizado el ${_formatDateTime(order.fecha)}',
          style: const TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 22),
        _AddressCard(address: data.address),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Estado del pedido',
                style: TextStyle(
                  color: Color(0xFF30251F),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _orderStatusLabel(order.estado),
                style: const TextStyle(
                  color: Color(0xFFB9573F),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              _DeliveryStep(
                title: 'Preparando pedido',
                subtitle: 'Estamos preparando tus productos',
                icon: Icons.inventory_2_outlined,
                active: currentStep >= 0,
                complete: currentStep > 0,
              ),
              _DeliveryConnector(active: currentStep > 0),
              _DeliveryStep(
                title: 'En camino',
                subtitle: 'Tu pedido salió para entrega',
                icon: Icons.local_shipping_outlined,
                active: currentStep >= 1,
                complete: currentStep > 1,
              ),
              _DeliveryConnector(active: currentStep > 1),
              _DeliveryStep(
                title: 'Entregado',
                subtitle: 'Pedido recibido',
                icon: Icons.check_circle_outline,
                active: currentStep >= 2,
                complete: currentStep >= 2,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _DeliveryInfo(delivery: delivery),
      ],
    );
  }

  int _stepFor(EstadoPedido status) {
    switch (status) {
      case EstadoPedido.enviado:
        return 1;
      case EstadoPedido.entregado:
        return 2;
      case EstadoPedido.confirmado:
      case EstadoPedido.preparado:
        return 0;
      case EstadoPedido.pendiente:
      case EstadoPedido.cancelado:
        return -1;
    }
  }

  String _orderStatusLabel(EstadoPedido status) => status.label;

  String _shortOrderId(String id) => id.replaceFirst('pedido-', '#');

  String _formatDateTime(DateTime date) =>
      '${_formatDate(date)} a las ${_formatTime(date)}';

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

class _TrackingData {
  const _TrackingData({required this.delivery, required this.address});

  final Entrega? delivery;
  final DireccionSnapshot? address;
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address});

  final DireccionSnapshot? address;

  @override
  Widget build(BuildContext context) {
    final value = address == null
        ? 'Dirección pendiente de asignar'
        : '${address!.calle} ${address!.numero ?? ''}, ${address!.ciudad}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            color: Color(0xFFB9573F),
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dirección de entrega',
                  style: TextStyle(color: Color(0xFF87766A), fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryInfo extends StatelessWidget {
  const _DeliveryInfo({required this.delivery});

  final Entrega? delivery;

  @override
  Widget build(BuildContext context) {
    final estimated = delivery?.fechaEstimada;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF30251F),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.schedule_outlined,
            color: Color(0xFFE6A15C),
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fecha y hora estimada',
                  style: TextStyle(color: Color(0xFFE7D9CB), fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  estimated == null
                      ? 'A confirmar'
                      : '${estimated.day.toString().padLeft(2, '0')}/${estimated.month.toString().padLeft(2, '0')} a las ${estimated.hour.toString().padLeft(2, '0')}:${estimated.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: Color(0xFFE6A15C),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryStep extends StatelessWidget {
  const _DeliveryStep({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.active,
    required this.complete,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool active;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFFB9573F) : const Color(0xFFC8BDB5);
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFF6E4D7) : const Color(0xFFF2EEEA),
            shape: BoxShape.circle,
          ),
          child: Icon(complete ? Icons.check : icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: active
                      ? const Color(0xFF30251F)
                      : const Color(0xFF9C8E84),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: active
                      ? const Color(0xFF87766A)
                      : const Color(0xFFB8AAA0),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeliveryConnector extends StatelessWidget {
  const _DeliveryConnector({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 20),
    child: Container(
      width: 2,
      height: 26,
      color: active ? const Color(0xFFB9573F) : const Color(0xFFE0D8D1),
    ),
  );
}
