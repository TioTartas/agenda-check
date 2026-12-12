import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/logica/texto.dart';

void main() {
  pruebasIniciales();
  test('normalizar quita acentos y mayúsculas', () {
    expect(normalizar('Ána LÓPEZ Ñu'), 'ana lopez nu');
  });

  test('textoServicios y su variante compacta', () {
    expect(textoServicios(['A']), 'A');
    expect(textoServicios(['A', 'B', 'C']), 'A + B + C');
    expect(textoServiciosCompacto(['A']), 'A');
    expect(textoServiciosCompacto(['A', 'B', 'C']), 'A +2');
    expect(textoServiciosCompacto([]), '');
  });

  group('coincideCliente', () {
    test('ana encuentra Ána López', () {
      expect(coincideCliente(nombre: 'Ána López', busqueda: 'ana'), isTrue);
    });
    test('lopez encuentra López', () {
      expect(coincideCliente(nombre: 'López', busqueda: 'lopez'), isTrue);
    });
    test('teléfono parcial', () {
      expect(
        coincideCliente(
          nombre: 'Bea',
          telefono: '5512345678',
          busqueda: '123 45',
        ),
        isTrue,
      );
      expect(
        coincideCliente(nombre: 'Bea', telefono: '5512345678', busqueda: '999'),
        isFalse,
      );
    });
    test('búsqueda vacía coincide siempre', () {
      expect(coincideCliente(nombre: 'Bea', busqueda: ''), isTrue);
      expect(coincideCliente(nombre: 'Bea', busqueda: '  '), isTrue);
    });
    test('sin coincidencia', () {
      expect(coincideCliente(nombre: 'Bea', busqueda: 'zoe'), isFalse);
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
