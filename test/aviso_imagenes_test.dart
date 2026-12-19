import 'dart:io';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/adjuntos_almacen.dart';
import 'package:agenda_check/datos/adjuntos_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/logica/formato.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'ayuda_citas.dart';

Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late Directory tmp;
  late BaseDeDatos bd;

  Future<void> preparar(WidgetTester t) async {
    t.view.physicalSize = const Size(1000, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('aviso_imagenes');
      almacenAdjuntos = AdjuntosAlmacen(Directory(p.join(tmp.path, 'base')));
      bd = BaseDeDatos(NativeDatabase.memory());
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana'));
      await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
          );
    });
  }

  Future<void> cerrar(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await t.runAsync(() async {
      await bd.close();
      await tmp.delete(recursive: true);
    });
  }

  Future<int> crear(WidgetTester t, DateTime fin, EstadoCita estado) async {
    return (await t.runAsync(() async {
      final id = await insertarCitaDirecta(
        bd,
        clienteId: 1,
        servicioId: 1,
        inicio: fin.subtract(const Duration(hours: 1)),
        fin: fin,
        estado: Value(estado),
      );
      await insertarAdjuntos(bd, id, ['a.jpg']);
      return id;
    }))!;
  }

  Future<void> abrir(WidgetTester t, int id) async {
    await t.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: id),
      ),
    );
    await _esperar(t);
    await _esperar(t);
  }

  testWidgets('completada muestra la fecha de borrado', (tester) async {
    await preparar(tester);
    final fin = DateTime.now().subtract(const Duration(days: 2));
    final id = await crear(tester, fin, EstadoCita.completada);
    await abrir(tester, id);
    expect(
      find.text(
        'Estas imágenes se borrarán el ${fechaCorta(fechaBorradoImagenes(fin))}',
      ),
      findsOneWidget,
    );
    await cerrar(tester);
  });

  testWidgets('si el plazo ya pasó dice pronto', (tester) async {
    await preparar(tester);
    final fin = DateTime.now().subtract(const Duration(days: 10));
    final id = await crear(tester, fin, EstadoCita.cancelada);
    await abrir(tester, id);
    expect(find.text('Estas imágenes se borrarán pronto'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('programada no muestra el aviso', (tester) async {
    await preparar(tester);
    final fin = DateTime.now().add(const Duration(days: 1));
    final id = await crear(tester, fin, EstadoCita.programada);
    await abrir(tester, id);
    expect(find.textContaining('se borrarán'), findsNothing);
    await cerrar(tester);
  });
}
