import '../../domain/entities.dart';

const catalogCategories = [
  Categoria(id: 'panes', nombre: 'Panes', descripcion: 'Horneados cada día'),
  Categoria(id: 'dulce', nombre: 'Dulce', descripcion: 'Pequeños antojos'),
  Categoria(id: 'salado', nombre: 'Salado', descripcion: 'Para compartir'),
  Categoria(id: 'tortas', nombre: 'Tortas', descripcion: 'Momentos especiales'),
];

const catalogProducts = [
  Producto(
    id: 'pan-masa-madre',
    nombre: 'Pan de masa madre',
    descripcion: 'Corteza crujiente y miga tierna, fermentado lentamente.',
    precio: 4.50,
    categoriaId: 'panes',
  ),
  Producto(
    id: 'medialunas',
    nombre: 'Medialunas de manteca',
    descripcion: 'Dulces, doradas y recién horneadas.',
    precio: 2.80,
    categoriaId: 'dulce',
  ),
  Producto(
    id: 'tarta-frutal',
    nombre: 'Tarta frutal',
    descripcion: 'Crema suave y fruta de estación sobre masa crocante.',
    precio: 7.90,
    categoriaId: 'tortas',
  ),
  Producto(
    id: 'focaccia-romero',
    nombre: 'Focaccia de romero',
    descripcion: 'Aceite de oliva, romero y una miga aireada.',
    precio: 5.40,
    categoriaId: 'salado',
  ),
  Producto(
    id: 'alfajor-chocolate',
    nombre: 'Alfajor de chocolate',
    descripcion: 'Dos tapas suaves, dulce de leche y baño de chocolate.',
    precio: 3.20,
    categoriaId: 'dulce',
  ),
  Producto(
    id: 'torta-chocolate',
    nombre: 'Torta de chocolate',
    descripcion: 'Bizcocho húmedo y cobertura intensa de chocolate.',
    precio: 18.50,
    categoriaId: 'tortas',
    stockMinimo: 5,
  ),
];

final catalogStock = <Stock>[
  for (final product in catalogProducts)
    Stock(
      id: 'stock-${product.id}',
      productoId: product.id,
      cantidadDisponible: product.id == 'torta-chocolate' ? 4 : 20,
    ),
];

/// El pago con Mercado Pago no es un documento de `metodos_pago`: lo gestiona el
/// backend (Checkout Pro). Aquí solo queda el efectivo.
const seedMetodosPago = [
  MetodoPago(id: 'efectivo', nombre: 'Efectivo', tipo: TipoMetodoPago.efectivo),
];
