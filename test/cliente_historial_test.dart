import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/cliente_detalle_pagina.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';

import 'ayuda_citas.dart';

void main() {
  testWidgets('El historial separa citas próximas y anteriores', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());

    // La base de datos usa E/S real: fuera del reloj falso de testWidgets.
    final cliente = (await tester.runAsync(() async {
      final clienteId = await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana'));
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
        await insertarCitaDirecta(
          bd,
          clienteId: clienteId,
          servicioId: servicioId,
          inicio: inicio,
          fin: inicio.add(const Duration(hours: 1)),
        );
      }
      return bd.select(bd.clientes).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClienteDetallePagina(datos: DatosLocales(bd), cliente: cliente),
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

  testWidgets('La ficha ofrece Agendar cita con ese cliente', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final cliente = (await tester.runAsync(() async {
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana'));
      return bd.select(bd.clientes).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClienteDetallePagina(datos: DatosLocales(bd), cliente: cliente),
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
    expect(form.clienteInicial?.id, cliente.id);
    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
