import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/pantallas/calendario_inicio.dart';
import 'package:nails_check/pantallas/cita_detalle_pagina.dart';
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

Future<void> _insertarCita(BaseDeDatos bd) async {
  final clientaId = await bd
      .into(bd.clientas)
      .insert(ClientasCompanion.insert(nombre: 'Ana'));
  final servicioId = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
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
}

void main() {
  testWidgets(
    'El calendario muestra la cita, cambia a semana y abre el detalle',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final bd = (await tester.runAsync(() async {
        final b = BaseDeDatos(NativeDatabase.memory());
        await _insertarCita(b);
        return b;
      }))!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CalendarioInicio(bd: bd)),
        ),
      );
      await _esperar(tester);

      expect(find.textContaining('Ana'), findsOneWidget);
      expect(find.text('Sin citas'), findsNothing);

      await tester.tap(find.text('Semana'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.text('10:00 Ana'), findsOneWidget);

      await tester.tap(find.text('Día'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);

      await tester.tap(find.textContaining('Ana'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.byType(CitaDetallePagina), findsOneWidget);

      await _cerrar(tester, bd);
    },
  );

  testWidgets('Sin citas el calendario lo indica', (tester) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CalendarioInicio(bd: bd)),
      ),
    );
    await _esperar(tester);
    expect(find.text('Sin citas'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('El inicio en tablet cabe sin desbordes', (tester) async {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(MaterialApp(home: InicioPagina(bd: bd)));
    await _esperar(tester);
    expect(find.text('Citas'), findsOneWidget);
    expect(find.text('Respaldo'), findsOneWidget);
    double ancho(String t) => tester
        .getSize(find.ancestor(of: find.text(t), matching: find.byType(Card)))
        .width;
    final ref = ancho('Respaldo');
    for (final t in ['Citas', 'Fidelidad', 'Servicios', 'Clientas']) {
      expect(ancho(t), closeTo(ref, 0.5), reason: t);
    }
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });
}
