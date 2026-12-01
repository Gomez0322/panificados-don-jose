import 'package:flutter/material.dart';

enum ProductStockStatus { agotado, bajoStock, disponible }

ProductStockStatus productStockStatusFor(int availableStock) {
  if (availableStock <= 0) return ProductStockStatus.agotado;
  if (availableStock <= 8) return ProductStockStatus.bajoStock;
  return ProductStockStatus.disponible;
}

class ProductStockBadge extends StatelessWidget {
  const ProductStockBadge({required this.availableStock, super.key});

  final int availableStock;

  @override
  Widget build(BuildContext context) {
    final status = productStockStatusFor(availableStock);
    final (label, color, icon) = switch (status) {
      ProductStockStatus.agotado => (
        'Agotado',
        const Color(0xFFB84343),
        Icons.remove_circle_outline,
      ),
      ProductStockStatus.bajoStock => (
        'Bajo stock',
        const Color(0xFFB7791F),
        Icons.warning_amber_rounded,
      ),
      ProductStockStatus.disponible => (
        'Disponible',
        Colors.green,
        Icons.check_circle_outline,
      ),
    };

    return Wrap(
      spacing: 5,
      children: [
        Icon(icon, size: 17, color: color),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
