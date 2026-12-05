import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/main.dart';
import 'package:nails_check/pantallas/inicio_pagina.dart';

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
  testWidgets('La pantalla de inicio muestra las tarjetas', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(NailsCheckApp(bd: bd));
    await _esperar(tester);

    expect(find.text('nailsCheck'), findsWidgets);
    expect(find.text('Agenda'), findsOneWidget);
    expect(find.text('Servicios'), findsOneWidget);
    expect(find.text('Clientas'), findsOneWidget);
    expect(find.text('Promociones'), findsOneWidget);
    expect(find.text('Jornada laboral'), findsOneWidget);
    expect(find.text('Bloqueos'), findsOneWidget);
    expect(find.text('Disponibilidad'), findsOneWidget);
    expect(find.text('Respaldo'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('El aviso de respaldo aparece si toca avisar', (tester) async {
    // Nunca respaldado y el recordatorio (todos los días) ya pasó.
    final ahora = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'respaldo_dia': ahora.weekday,
      'respaldo_minutos': 0,
    });
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(MaterialApp(home: InicioPagina(bd: bd)));
    await _esperar(tester);

    expect(
      find.text('No has hecho tu respaldo de esta semana.'),
      findsOneWidget,
    );
    expect(find.text('Respaldar ahora'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('El aviso no aparece con un respaldo reciente', (tester) async {
    final ahora = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'respaldo_dia': ahora.weekday,
      'respaldo_minutos': 0,
      'respaldo_ultimo': ahora.millisecondsSinceEpoch,
    });
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(MaterialApp(home: InicioPagina(bd: bd)));
    await _esperar(tester);

    expect(find.text('No has hecho tu respaldo de esta semana.'), findsNothing);

    await _cerrar(tester, bd);
  });
}
