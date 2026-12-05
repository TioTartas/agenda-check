import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nails_check/datos/ajustes_repo.dart';
import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/datos/datos_ejemplo.dart';
import 'package:nails_check/datos/respaldo_repo.dart';
import 'package:nails_check/logica/tema.dart';

Future<void> _fila(BaseDeDatos bd, String clave, String valor) => bd
    .into(bd.ajustes)
    .insertOnConflictUpdate(
      AjustesCompanion.insert(clave: clave, valor: valor),
    );

void main() {
  late BaseDeDatos bd;
  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() => bd.close());

  group('repo de ajustes', () {
    test('valores por defecto', () async {
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'nailsCheck');
      expect(a.colorFondo, 0xFFFFF8F7);
      expect(a.colorPrincipal, 0xFFE91E63);
      expect(a.colorTexto, 0xFF22191A);
      expect(await verAjustesNegocio(bd).first, a);
    });

    test('guardar nombre (con trim) y colores', () async {
      await guardarNombreNegocio(bd, '  Uñas Ana ');
      await guardarColores(
        bd,
        fondo: 0xFF112233,
        principal: 0xFFAABBCC,
        texto: 0xFF010203,
      );
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Uñas Ana');
      expect(a.colorFondo, 0xFF112233);
      expect(a.colorPrincipal, 0xFFAABBCC);
      expect(a.colorTexto, 0xFF010203);
      // Guardar solo uno no toca los otros.
      await guardarColores(bd, fondo: 0xFF000000);
      final b = await leerAjustesNegocio(bd);
      expect(b.colorPrincipal, 0xFFAABBCC);
      expect(b.colorTexto, 0xFF010203);
    });

    test('el stream emite los cambios', () async {
      final futuro = verAjustesNegocio(bd)
          .map((a) => a.nombre)
          .distinct()
          .take(2)
          .toList();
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

    test(
      'restablecer apariencia borra los 3 colores y conserva el nombre',
      () async {
        await guardarNombreNegocio(bd, 'Mi salón');
        await guardarColores(
          bd,
          fondo: 0xFF112233,
          principal: 0xFFAABBCC,
          texto: 0xFF010203,
        );
        await _fila(bd, 'color_primario', '#123456');
        await restablecerApariencia(bd);
        final a = await leerAjustesNegocio(bd);
        expect(a, const AjustesNegocio(nombre: 'Mi salón'));
      },
    );

    test(
      'la clave antigua del primario es el principal; el secundario se ignora',
      () async {
        await _fila(bd, 'color_primario', '#123456');
        await _fila(bd, 'color_secundario', '#ABCDEF');
        var a = await leerAjustesNegocio(bd);
        expect(a.colorPrincipal, 0xFF123456);
        expect(a.colorFondo, colorFondoPorDefecto);
        expect(a.colorTexto, colorTextoPorDefecto);
        // La clave nueva tiene prioridad.
        await guardarColores(bd, principal: 0xFF654321);
        a = await leerAjustesNegocio(bd);
        expect(a.colorPrincipal, 0xFF654321);
      },
    );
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

  group('tema', () {
    test('contraste', () {
      expect(contraste(Colors.black, Colors.white), closeTo(21, 0.01));
      expect(contraste(Colors.white, Colors.white), closeTo(1, 0.01));
      expect(
        contraste(
          const Color(colorTextoPorDefecto),
          const Color(colorFondoPorDefecto),
        ),
        greaterThan(contrasteMinimo),
      );
    });

    test('esquema por defecto y personalizado', () {
      final e = esquemaDe(const AjustesNegocio());
      expect(e.primary, const Color(0xFFE91E63));
      expect(e.onPrimary, Colors.white);
      expect(e.surface, const Color(0xFFFFF8F7));
      expect(e.onSurface, const Color(0xFF22191A));
      expect(e.surfaceContainerLow, isNot(e.surface));

      final c = esquemaDe(
        const AjustesNegocio(
          colorFondo: 0xFF202020,
          colorPrincipal: 0xFFFFEB3B,
          colorTexto: 0xFFEEEEEE,
        ),
      );
      expect(c.primary, const Color(0xFFFFEB3B));
      expect(c.onPrimary, Colors.black);
      expect(c.surface, const Color(0xFF202020));
      expect(c.onSurface, const Color(0xFFEEEEEE));
      expect(c.brightness, Brightness.dark);
    });
  });

  group('respaldo', () {
    test('ida y vuelta incluye nombre y colores', () async {
      await guardarNombreNegocio(bd, 'Salón Luna');
      await guardarColores(
        bd,
        fondo: 0xFF112233,
        principal: 0xFFAABBCC,
        texto: 0xFF010203,
      );
      final texto = respaldoATexto(await exportarRespaldo(bd, versionApp: '1'));
      final otra = BaseDeDatos(NativeDatabase.memory());
      addTearDown(otra.close);
      await guardarNombreNegocio(otra, 'Otro');
      await importarRespaldo(otra, texto);
      final a = await leerAjustesNegocio(otra);
      expect(a.nombre, 'Salón Luna');
      expect(a.colorFondo, 0xFF112233);
      expect(a.colorPrincipal, 0xFFAABBCC);
      expect(a.colorTexto, 0xFF010203);
    });

    test(
      'respaldo con claves antiguas usa el primario como principal',
      () async {
        await importarRespaldo(
          bd,
          jsonEncode({
            'app': 'nailsCheck',
            'formato': 1,
            'versionBaseDeDatos': 6,
            'tablas': {
              'ajustes': [
                {'clave': 'color_primario', 'valor': '#123456'},
                {'clave': 'color_secundario', 'valor': '#ABCDEF'},
              ],
            },
          }),
        );
        final a = await leerAjustesNegocio(bd);
        expect(a.colorPrincipal, 0xFF123456);
        expect(a.colorFondo, colorFondoPorDefecto);
        expect(a.colorTexto, colorTextoPorDefecto);
      },
    );

    test('respaldo v5 sin tabla ajustes conserva los actuales', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarColores(bd, principal: 0xFF112233);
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
      expect(a.colorPrincipal, 0xFF112233);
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
      await guardarColores(
        bd,
        fondo: 0xFF112233,
        principal: 0xFFAABBCC,
        texto: 0xFF010203,
      );
      await borrarTodosLosDatos(bd);
      expect(await leerAjustesNegocio(bd), const AjustesNegocio());
    });

    test('datos de ejemplo conservan nombre y colores', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarColores(
        bd,
        fondo: 0xFF112233,
        principal: 0xFFAABBCC,
        texto: 0xFF010203,
      );
      await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 3, 11, 11, 7));
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Mío');
      expect(a.colorFondo, 0xFF112233);
      expect(a.colorPrincipal, 0xFFAABBCC);
      expect(a.colorTexto, 0xFF010203);
    });
  });
}
