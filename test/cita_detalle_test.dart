import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/tablas.dart' show EstadoCita;
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';

import 'ayuda_citas.dart';

Future<int> _preparar(BaseDeDatos bd) async {
  final clienteId = await bd
      .into(bd.clientes)
      .insert(ClientesCompanion.insert(nombre: 'Ana'));
  final servicioId = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
      );
  final inicio = DateTime.now().subtract(const Duration(hours: 2));
  return insertarCitaDirecta(
    bd,
    clienteId: clienteId,
    servicioId: servicioId,
    inicio: inicio,
    fin: inicio.add(const Duration(hours: 1)),
  );
}

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Completar pide confirmación y muestra el resumen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final citaId = (await tester.runAsync(() => _preparar(bd)))!;

    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: citaId),
      ),
    );
    await _esperar(tester);

    await tester.tap(find.text('Completada'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('¿Marcar la cita como completada?'), findsOneWidget);

    // "No" no cambia el estado.
    await tester.tap(find.text('No'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('¿Marcar la cita como completada?'), findsNothing);
    final cita = (await tester.runAsync(
      () => bd.select(bd.citas).getSingle(),
    ))!;
    expect(cita.estado, EstadoCita.programada);

    // Confirmar.
    await tester.tap(find.text('Completada'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Sí, completada'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Se completó la cita'), findsOneWidget);
    expect(find.text('Lleva 1 visita'), findsOneWidget);

    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(seconds: 1));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });

  testWidgets('muestra cada servicio con sus minutos, en orden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final citaId = (await tester.runAsync(() async {
      final id = await _preparar(bd);
      final gel = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 30),
          );
      await bd
          .into(bd.citaServicios)
          .insert(
            CitaServiciosCompanion.insert(
              citaId: id,
              servicioId: gel,
              orden: 1,
              duracionMinutos: 30,
            ),
          );
      return id;
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: citaId),
      ),
    );
    await _esperar(tester);

    expect(find.text('Servicios'), findsOneWidget);
    final a = tester.getTopLeft(find.text('Manicure · 60 min'));
    final b = tester.getTopLeft(find.text('Gel · 30 min'));
    expect(a.dy, lessThan(b.dy));
    expect(find.textContaining(r'$'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
