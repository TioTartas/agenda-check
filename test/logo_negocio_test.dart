import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/adjuntos_almacen.dart';
import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:agenda_check/pantallas/ajustar_logo_pagina.dart';
import 'package:agenda_check/pantallas/ajustes_pagina.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/barra_lateral.dart';
import 'package:agenda_check/widgets/logo_negocio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
const _claveImagen = ValueKey('logo_negocio_imagen');

// PNG real (rojo) de w x h; llamar dentro de runAsync en pruebas de widgets.
Future<Uint8List> _png(int w, int h) async {
  final grabador = ui.PictureRecorder();
  Canvas(grabador).drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..color = const Color(0xFFFF0000),
  );
  final img = await grabador.endRecording().toImage(w, h);
  final datos = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return datos!.buffer.asUint8List();
}

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

Future<BaseDeDatos> _crearBd(WidgetTester tester) async =>
    (await tester.runAsync(() async => BaseDeDatos(NativeDatabase.memory())))!;

void main() {
  group('repositorio', () {
    late BaseDeDatos bd;
    setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
    tearDown(() => bd.close());

    test('guardar, leer y quitar el logo', () async {
      expect(await leerLogoNegocio(bd), isNull);
      await guardarLogoNegocio(bd, _bytes);
      expect(await leerLogoNegocio(bd), _bytes);
      await quitarLogoNegocio(bd);
      expect(await leerLogoNegocio(bd), isNull);
    });

    test('verLogoNegocio emite al cambiar y no al cambiar colores', () async {
      final emitidos = <Uint8List?>[];
      final sub = verLogoNegocio(bd).listen(emitidos.add);
      await pumpEventQueue();
      expect(emitidos, [null]);

      await guardarLogoNegocio(bd, _bytes);
      await pumpEventQueue();
      expect(emitidos.length, 2);
      expect(emitidos.last, _bytes);

      await guardarColores(bd, principal: 0xFF112233);
      await guardarModoOscuro(bd, true);
      await pumpEventQueue();
      expect(emitidos.length, 2);

      await quitarLogoNegocio(bd);
      await pumpEventQueue();
      expect(emitidos.length, 3);
      expect(emitidos.last, isNull);
      await sub.cancel();
    });

    test('restablecer colores no toca el logo', () async {
      await guardarLogoNegocio(bd, _bytes);
      await guardarColores(bd, principal: 0xFF112233);
      await restablecerApariencia(bd);
      expect(await leerLogoNegocio(bd), _bytes);
    });

    test('cargar datos de ejemplo conserva el logo', () async {
      await guardarLogoNegocio(bd, _bytes);
      await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 5, 4, 10));
      expect(await leerLogoNegocio(bd), _bytes);
    });

    test('borrar todos los datos quita el logo', () async {
      await guardarLogoNegocio(bd, _bytes);
      await borrarTodosLosDatos(
        bd,
        almacen: AdjuntosAlmacen(Directory.systemTemp.createTempSync('lg')),
      );
      expect(await leerLogoNegocio(bd), isNull);
    });

    test('el respaldo lleva el logo y uno sin logo lo quita', () async {
      final b = BaseDeDatos(NativeDatabase.memory());
      addTearDown(b.close);
      await guardarNombreNegocio(bd, 'Salón Luna');
      await guardarLogoNegocio(bd, _bytes);
      final conLogo = respaldoATexto(
        await exportarRespaldo(bd, versionApp: '1'),
      );
      await importarRespaldo(b, conLogo);
      expect(await leerLogoNegocio(b), _bytes);

      await quitarLogoNegocio(bd);
      final sinLogo = respaldoATexto(
        await exportarRespaldo(bd, versionApp: '1'),
      );
      await importarRespaldo(b, sinLogo);
      expect(await leerLogoNegocio(b), isNull);
    });
  });

  group('widget', () {
    testWidgets('sin logo muestra las iniciales', (tester) async {
      final bd = await _crearBd(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LogoNegocio(datos: DatosLocales(bd), nombre: 'Salón Luna'),
          ),
        ),
      );
      await _esperar(tester);
      expect(find.text('SL'), findsOneWidget);
      expect(find.byKey(_claveImagen), findsNothing);
      await _cerrar(tester, bd);
    });

    testWidgets('con logo muestra la imagen y no las iniciales', (
      tester,
    ) async {
      final bd = await _crearBd(tester);
      await tester.runAsync(() async {
        await guardarLogoNegocio(bd, await _png(40, 40));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LogoNegocio(datos: DatosLocales(bd), nombre: 'Salón Luna'),
          ),
        ),
      );
      await _esperar(tester);
      expect(find.byKey(_claveImagen), findsOneWidget);
      expect(find.text('SL'), findsNothing);
      await _cerrar(tester, bd);
    });

    testWidgets('el inicio y la barra lateral muestran el logo', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1152, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bd = await _crearBd(tester);
      await tester.runAsync(() async {
        await guardarLogoNegocio(bd, await _png(40, 40));
      });

      await tester.pumpWidget(
        MaterialApp(home: InicioPagina(datos: DatosLocales(bd))),
      );
      await _esperar(tester);
      expect(find.byKey(_claveImagen), findsOneWidget);
      expect(find.text('AC'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(home: ClientesPagina(datos: DatosLocales(bd))),
      );
      await _esperar(tester);
      expect(
        find.descendant(
          of: find.byType(BarraLateral),
          matching: find.byKey(_claveImagen),
        ),
        findsOneWidget,
      );
      await _cerrar(tester, bd);
    });
  });

  group('ajustes', () {
    Future<(BaseDeDatos, String)> preparar(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1152, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bd = await _crearBd(tester);
      final ruta = (await tester.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('logo_prueba');
        final f = File('${dir.path}/logo.png');
        await f.writeAsBytes(await _png(300, 200));
        return f.path;
      }))!;
      await tester.pumpWidget(
        MaterialApp(
          home: AjustesPagina(
            datos: DatosLocales(bd),
            elegirImagenes: (_) async => [ruta],
          ),
        ),
      );
      await _esperar(tester);
      return (bd, ruta);
    }

    Future<void> abrirAjuste(WidgetTester tester) async {
      // El gesto y la lectura del archivo corren en la zona real para que la
      // E/S termine.
      await tester.runAsync(() async {
        await tester.tap(find.text('Elegir logo'));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump();
      await _esperar(tester);
      expect(find.byType(AjustarLogoPagina), findsOneWidget);
    }

    final botonGuardar = find.descendant(
      of: find.byType(AjustarLogoPagina),
      matching: find.text('Guardar'),
    );

    testWidgets('elegir, ajustar y guardar produce un PNG de 512x512', (
      tester,
    ) async {
      final (bd, _) = await preparar(tester);
      expect(find.text('Elegir logo'), findsOneWidget);
      expect(find.text('Quitar logo'), findsNothing);

      await abrirAjuste(tester);
      await tester.tap(botonGuardar);
      await tester.pump();
      await _esperar(tester);
      await _esperar(tester);

      expect(find.byType(AjustarLogoPagina), findsNothing);
      final png = await tester.runAsync(() => leerLogoNegocio(bd));
      expect(png, isNotNull);
      final tam = await tester.runAsync(() async {
        final c = await ui.instantiateImageCodec(png!);
        final f = await c.getNextFrame();
        return (f.image.width, f.image.height);
      });
      expect(tam, (512, 512));
      expect(find.text('Cambiar logo'), findsOneWidget);
      expect(find.text('Quitar logo'), findsOneWidget);
      expect(find.byKey(_claveImagen), findsOneWidget);
      await _cerrar(tester, bd);
    });

    testWidgets('arrastrar muy lejos no deja el logo vacío', (tester) async {
      final (bd, _) = await preparar(tester);
      await abrirAjuste(tester);
      await tester.drag(
        find.byType(InteractiveViewer),
        const Offset(3000, 2000),
      );
      await tester.pump();
      await tester.tap(botonGuardar);
      await tester.pump();
      await _esperar(tester);
      await _esperar(tester);

      final png = await tester.runAsync(() => leerLogoNegocio(bd));
      expect(png, isNotNull);
      final alfa = await tester.runAsync(() async {
        final c = await ui.instantiateImageCodec(png!);
        final f = await c.getNextFrame();
        final d = await f.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        const i = ((256 * 512) + 256) * 4;
        return d!.getUint8(i + 3);
      });
      expect(alfa, greaterThan(0));
      await _cerrar(tester, bd);
    });

    testWidgets('cancelar en el ajuste no guarda', (tester) async {
      final (bd, _) = await preparar(tester);
      await abrirAjuste(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AjustarLogoPagina),
          matching: find.text('Cancelar'),
        ),
      );
      await tester.pump();
      await _esperar(tester);
      expect(find.byType(AjustarLogoPagina), findsNothing);
      expect(await tester.runAsync(() => leerLogoNegocio(bd)), isNull);
      expect(find.text('Elegir logo'), findsOneWidget);
      await _cerrar(tester, bd);
    });

    testWidgets('quitar el logo pide confirmación y vuelve a iniciales', (
      tester,
    ) async {
      final (bd, _) = await preparar(tester);
      await tester.runAsync(() async {
        await guardarLogoNegocio(bd, await _png(40, 40));
      });
      await _esperar(tester);
      expect(find.text('Quitar logo'), findsOneWidget);
      expect(find.byKey(_claveImagen), findsOneWidget);

      await tester.tap(find.text('Quitar logo'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.widgetWithText(FilledButton, 'Quitar'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);

      expect(find.byKey(_claveImagen), findsNothing);
      expect(find.text('Elegir logo'), findsOneWidget);
      expect(find.text('AC'), findsOneWidget);
      expect(await tester.runAsync(() => leerLogoNegocio(bd)), isNull);
      await _cerrar(tester, bd);
    });
  });
}
