import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/logica/formato.dart';
import 'package:agenda_check/pantallas/respaldo_pagina.dart';

Future<BaseDeDatos> _abrir(
  WidgetTester tester,
  Map<String, Object> prefs,
) async {
  SharedPreferences.setMockInitialValues(prefs);
  final bd = (await tester.runAsync(
    () async => BaseDeDatos(NativeDatabase.memory()),
  ))!;
  await tester.pumpWidget(
    MaterialApp(home: RespaldoPagina(datos: DatosLocales(bd))),
  );
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
  return bd;
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('Sin respaldos muestra el texto y los controles', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _abrir(tester, {});

    expect(find.text('Todavía no has hecho ningún respaldo.'), findsOneWidget);
    expect(find.text('Local'), findsOneWidget);
    expect(find.text('En la nube'), findsOneWidget);
    expect(find.text('Respaldar ahora'), findsOneWidget);
    expect(find.text('Importar respaldo…'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Con respaldo viejo y recordatorio pasado muestra advertencia', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ahora = DateTime.now();
    final bd = await _abrir(tester, {
      'respaldo_dia': ahora.weekday,
      'respaldo_minutos': 0,
      'respaldo_ultimo': ahora
          .subtract(const Duration(days: 8))
          .millisecondsSinceEpoch,
    });

    expect(find.byIcon(Icons.warning_amber), findsWidgets);
    expect(find.textContaining('hace 8 días'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Elegir Local lo guarda en las preferencias', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _abrir(tester, {});

    await tester.tap(find.text('Local'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 1));

    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getString('respaldo_destino'), 'local');

    await _cerrar(tester, bd);
  });

  testWidgets('Próximo recordatorio omite el ciclo que ya tiene respaldo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ahora = DateTime.now();
    final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
    final bd = await _abrir(tester, {
      'respaldo_dia': manana.weekday,
      'respaldo_minutos': 12 * 60,
      'respaldo_ultimo': ahora.millisecondsSinceEpoch,
    });

    final esperado = DateTime(manana.year, manana.month, manana.day + 7, 12);
    expect(
      find.textContaining(
        'Próximo recordatorio: ${diaSemanaNombre(esperado.weekday)} '
        '${fechaCorta(esperado)} a las 12:00',
      ),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('Sin jornada abierta la etiqueta dice hora por defecto', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _abrir(tester, {});

    expect(find.text('(hora por defecto)'), findsOneWidget);
    expect(find.text('(fin de tu jornada)'), findsNothing);

    await _cerrar(tester, bd);
  });

  Future<void> abrirDialogoBorrar(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Borrar todos los datos…'));
    await tester.tap(find.text('Borrar todos los datos…'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Borrar todo se habilita al escribir BORRAR y borra', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.runAsync(
      () =>
          bd.into(bd.clientes).insert(ClientesCompanion.insert(nombre: 'Ana')),
    );
    final copias = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RespaldoPagina(
          datos: DatosLocales(bd),
          copiaAutomatica: (prefijo) async => copias.add(prefijo),
        ),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    await abrirDialogoBorrar(tester);
    expect(find.text('¿Borrar todos los datos?'), findsOneWidget);
    expect(find.textContaining('Se borrarán 1 clientes'), findsOneWidget);
    FilledButton boton() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Borrar todo'),
    );
    expect(boton().onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'borr');
    await tester.pump();
    expect(boton().onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'borrar');
    await tester.pump();
    expect(boton().onPressed, isNotNull);

    await tester.tap(find.widgetWithText(FilledButton, 'Borrar todo'));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(copias, ['antes_de_borrar']);
    final cuantas = await tester.runAsync(
      () => bd.select(bd.clientes).get().then((l) => l.length),
    );
    expect(cuantas, 0);
    expect(find.text('Se borraron todos los datos.'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Cancelar no borra nada', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _abrir(tester, {});
    await tester.runAsync(
      () =>
          bd.into(bd.clientes).insert(ClientesCompanion.insert(nombre: 'Ana')),
    );

    await abrirDialogoBorrar(tester);
    await tester.tap(find.text('Cancelar'));
    await tester.pump(const Duration(seconds: 1));

    final cuantas = await tester.runAsync(
      () => bd.select(bd.clientes).get().then((l) => l.length),
    );
    expect(cuantas, 1);

    await _cerrar(tester, bd);
  });
}
