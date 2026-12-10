import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';

void main() {
  test('acepta enteros y decimales con punto o coma', () {
    expect(leerPrecio('150'), 150);
    expect(leerPrecio('150,50'), 150.5);
    expect(leerPrecio('150.50'), 150.5);
    expect(leerPrecio(' 150,5 '), 150.5);
  });

  test('rechaza valores inválidos', () {
    expect(leerPrecio(''), isNull);
    expect(leerPrecio('abc'), isNull);
    expect(leerPrecio('1.2.3'), isNull);
    expect(leerPrecio('1,234.50'), isNull);
    expect(leerPrecio('-5'), isNull);
  });
}
