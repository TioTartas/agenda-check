import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/tablas.dart' show EstadoCita, TipoPremio;
import 'package:agenda_check/pantallas/cliente_detalle_pagina.dart';

import 'ayuda_citas.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

// Abre la ficha de un cliente con un premio pendiente y uno reclamado.
Future<BaseDeDatos> _abrir(WidgetTester tester, Size tamano) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final bd = BaseDeDatos(NativeDatabase.memory());
  final cliente = (await tester.runAsync(() async {
    final cid = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    final sid = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
    final inicio = DateTime.now().subtract(const Duration(days: 3));
    await insertarCitaDirecta(
      bd,
      clienteId: cid,
      servicioId: sid,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
      estado: const Value(EstadoCita.completada),
    );
    final pid = await bd
        .into(bd.promociones)
        .insert(
          PromocionesCompanion.insert(
            nombre: 'Frecuente',
            visitasNecesarias: 5,
            tipoPremio: TipoPremio.servicioGratis,
          ),
        );
    await bd
        .into(bd.premios)
        .insert(
          PremiosCompanion.insert(
            clienteId: cid,
            promocionId: pid,
            ganadoEl: DateTime(2026, 11, 20),
            reclamadoEl: Value(DateTime(2026, 11, 25)),
          ),
        );
    await bd
        .into(bd.premios)
        .insert(
          PremiosCompanion.insert(
            clienteId: cid,
            promocionId: pid,
            ganadoEl: DateTime(2026, 12, 10),
          ),
        );
    return bd.select(bd.clientes).getSingle();
  }))!;
  await tester.pumpWidget(
    MaterialApp(
      home: ClienteDetallePagina(datos: DatosLocales(bd), cliente: cliente),
    ),
  );
  await _esperar(tester);
  await _esperar(tester);
  await tester.scrollUntilVisible(
    find.text('Marcar como reclamado'),
    300,
    scrollable: find.byType(Scrollable).first,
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
  testWidgets('teléfono: texto arriba en una línea y botón debajo', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(411, 914));
    expect(tester.takeException(), isNull);

    final titulos = find.text('1 servicio gratis');
    expect(titulos, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      // Una sola línea, no una columna de letras.
      expect(tester.getSize(titulos.at(i)).height, lessThan(30));
      expect(tester.getSize(titulos.at(i)).width, greaterThan(100));
    }
    // El botón queda debajo del texto del premio pendiente (el más cercano
    // por encima de él) y alineado a su izquierda.
    final boton = find.text('Marcar como reclamado');
    final yBoton = tester.getTopLeft(boton).dy;
    final arriba = [
      for (var i = 0; i < 2; i++)
        if (tester.getBottomLeft(titulos.at(i)).dy <= yBoton) titulos.at(i),
    ];
    expect(arriba, isNotEmpty);
    expect(
      tester.getTopLeft(boton).dx - tester.getTopLeft(arriba.last).dx,
      lessThan(40),
    );
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.textContaining('Reclamado el'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('teléfono: Marcar como reclamado sigue funcionando', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(411, 914));
    await tester.tap(find.text('Marcar como reclamado'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('¿En qué cita lo usó?'), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(ListTile),
          )
          .first,
    );
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);
    expect(find.text('Marcar como reclamado'), findsNothing);
    expect(find.textContaining('Reclamado el'), findsNWidgets(2));
    await _cerrar(tester, bd);
  });

  testWidgets('tablet: chip y botón a la derecha, en la misma fila', (
    tester,
  ) async {
    final bd = await _abrir(tester, const Size(1280, 800));
    expect(tester.takeException(), isNull);
    final boton = find.text('Marcar como reclamado');
    final titulos = find.text('1 servicio gratis');
    expect(titulos, findsNWidgets(2));
    // El botón está a la derecha del texto y a su altura.
    final yBoton = tester.getCenter(boton).dy;
    final delPendiente = [
      for (var i = 0; i < 2; i++)
        if ((tester.getCenter(titulos.at(i)).dy - yBoton).abs() < 40)
          titulos.at(i),
    ];
    expect(delPendiente, hasLength(1));
    expect(
      tester.getTopLeft(boton).dx,
      greaterThan(tester.getTopRight(delPendiente.first).dx),
    );
    await _cerrar(tester, bd);
  });
}
