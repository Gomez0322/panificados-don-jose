import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/di/service_locator.dart';
import '../cubits/checkout/checkout_cubit.dart';
import 'payment_page.dart';

/// Destino del deep link `donjose://checkout/result?result=...&orderId=...`.
/// El parámetro `result` solo orienta la pantalla: el estado real del pago se
/// lee de Firestore, donde lo escribe el webhook del backend.
class CheckoutResultPage extends StatelessWidget {
  const CheckoutResultPage({
    required this.orderId,
    required this.result,
    super.key,
  });

  final String orderId;
  final String result;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<CheckoutCubit>()
            ..resumeAfterReturn(orderId: orderId, result: result),
      child: const CheckoutScaffold(),
    );
  }
}
