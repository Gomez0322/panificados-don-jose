import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/di/service_locator.dart';
import '../cubits/cart/cart_cubit.dart';
import '../cubits/checkout/checkout_cubit.dart';
import '../cubits/checkout/checkout_state.dart';
import '../widgets/checkout_status_view.dart';

/// Pantalla de pago: elegir Mercado Pago (Checkout Pro) o efectivo.
/// Toda la lógica vive en [CheckoutCubit]; esta página solo dibuja estados.
class PaymentPage extends StatelessWidget {
  const PaymentPage({required this.orderId, super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<CheckoutCubit>()..load(orderId),
      child: const CheckoutScaffold(),
    );
  }
}

/// Scaffold que reacciona al [CheckoutCubit] del contexto. Lo reutiliza la
/// pantalla de retorno desde Mercado Pago.
class CheckoutScaffold extends StatelessWidget {
  const CheckoutScaffold({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CheckoutCubit, CheckoutState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == CheckoutStatus.success && state.order != null) {
          context.read<CartCubit>().clear();
          context.go(
            '/pedido-realizado?pedidoId=${Uri.encodeComponent(state.order!.id)}',
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<CheckoutCubit>();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Pago'),
            leading: IconButton(
              onPressed: () => context.go('/carrito'),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
          body: SafeArea(
            child: state.status == CheckoutStatus.ready
                ? _MethodSelector(state: state)
                : CheckoutStatusView(
                    state: state,
                    onRetry: cubit.backToMethods,
                    onCancel: cubit.cancelByUser,
                    onViewOrders: () => context.go('/mis-pedidos'),
                    onBackToCart: () => context.go('/carrito'),
                  ),
          ),
        );
      },
    );
  }
}

class _MethodSelector extends StatelessWidget {
  const _MethodSelector({required this.state});

  final CheckoutState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CheckoutCubit>();
    final total = state.order?.total ?? 0;
    final cashAvailable = state.cashMethodId != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF30251F),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                color: Color(0xFFE6A15C),
                size: 26,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Total del pedido',
                  style: TextStyle(color: Color(0xFFE7D9CB), fontSize: 16),
                ),
              ),
              Text(
                '\$${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: Color(0xFFE6A15C),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        RadioGroup<CheckoutMethod>(
          groupValue: state.method,
          onChanged: (value) {
            if (value != null) cubit.selectMethod(value);
          },
          child: Column(
            children: [
              const RadioListTile<CheckoutMethod>(
                value: CheckoutMethod.mercadoPago,
                title: Text('Mercado Pago'),
                subtitle: Text(
                  'Tarjeta, dinero en cuenta u otros medios. Pago seguro.',
                ),
                secondary: Icon(Icons.credit_card),
              ),
              if (cashAvailable)
                const RadioListTile<CheckoutMethod>(
                  value: CheckoutMethod.efectivo,
                  title: Text('Efectivo'),
                  subtitle: Text('Pagás al recibir tu pedido.'),
                  secondary: Icon(Icons.payments_outlined),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: cubit.pay,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(
            state.method == CheckoutMethod.mercadoPago
                ? 'Pagar con Mercado Pago'
                : 'Confirmar pedido',
          ),
        ),
      ],
    );
  }
}
