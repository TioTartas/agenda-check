import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('El buscador filtra la lista de clientes', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(() async {
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana'));
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Beatriz'));
    });

    await tester.pumpWidget(
      MaterialApp(home: ClientesPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Beatriz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bea');
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Ana'), findsNothing);
    expect(find.text('Beatriz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('No hay clientes que coincidan con "zzz".'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
