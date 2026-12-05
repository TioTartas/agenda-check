import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nails_check/datos/ajustes_repo.dart';
import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/datos/datos_ejemplo.dart';
import 'package:nails_check/datos/respaldo_repo.dart';

void main() {
  late BaseDeDatos bd;
  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() => bd.close());

  group('repo de ajustes', () {
    test('valores por defecto', () async {
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'nailsCheck');
      expect(a.colorPrimario, 0xFFE91E63);
      expect(a.colorSecundario, 0xFF75565B);
      expect(await verAjustesNegocio(bd).first, a);
    });

    test('guardar nombre (con trim) y colores', () async {
      await guardarNombreNegocio(bd, '  Uñas Ana ');
      await guardarColores(bd, primario: 0xFF112233, secundario: 0xFFAABBCC);
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Uñas Ana');
      expect(a.colorPrimario, 0xFF112233);
      expect(a.colorSecundario, 0xFFAABBCC);
      // Guardar solo uno no toca el otro.
      await guardarColores(bd, primario: 0xFF000000);
      expect((await leerAjustesNegocio(bd)).colorSecundario, 0xFFAABBCC);
    });

    test('el stream emite los cambios', () async {
      final futuro = verAjustesNegocio(
        bd,
      ).map((a) => a.nombre).distinct().take(2).toList();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await guardarNombreNegocio(bd, 'Nuevo');
      expect(await futuro, ['nailsCheck', 'Nuevo']);
    });

    test('validaciones del nombre', () async {
      await expectLater(guardarNombreNegocio(bd, '   '), throwsArgumentError);
      await expectLater(
        guardarNombreNegocio(bd, 'x' * 41),
        throwsArgumentError,
      );
      await guardarNombreNegocio(bd, 'x' * 40);
      expect((await leerAjustesNegocio(bd)).nombre.length, 40);
    });

    test('restablecer apariencia borra colores y conserva el nombre', () async {
      await guardarNombreNegocio(bd, 'Mi salón');
      await guardarColores(bd, primario: 0xFF112233, secundario: 0xFFAABBCC);
      await restablecerApariencia(bd);
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Mi salón');
      expect(a.colorPrimario, colorPrimarioPorDefecto);
      expect(a.colorSecundario, colorSecundarioPorDefecto);
    });
  });

  test('parseo hex', () {
    expect(hexAColor('#E91E63'), 0xFFE91E63);
    expect(hexAColor('e91e63'), 0xFFE91E63);
    expect(hexAColor(' #aBcDeF '), 0xFFABCDEF);
    expect(hexAColor('#E91E6'), isNull);
    expect(hexAColor('#GG1E63'), isNull);
    expect(hexAColor(''), isNull);
    expect(colorAHex(0xFF0A0B0C), '#0A0B0C');
  });

  group('respaldo', () {
    test('ida y vuelta incluye nombre y colores', () async {
      await guardarNombreNegocio(bd, 'Salón Luna');
      await guardarColores(bd, primario: 0xFF112233, secundario: 0xFFAABBCC);
      final texto = respaldoATexto(await exportarRespaldo(bd, versionApp: '1'));
      final otra = BaseDeDatos(NativeDatabase.memory());
      addTearDown(otra.close);
      await guardarNombreNegocio(otra, 'Otro');
      await importarRespaldo(otra, texto);
      final a = await leerAjustesNegocio(otra);
      expect(a.nombre, 'Salón Luna');
      expect(a.colorPrimario, 0xFF112233);
      expect(a.colorSecundario, 0xFFAABBCC);
    });

    test('respaldo v5 sin tabla ajustes conserva los actuales', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarColores(bd, primario: 0xFF112233);
      await importarRespaldo(
        bd,
        jsonEncode({
          'app': 'nailsCheck',
          'formato': 1,
          'versionBaseDeDatos': 5,
          'tablas': <String, dynamic>{},
        }),
      );
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Mío');
      expect(a.colorPrimario, 0xFF112233);
    });

    test('versión mayor a la actual se rechaza', () {
      expect(
        () => leerResumen(
          jsonEncode({
            'app': 'nailsCheck',
            'formato': 1,
            'versionBaseDeDatos': bd.schemaVersion + 1,
            'tablas': <String, dynamic>{},
          }),
          versionBaseDeDatosActual: bd.schemaVersion,
        ),
        throwsArgumentError,
      );
    });

    test('borrarTodosLosDatos resetea nombre y colores', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarColores(bd, primario: 0xFF112233, secundario: 0xFFAABBCC);
      await borrarTodosLosDatos(bd);
      expect(await leerAjustesNegocio(bd), const AjustesNegocio());
    });

    test('datos de ejemplo conservan nombre y colores', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarColores(bd, primario: 0xFF112233, secundario: 0xFFAABBCC);
      await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 3, 11, 11, 7));
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Mío');
      expect(a.colorPrimario, 0xFF112233);
      expect(a.colorSecundario, 0xFFAABBCC);
    });
  });
}
