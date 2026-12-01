import 'package:flutter_test/flutter_test.dart';
import 'package:don_jose/presentation/widgets/product_stock_badge.dart';

void main() {
  test(
    'clasifica stock agotado, bajo hasta 8 y disponible por encima de 8',
    () {
      expect(productStockStatusFor(0), ProductStockStatus.agotado);
      expect(productStockStatusFor(-1), ProductStockStatus.agotado);
      expect(productStockStatusFor(1), ProductStockStatus.bajoStock);
      expect(productStockStatusFor(8), ProductStockStatus.bajoStock);
      expect(productStockStatusFor(9), ProductStockStatus.disponible);
    },
  );
}
