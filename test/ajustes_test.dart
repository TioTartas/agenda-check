import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:agenda_check/logica/tema.dart';

Future<void> _fila(BaseDeDatos bd, String clave, String valor) => bd
    .into(bd.ajustes)
    .insertOnConflictUpdate(
      AjustesCompanion.insert(clave: clave, valor: valor),
    );

String _respaldoConAjustes(Map<String, String> filas) => jsonEncode({
  'app': 'nailsCheck',
  'formato': 1,
  'versionBaseDeDatos': 6,
  'tablas': {
    'ajustes': [
      for (final e in filas.entries) {'clave': e.key, 'valor': e.value},
    ],
  },
});

void main() {
  late BaseDeDatos bd;
  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() => bd.close());

  group('repo de ajustes', () {
    test('valores por defecto', () async {
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Agenda Check');
      expect(a.oscuro, false);
      expect(a.colorFondo, 0xFFFAFAFA);
      expect(a.colorPrincipal, 0xFF4F5BD5);
      expect(a.colorTextoClaro, 0xFF1F1D24);
      expect(a.colorTextoOscuro, 0xFFE6E1EA);
      expect(a.colorTexto, 0xFF1F1D24);
      expect(await verAjustesNegocio(bd).first, a);
    });

    test('guardar nombre (con trim), modo y colores', () async {
      await guardarNombreNegocio(bd, '  Uñas Ana ');
      await guardarModoOscuro(bd, true);
      await guardarColores(
        bd,
        principal: 0xFFAABBCC,
        textoClaro: 0xFF010203,
        textoOscuro: 0xFFF1F2F3,
      );
      final a = await leerAjustesNegocio(bd);
      expect(a.nombre, 'Uñas Ana');
      expect(a.oscuro, true);
      expect(a.colorFondo, 0xFF121212);
      expect(a.colorTexto, 0xFFF1F2F3);
      expect(a.colorTextoClaro, 0xFF010203);
      expect(a.colorPrincipal, 0xFFAABBCC);
      await guardarModoOscuro(bd, false);
      expect((await leerAjustesNegocio(bd)).colorTexto, 0xFF010203);
      // Guardar solo uno no toca los otros.
      await guardarColores(bd, principal: 0xFF000000);
      final b = await leerAjustesNegocio(bd);
      expect(b.colorTextoClaro, 0xFF010203);
      expect(b.colorTextoOscuro, 0xFFF1F2F3);
    });

    test('el stream emite los cambios', () async {
      final futuro = verAjustesNegocio(bd)
          .map((a) => a.nombre)
          .distinct()
          .take(2)
          .toList();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await guardarNombreNegocio(bd, 'Nuevo');
      expect(await futuro, ['Agenda Check', 'Nuevo']);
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
      'restablecer deja modo claro y colores por defecto, conserva el nombre',
      () async {
        await guardarNombreNegocio(bd, 'Mi salón');
        await guardarModoOscuro(bd, true);
        await guardarColores(
          bd,
          principal: 0xFFAABBCC,
          textoClaro: 0xFF010203,
          textoOscuro: 0xFFF1F2F3,
        );
        await _fila(bd, 'color_primario', '#123456');
        await _fila(bd, 'color_fondo', '#000000');
        await restablecerApariencia(bd);
        expect(
          await leerAjustesNegocio(bd),
          const AjustesNegocio(nombre: 'Mi salón'),
        );
      },
    );
  });

  group('compatibilidad con claves anteriores', () {
    test(
      'primario -> principal; texto -> texto claro; secundario se ignora',
      () async {
        await _fila(bd, 'color_primario', '#123456');
        await _fila(bd, 'color_secundario', '#ABCDEF');
        await _fila(bd, 'color_texto', '#654321');
        final a = await leerAjustesNegocio(bd);
        expect(a.colorPrincipal, 0xFF123456);
        expect(a.colorTextoClaro, 0xFF654321);
        expect(a.colorTextoOscuro, colorTextoOscuroPorDefecto);
        expect(a.oscuro, false);
        // La clave nueva tiene prioridad.
        await guardarColores(bd, principal: 0xFF111111, textoClaro: 0xFF222222);
        final b = await leerAjustesNegocio(bd);
        expect(b.colorPrincipal, 0xFF111111);
        expect(b.colorTextoClaro, 0xFF222222);
      },
    );

    test(
      'fondo oscuro antiguo -> modo oscuro; fondo claro se ignora',
      () async {
        await _fila(bd, 'color_fondo', '#202020');
        expect((await leerAjustesNegocio(bd)).oscuro, true);
        await _fila(bd, 'color_fondo', '#FFF8F7');
        expect((await leerAjustesNegocio(bd)).oscuro, false);
        await _fila(bd, 'color_fondo', '#202020');
        // El modo explícito manda sobre el fondo antiguo.
        await guardarModoOscuro(bd, false);
        expect((await leerAjustesNegocio(bd)).oscuro, false);
      },
    );

    test(
      'respaldo con claves antiguas se importa con las mismas reglas',
      () async {
        await importarRespaldo(
          bd,
          _respaldoConAjustes({
            'color_primario': '#123456',
            'color_secundario': '#ABCDEF',
            'color_texto': '#654321',
            'color_fondo': '#101010',
          }),
        );
        final a = await leerAjustesNegocio(bd);
        expect(a.colorPrincipal, 0xFF123456);
        expect(a.colorTextoClaro, 0xFF654321);
        expect(a.oscuro, true);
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
    test('texto por defecto cumple contraste con fondo y tarjeta', () {
      for (final oscuro in [false, true]) {
        final a = AjustesNegocio(oscuro: oscuro);
        final texto = Color(a.colorTexto);
        for (final f in [Color(a.colorFondo), colorTarjeta(a)]) {
          expect(contraste(texto, f), greaterThanOrEqualTo(contrasteMinimo));
        }
      }
    });

    test('contraste', () {
      expect(contraste(Colors.black, Colors.white), closeTo(21, 0.01));
      expect(contraste(Colors.white, Colors.white), closeTo(1, 0.01));
    });

    for (final oscuro in [false, true]) {
      test('esquema por defecto (${oscuro ? 'oscuro' : 'claro'})', () {
        final a = AjustesNegocio(oscuro: oscuro);
        final e = esquemaDe(a);
        expect(e.brightness, oscuro ? Brightness.dark : Brightness.light);
        expect(e.primary, const Color(0xFF4F5BD5));
        expect(e.onPrimary, Colors.white);
        expect(e.surface, Color(a.colorFondo));
        expect(e.onSurface, Color(a.colorTexto));
        // Las tarjetas se ven teñidas, distintas del fondo.
        expect(e.surfaceContainerLow, isNot(e.surface));
        expect(e.surfaceContainerLow, colorTarjeta(a));
        // Legibilidad de los defaults: texto sobre fondo y sobre tarjetas.
        for (final fondo in [
          e.surface,
          e.surfaceContainerLow,
          e.surfaceContainer,
          e.surfaceContainerHigh,
          e.surfaceContainerHighest,
        ]) {
          expect(contraste(e.onSurface, fondo), greaterThanOrEqualTo(4.5));
          expect(
            contraste(e.onSurfaceVariant, fondo),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(contraste(e.onPrimary, e.primary), greaterThanOrEqualTo(4.0));
      });
    }

    test(
      'principal personalizado fuerza primary y onPrimary por contraste',
      () {
        final e = esquemaDe(const AjustesNegocio(colorPrincipal: 0xFFFFEB3B));
        expect(e.primary, const Color(0xFFFFEB3B));
        expect(e.onPrimary, Colors.black);
      },
    );
  });

  group('respaldo', () {
    test('ida y vuelta incluye nombre, modo y colores', () async {
      await guardarNombreNegocio(bd, 'Salón Luna');
      await guardarModoOscuro(bd, true);
      await guardarColores(
        bd,
        principal: 0xFFAABBCC,
        textoClaro: 0xFF010203,
        textoOscuro: 0xFFF1F2F3,
      );
      final texto = respaldoATexto(await exportarRespaldo(bd, versionApp: '1'));
      final otra = BaseDeDatos(NativeDatabase.memory());
      addTearDown(otra.close);
      await guardarNombreNegocio(otra, 'Otro');
      await importarRespaldo(otra, texto);
      expect(await leerAjustesNegocio(otra), await leerAjustesNegocio(bd));
      final a = await leerAjustesNegocio(otra);
      expect(a.nombre, 'Salón Luna');
      expect(a.oscuro, true);
      expect(a.colorTextoOscuro, 0xFFF1F2F3);
    });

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

    test('borrarTodosLosDatos resetea nombre, modo y colores', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarModoOscuro(bd, true);
      await guardarColores(bd, principal: 0xFFAABBCC, textoOscuro: 0xFF010203);
      await borrarTodosLosDatos(bd);
      expect(await leerAjustesNegocio(bd), const AjustesNegocio());
    });

    test('datos de ejemplo conservan nombre, modo y colores', () async {
      await guardarNombreNegocio(bd, 'Mío');
      await guardarModoOscuro(bd, true);
      await guardarColores(
        bd,
        principal: 0xFFAABBCC,
        textoClaro: 0xFF010203,
        textoOscuro: 0xFFF1F2F3,
      );
      final antes = await leerAjustesNegocio(bd);
      await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 3, 11, 11, 7));
      expect(await leerAjustesNegocio(bd), antes);
    });
  });
}
