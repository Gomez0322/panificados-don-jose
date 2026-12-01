import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/repositories.dart';
import 'catalog_seeder.dart';
import 'seed_data.dart';

/// Carga los datos iniciales (catálogo, stock y métodos de pago) en Firestore
/// una sola vez. Queda registrado en `_meta/seed`, así que si luego se borra algo
/// desde la app no se vuelve a crear solo.
class FirestoreSeeder implements CatalogSeeder {
  FirestoreSeeder(
    this._firestore,
    this._categorias,
    this._productos,
    this._stock,
    this._metodosPago,
  );

  final FirebaseFirestore _firestore;
  final CategoriaRepository _categorias;
  final ProductoRepository _productos;
  final StockRepository _stock;
  final MetodoPagoRepository _metodosPago;

  @override
  Future<void> sembrarSiHaceFalta() async {
    final marca = _firestore.collection('_meta').doc('seed');
    if ((await marca.get()).exists) return;

    for (final categoria in catalogCategories) {
      await _categorias.guardar(categoria);
    }
    for (final producto in catalogProducts) {
      await _productos.guardar(producto);
    }
    for (final stock in catalogStock) {
      await _stock.guardar(stock);
    }
    for (final metodo in seedMetodosPago) {
      await _metodosPago.guardar(metodo);
    }

    await marca.set({'version': 1, 'creadoEn': FieldValue.serverTimestamp()});
  }
}
