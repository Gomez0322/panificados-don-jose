import 'package:flutter/material.dart';

import '../../domain/entities.dart';
import '../cubits/checkout/checkout_state.dart';
import 'bakery_loading_indicator.dart';

/// Vista de los estados posteriores al inicio del pago (espera, éxito,
/// pendiente, rechazo, cancelación y errores). Compartida por la pantalla de
/// pago y la de retorno desde Mercado Pago.
class CheckoutStatusView extends StatelessWidget {
  const CheckoutStatusView({
    required this.state,
    required this.onRetry,
    required this.onCancel,
    required this.onViewOrders,
    required this.onBackToCart,
    super.key,
  });

  final CheckoutState state;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  final VoidCallback onViewOrders;
  final VoidCallback onBackToCart;

  static const _ink = Color(0xFF30251F);
  static const _accent = Color(0xFFB9573F);

  @override
  Widget build(BuildContext context) {
    switch (state.status) {
      case CheckoutStatus.initial:
      case CheckoutStatus.loading:
      case CheckoutStatus.processing:
      case CheckoutStatus.redirecting:
        return const Center(
          child: BakeryLoadingIndicator(label: 'Preparando tu pago...'),
        );
      case CheckoutStatus.awaitingConfirmation:
        return _Message(
          icon: Icons.hourglass_top,
          title: 'Confirmando tu pago',
          body: 'Estamos esperando la confirmación de Mercado Pago. Esto puede tardar unos segundos.',
          showProgress: true,
          actions: [
            OutlinedButton(
              onPressed: onCancel,
              child: const Text('Cancelar y elegir otro método'),
            ),
          ],
        );
      case CheckoutStatus.pending:
        return _Message(
          icon: Icons.schedule,
          title: 'Tu pago está en proceso',
          body: 'Mercado Pago todavía no acreditó el pago. Te avisaremos en Mis pedidos apenas se confirme.',
          actions: [
            FilledButton(
              onPressed: onViewOrders,
              child: const Text('Ver mis pedidos'),
            ),
            OutlinedButton(
              onPressed: onCancel,
              child: const Text('Pagar de otra forma'),
            ),
          ],
        );
      case CheckoutStatus.rejected:
        return _Message(
          icon: Icons.error_outline,
          title: 'El pago fue rechazado',
          body: 'No se realizó ningún cobro. Podés intentar con otro medio de pago.',
          actions: [
            FilledButton(
              onPressed: onRetry,
              child: const Text('Intentar de nuevo'),
            ),
            OutlinedButton(
              onPressed: onBackToCart,
              child: const Text('Volver al carrito'),
            ),
          ],
        );
      case CheckoutStatus.cancelled:
        return _Message(
          icon: Icons.cancel_outlined,
          title: 'El pago no se completó',
          body: 'Cancelaste el pago o la reserva de tu pedido venció. No se realizó ningún cobro.',
          actions: [
            if (state.order != null &&
                state.order!.estado != EstadoPedido.cancelado)
              FilledButton(
                onPressed: onRetry,
                child: const Text('Volver a intentar'),
              ),
            OutlinedButton(
              onPressed: onBackToCart,
              child: const Text('Volver al carrito'),
            ),
          ],
        );
      case CheckoutStatus.failure:
        return _Message(
          icon: Icons.wifi_off,
          title: _failureTitle(state.failure),
          body: _failureBody(state.failure),
          actions: [
            if (state.order != null)
              FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
            OutlinedButton(
              onPressed: onBackToCart,
              child: const Text('Volver al carrito'),
            ),
          ],
        );
      case CheckoutStatus.success:
        return _Message(
          icon: Icons.check_circle_outline,
          title: '¡Pago confirmado!',
          body: 'Recibimos tu pedido.',
          actions: [
            FilledButton(
              onPressed: onViewOrders,
              child: const Text('Ver mis pedidos'),
            ),
          ],
        );
      case CheckoutStatus.ready:
        return const SizedBox.shrink();
    }
  }

  static String _failureTitle(CheckoutFailure? failure) {
    switch (failure) {
      case CheckoutFailure.network:
        return 'Sin conexión';
      case CheckoutFailure.unavailable:
        return 'No pudimos abrir Mercado Pago';
      case CheckoutFailure.notFound:
        return 'No encontramos el pedido';
      case CheckoutFailure.expired:
        return 'El pedido ya no está disponible';
      case CheckoutFailure.generic:
      case null:
        return 'Ocurrió un problema';
    }
  }

  static String _failureBody(CheckoutFailure? failure) {
    switch (failure) {
      case CheckoutFailure.network:
        return 'Revisá tu conexión e intentá nuevamente.';
      case CheckoutFailure.unavailable:
        return 'Instalá o habilitá un navegador e intentá otra vez.';
      case CheckoutFailure.notFound:
        return 'Volvé al carrito para armar el pedido de nuevo.';
      case CheckoutFailure.expired:
        return 'La reserva venció o el pedido ya fue procesado. Armá el pedido de nuevo.';
      case CheckoutFailure.generic:
      case null:
        return 'No pudimos completar la operación. Intentá nuevamente en unos minutos.';
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    required this.actions,
    this.showProgress = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: CheckoutStatusView._accent),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: CheckoutStatusView._ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF87766A), fontSize: 15),
            ),
            if (showProgress) ...[
              const SizedBox(height: 20),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ],
            const SizedBox(height: 24),
            for (final action in actions) ...[
              SizedBox(width: double.infinity, child: action),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
