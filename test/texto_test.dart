import 'package:flutter_test/flutter_test.dart';
import 'package:nails_check/logica/texto.dart';

void main() {
  pruebasIniciales();
  test('normalizar quita acentos y mayúsculas', () {
    expect(normalizar('Ána LÓPEZ Ñu'), 'ana lopez nu');
  });

  group('coincideClienta', () {
    test('ana encuentra Ána López', () {
      expect(coincideClienta(nombre: 'Ána López', busqueda: 'ana'), isTrue);
    });
    test('lopez encuentra López', () {
      expect(coincideClienta(nombre: 'López', busqueda: 'lopez'), isTrue);
    });
    test('teléfono parcial', () {
      expect(
        coincideClienta(
          nombre: 'Bea',
          telefono: '5512345678',
          busqueda: '123 45',
        ),
        isTrue,
      );
      expect(
        coincideClienta(nombre: 'Bea', telefono: '5512345678', busqueda: '999'),
        isFalse,
      );
    });
    test('búsqueda vacía coincide siempre', () {
      expect(coincideClienta(nombre: 'Bea', busqueda: ''), isTrue);
      expect(coincideClienta(nombre: 'Bea', busqueda: '  '), isTrue);
    });
    test('sin coincidencia', () {
      expect(coincideClienta(nombre: 'Bea', busqueda: 'zoe'), isFalse);
    });
  });
}

void pruebasIniciales() {
  test('iniciales', () {
    expect(iniciales('Ana'), 'A');
    expect(iniciales('  ana   lópez  '), 'AL');
    expect(iniciales('Ángela Núñez'), 'ÁN');
    expect(iniciales('María José Pérez Gómez'), 'MG');
    expect(iniciales('  '), '');
  });
}
