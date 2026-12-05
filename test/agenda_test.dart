import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/pantallas/agenda_pagina.dart';
import 'package:nails_check/pantallas/elegir_clienta_dialogo.dart';

Widget _app(Widget hijo) => MaterialApp(
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('es')],
  locale: const Locale('es'),
  home: hijo,
);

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
  testWidgets('La agenda muestra la cita de hoy', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(() async {
      final clientaId = await bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Marta Pérez'));
      final servicioId = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 60),
          );
      final n = DateTime.now();
      final inicio = DateTime(n.year, n.month, n.day, 10);
      await bd
          .into(bd.citas)
          .insert(
            CitasCompanion.insert(
              clientaId: clientaId,
              servicioId: servicioId,
              inicio: inicio,
              fin: inicio.add(const Duration(hours: 1)),
            ),
          );
    });

    await tester.pumpWidget(_app(AgendaPagina(bd: bd)));
    await _esperar(tester);

    expect(find.textContaining('Marta Pérez'), findsWidgets);
    expect(find.textContaining('Gel'), findsWidgets);

    await _cerrar(tester, bd);
  });

  testWidgets('elegirClienta ofrece crear y filtra', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(() async {
      await bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Ána López'));
      await bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Beatriz'));
    });

    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => elegirClienta(context, bd),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(find.text('Elegir clienta'), findsOneWidget);
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect((tiles.first.title as Text).data, 'Crear nueva clienta');
    expect(find.text('Ána López'), findsOneWidget);
    expect(find.text('Beatriz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ána López'), findsOneWidget);
    expect(find.text('Beatriz'), findsNothing);
    expect(find.text('Crear nueva clienta'), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
