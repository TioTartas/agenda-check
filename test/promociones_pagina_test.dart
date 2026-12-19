import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/bloqueos_pagina.dart';
import 'package:agenda_check/pantallas/promociones_pagina.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  testWidgets('Crear una promoción de descuento y verla en la lista', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());

    await tester.pumpWidget(
      MaterialApp(home: PromocionesPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);
    expect(find.textContaining('Todavía no hay promociones'), findsOneWidget);

    await tester.tap(find.text('Nueva promoción'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Fiel',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Visitas necesarias'),
      '10',
    );
    await tester.tap(find.text('Descuento'));
    await tester.pump(const Duration(seconds: 1));

    // Sin porcentaje: muestra error.
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Escribe un porcentaje entero entre 1 y 100'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, '% de descuento'),
      '30',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Fiel'), findsOneWidget);
    expect(
      find.text('Después de 10 visitas: 30% de descuento'),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('Servicios vacío: Agregar el primero abre la hoja y guarda', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(
      MaterialApp(home: ServiciosPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);
    expect(find.text('Aún no tienes servicios'), findsOneWidget);

    await tester.tap(find.text('Agregar el primero'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Nuevo servicio'), findsNWidgets(2)); // FAB + título

    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Escribe un nombre'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del servicio'),
      'Manicure',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duración (minutos)'),
      '45',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Manicure'), findsOneWidget);
    expect(find.textContaining('45 min'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Nuevo bloqueo abre una hoja alta y valida dentro de ella', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(
      MaterialApp(home: BloqueosPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);
    expect(find.textContaining('No hay bloqueos'), findsOneWidget);

    await tester.tap(find.text('Agregar bloqueo'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Nuevo bloqueo'), findsNWidgets(2)); // FAB + título
    expect(find.byType(FractionallySizedBox), findsWidgets);

    // Repetir sin fecha final: el error sale dentro de la hoja.
    await tester.tap(find.text('Repetir'));
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Elige hasta qué fecha se repite.'), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
