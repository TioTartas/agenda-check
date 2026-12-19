import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/agenda_pagina.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';

import 'ayuda_citas.dart';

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
      final clienteId = await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Marta Pérez'));
      final servicioId = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 60),
          );
      final n = DateTime.now();
      final inicio = DateTime(n.year, n.month, n.day, 10);
      await insertarCitaDirecta(
        bd,
        clienteId: clienteId,
        servicioId: servicioId,
        inicio: inicio,
        fin: inicio.add(const Duration(hours: 1)),
      );
    });

    await tester.pumpWidget(_app(AgendaPagina(datos: DatosLocales(bd))));
    await _esperar(tester);

    expect(find.textContaining('Marta Pérez'), findsWidgets);
    expect(find.textContaining('Gel'), findsWidgets);

    await _cerrar(tester, bd);
  });

  testWidgets('El paso de cliente ofrece crear y filtra', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(() async {
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ána López'));
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Beatriz'));
    });

    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);

    expect(find.text('Paso 1 de 4 · Cliente'), findsOneWidget);
    expect(find.text('Crear nuevo cliente'), findsOneWidget);
    expect(find.text('Ána López'), findsOneWidget);
    expect(find.text('Beatriz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ána López'), findsOneWidget);
    expect(find.text('Beatriz'), findsNothing);
    expect(find.text('Crear nuevo cliente'), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
