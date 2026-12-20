import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/logica/tema.dart';
import 'package:agenda_check/pantallas/agenda_pagina.dart';
import 'package:agenda_check/pantallas/calendario_inicio.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';
import 'package:agenda_check/widgets/franja_dias.dart';
import 'package:agenda_check/widgets/menu_inferior.dart';

// Miércoles a mediodía, dentro de la jornada de los datos de ejemplo.
final _ahora = DateTime(2026, 12, 9, 12, 10);

Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<BaseDeDatos> _abrir(WidgetTester tester, Size ventana) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = ventana;
  addTearDown(tester.view.reset);
  final bd = BaseDeDatos(NativeDatabase.memory());
  await tester.runAsync(() => cargarDatosDeEjemplo(bd, ahora: _ahora));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaDe(const AjustesNegocio()),
      home: InicioPagina(datos: DatosLocales(bd), reloj: () => _ahora),
    ),
  );
  await _esperar(tester);
  return bd;
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(bd.close);
}

Finder _enMenu(String texto) =>
    find.descendant(of: find.byType(MenuInferior), matching: find.text(texto));

void main() {
  // Con la fuente real: la de las pruebas es mucho más ancha y marcaría
  // desbordes que no existen.
  setUpAll(() async {
    final fuente = FontLoader('Nunito');
    for (final peso in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
      final bytes = File('assets/fonts/Nunito-$peso.ttf').readAsBytesSync();
      fuente.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await fuente.load();
  });

  testWidgets('En celular hay menú abajo con la Agenda al centro', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(390, 844));
    final x = [
      for (final t in ['Citas', 'Clientes', 'Agenda', 'Fidelidad', 'Más'])
        tester.getCenter(_enMenu(t)).dx,
    ];
    expect(x, [...x]..sort());
    expect(x[2], closeTo(195, 1));
    expect(find.byType(CalendarioInicio), findsOneWidget);
    expect(find.byTooltip('Nueva cita'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('Cambia de pestaña y Atrás regresa a la Agenda', (tester) async {
    final bd = await _abrir(tester, const Size(390, 844));
    await tester.tap(_enMenu('Clientes'));
    await _esperar(tester);
    expect(find.byType(ClientesPagina).hitTestable(), findsOneWidget);

    // La parte del círculo que sobresale de la barra también responde.
    final menu = tester.getTopLeft(find.byType(MenuInferior));
    await tester.tapAt(menu + const Offset(195, 5));
    await _esperar(tester);
    expect(find.byType(CalendarioInicio).hitTestable(), findsOneWidget);

    await tester.tap(_enMenu('Citas'));
    await _esperar(tester);
    expect(find.byType(AgendaPagina).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _esperar(tester);
    expect(find.byType(CalendarioInicio).hitTestable(), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('Abrir una página con varias pestañas visitadas no falla', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(390, 844));
    for (final t in ['Clientes', 'Citas', 'Fidelidad', 'Más']) {
      await tester.tap(_enMenu(t));
      await _esperar(tester);
    }
    expect(find.text('Disponibilidad').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Jornada laboral'));
    await _esperar(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(MenuInferior).hitTestable(), findsNothing);
    await _cerrar(tester, bd);
  });

  testWidgets('Servicios se abre desde Más', (tester) async {
    final bd = await _abrir(tester, const Size(390, 844));
    expect(_enMenu('Servicios'), findsNothing);
    await tester.tap(_enMenu('Más'));
    await _esperar(tester);
    await tester.tap(find.text('Servicios'));
    await _esperar(tester);
    expect(find.byType(ServiciosPagina).hitTestable(), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('Citas: las flechas cambian de semana y la franja de día', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(390, 844));
    await tester.tap(_enMenu('Citas'));
    await _esperar(tester);
    expect(find.text('miércoles 9 de diciembre'), findsOneWidget);
    final franja = find.byType(FranjaDias);
    Finder enFranja(String t) =>
        find.descendant(of: franja, matching: find.text(t));
    expect(enFranja('Hoy'), findsOneWidget);
    expect(find.text('7 – 13 dic'), findsOneWidget);
    expect(enFranja('7'), findsOneWidget);
    expect(enFranja('13'), findsOneWidget);
    // El panel de la tablet no sale en celular.
    expect(find.text('Próximos 7 días'), findsNothing);

    await tester.tap(enFranja('10'));
    await _esperar(tester);
    expect(find.text('jueves 10 de diciembre'), findsOneWidget);

    // Otra semana: se ven sus días y queda elegido el lunes.
    await tester.tap(find.byTooltip('Semana siguiente'));
    await _esperar(tester);
    expect(find.text('14 – 20 dic'), findsOneWidget);
    expect(find.text('lunes 14 de diciembre'), findsOneWidget);
    expect(enFranja('20'), findsOneWidget);
    expect(enFranja('Hoy'), findsNothing);
    // Al volver a la semana actual queda elegido hoy.
    await tester.tap(find.byTooltip('Semana anterior'));
    await _esperar(tester);
    expect(find.text('miércoles 9 de diciembre'), findsOneWidget);

    await tester.tap(find.byTooltip('Semana siguiente'));
    await _esperar(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Hoy'));
    await _esperar(tester);
    expect(find.text('miércoles 9 de diciembre'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('La semana es una lista por día y tocar un día lo abre', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(390, 844));
    expect(find.text('Mié 9 dic'), findsOneWidget);
    await tester.tap(find.text('Semana'));
    await _esperar(tester);
    expect(find.text('7 – 13 dic'), findsOneWidget);
    expect(find.text('Hoy, miércoles 9').hitTestable(), findsOneWidget);
    // Estando en la semana actual no hace falta el botón Hoy.
    expect(find.widgetWithText(FilledButton, 'Hoy'), findsNothing);

    await tester.tap(find.text('10').first);
    await _esperar(tester);
    expect(find.text('Jue 10 dic'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hoy'));
    await _esperar(tester);
    expect(find.text('Mié 9 dic'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  for (final v in const [
    Size(320, 568),
    Size(360, 640),
    Size(440, 956),
    Size(844, 390),
    Size(956, 440),
  ]) {
    testWidgets('Celular ${v.width} x ${v.height}: menú y sin desbordes', (
      tester,
    ) async {
      final bd = await _abrir(tester, v);
      expect(find.byType(MenuInferior), findsOneWidget);
      await tester.tap(find.text('Semana'));
      await _esperar(tester);
      for (final t in ['Más', 'Clientes', 'Fidelidad', 'Citas']) {
        await tester.tap(_enMenu(t));
        await _esperar(tester);
      }
      // Un día sin citas también cabe.
      final domingo = find.descendant(
        of: find.byType(FranjaDias),
        matching: find.text('13'),
      );
      if (domingo.evaluate().isNotEmpty) {
        await tester.tap(domingo);
        await _esperar(tester);
      } else {
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.byTooltip('Día siguiente').hitTestable());
          await _esperar(tester);
        }
      }
      expect(find.text('No hay citas este día.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _cerrar(tester, bd);
    });
  }

  testWidgets('Las páginas que se abren caben en un celular chico', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(360, 640));
    final navegador = tester.state<NavigatorState>(find.byType(Navigator));
    Future<void> revisar(String pagina) async {
      await _esperar(tester);
      expect(tester.takeException(), isNull, reason: pagina);
      navegador.popUntil((r) => r.isFirst);
      await _esperar(tester);
    }

    await tester.tap(_enMenu('Más'));
    await _esperar(tester);
    for (final t in [
      'Servicios',
      'Disponibilidad',
      'Jornada laboral',
      'Bloqueos',
      'Ajustes',
    ]) {
      await tester.scrollUntilVisible(
        find.text(t),
        60,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await tester.tap(find.text(t));
      await revisar(t);
    }
    await tester.tap(_enMenu('Agenda'));
    await _esperar(tester);
    await tester.tap(find.byTooltip('Nueva cita'));
    await revisar('Nueva cita');
    await tester.tap(find.text('Semana'));
    await _esperar(tester);
    await tester.tap(find.text('Siguiente'));
    await revisar('Detalle de la cita');
    await tester.tap(_enMenu('Clientes'));
    await _esperar(tester);
    await tester.tap(find.text('Abril Cervantes'));
    await revisar('Ficha del cliente');
    await _cerrar(tester, bd);
  });

  for (final v in const [
    Size(820, 1180),
    Size(800, 1280),
    Size(1024, 600),
    Size(1280, 800),
  ]) {
    testWidgets('Tablet ${v.width} x ${v.height}: tarjetas y sin menú', (
      tester,
    ) async {
      final bd = await _abrir(tester, v);
      expect(find.byType(MenuInferior), findsNothing);
      expect(find.text('Bloqueos'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _cerrar(tester, bd);
    });
  }
}
