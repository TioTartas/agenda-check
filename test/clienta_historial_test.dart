import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/pantallas/clienta_detalle_pagina.dart';
import 'package:nails_check/pantallas/cita_formulario_pagina.dart';

void main() {
  testWidgets('El historial separa citas próximas y anteriores', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());

    // La base de datos usa E/S real: fuera del reloj falso de testWidgets.
    final clienta = (await tester.runAsync(() async {
      final clientaId = await bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Ana'));
      final servicioId = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(
              nombre: 'Gel especial',
              duracionMinutos: 60,
            ),
          );
      final ahora = DateTime.now();
      for (final dias in [-5, 5]) {
        final inicio = ahora.add(Duration(days: dias));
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
      return bd.select(bd.clientas).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClientaDetallePagina(bd: bd, clienta: clienta),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Próximas'), findsOneWidget);
    expect(find.text('Anteriores'), findsOneWidget);
    expect(find.textContaining('Gel especial'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });

  testWidgets('La ficha ofrece Agendar cita con esa clienta', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final clienta = (await tester.runAsync(() async {
      await bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Ana'));
      return bd.select(bd.clientas).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClientaDetallePagina(bd: bd, clienta: clienta),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Agendar una'), findsOneWidget);
    await tester.tap(find.text('Agendar cita'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    final form = tester.widget<CitaFormularioPagina>(
      find.byType(CitaFormularioPagina),
    );
    expect(form.clientaInicial?.id, clienta.id);
    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
