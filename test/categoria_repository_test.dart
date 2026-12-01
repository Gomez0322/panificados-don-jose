import 'package:flutter_test/flutter_test.dart';

import 'support/in_memory/in_memory_categoria_repository.dart';

import 'package:don_jose/domain/entities/categoria.dart';

void main() {
  test('permite crear, editar y eliminar categorías', () async {
    final repository = InMemoryCategoriaRepository();
    const category = Categoria(
      id: 'nueva',
      nombre: 'Especiales',
      descripcion: 'Productos de temporada',
    );

    await repository.guardar(category);
    expect(await repository.obtenerPorId('nueva'), category);

    await repository.guardar(
      const Categoria(id: 'nueva', nombre: 'Ofertas', activa: false),
    );
    final edited = await repository.obtenerPorId('nueva');
    expect(edited?.nombre, 'Ofertas');
    expect(edited?.activa, isFalse);

    await repository.eliminar('nueva');
    expect(await repository.obtenerPorId('nueva'), isNull);
  });
}
