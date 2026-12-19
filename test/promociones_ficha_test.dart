import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/promociones_repo.dart';
import 'package:agenda_check/datos/tablas.dart' show EstadoCita, TipoPremio;
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/pantallas/cliente_detalle_pagina.dart';

import 'ayuda_citas.dart';

Future<int> _cliente(BaseDeDatos bd) =>
    bd.into(bd.clientes).insert(ClientesCompanion.insert(nombre: 'Ana'));

Future<int> _servicio(BaseDeDatos bd) => bd
    .into(bd.servicios)
    .insert(ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60));

Future<int> _cita(
  BaseDeDatos bd,
  int clienteId,
  int servicioId,
  Duration atras,
  EstadoCita estado,
) {
  final inicio = DateTime.now().subtract(atras);
  return insertarCitaDirecta(
    bd,
    clienteId: clienteId,
    servicioId: servicioId,
    inicio: inicio,
    fin: inicio.add(const Duration(hours: 1)),
    estado: Value(estado),
  );
}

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

void _pantallaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Ficha: suscribirse desde el diálogo', (tester) async {
    _pantallaGrande(tester);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final cliente = (await tester.runAsync(() async {
      await _cliente(bd);
      await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 3,
        tipoPremio: TipoPremio.servicioGratis,
      );
      return bd.select(bd.clientes).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClienteDetallePagina(datos: DatosLocales(bd), cliente: cliente),
      ),
    );
    await _esperar(tester);
    expect(find.text('Sin promoción'), findsOneWidget);

    await _tocar(tester, find.text('Suscribir a promoción'));
    await _esperar(tester);
    expect(find.text('Elegir promoción'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.textContaining('Frecuente').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Suscribir'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Lleva 0 de 3 · Le faltan 3'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Ficha: premio pendiente se marca como reclamado', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final cliente = (await tester.runAsync(() async {
      final cid = await _cliente(bd);
      final sid = await _servicio(bd);
      // Cambio: el premio ahora se gana en la cita N-ésima (la 2.ª), así que
      // se necesita una 3.ª cita libre para poder reclamarlo.
      for (final dias in [12, 11, 10]) {
        await _cita(bd, cid, sid, Duration(days: dias), EstadoCita.completada);
      }
      final pid = await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 2,
        tipoPremio: TipoPremio.servicioGratis,
      );
      await suscribir(bd, cid, pid, conservarVisitas: true);
      return bd.select(bd.clientes).getSingle();
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClienteDetallePagina(datos: DatosLocales(bd), cliente: cliente),
      ),
    );
    await _esperar(tester);
    await _esperar(tester);
    expect(find.text('Pendiente'), findsOneWidget);

    await _tocar(tester, find.text('Marcar como reclamado'));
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

    expect(find.textContaining('Reclamado el'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Cita: completar hasta la meta muestra el premio ganado', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final citaId = (await tester.runAsync(() async {
      final cid = await _cliente(bd);
      final sid = await _servicio(bd);
      final pid = await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 1,
        tipoPremio: TipoPremio.servicioGratis,
      );
      await suscribir(bd, cid, pid, conservarVisitas: true);
      return _cita(
        bd,
        cid,
        sid,
        const Duration(hours: 2),
        EstadoCita.programada,
      );
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: citaId),
      ),
    );
    await _esperar(tester);

    await tester.tap(find.text('Completada'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.text('Sí, completada'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    // Al ganar premio se muestra la celebración (ya no el diálogo simple).
    expect(find.textContaining('ganó un premio'), findsOneWidget);

    await tester.tap(find.text('¡Listo!'));
    await tester.pump(const Duration(seconds: 1));
    await _cerrar(tester, bd);
  });

  testWidgets('Cita: usar un premio pendiente', (tester) async {
    _pantallaGrande(tester);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final citaId = (await tester.runAsync(() async {
      final cid = await _cliente(bd);
      final sid = await _servicio(bd);
      await _cita(
        bd,
        cid,
        sid,
        const Duration(days: 10),
        EstadoCita.completada,
      );
      final pid = await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 1,
        tipoPremio: TipoPremio.servicioGratis,
      );
      await suscribir(bd, cid, pid, conservarVisitas: true);
      return _cita(
        bd,
        cid,
        sid,
        const Duration(hours: 2),
        EstadoCita.programada,
      );
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: citaId),
      ),
    );
    await _esperar(tester);

    await tester.tap(find.text('Completada'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('Usó un premio en esta cita'), findsOneWidget);
    await tester.tap(find.text('Usó un premio en esta cita'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Sí, completada'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);
    await _esperar(tester);
    await _esperar(tester);
    await _esperar(tester);
    await _esperar(tester);

    expect(find.textContaining('Se usó el premio'), findsOneWidget);

    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(seconds: 1));
    await _cerrar(tester, bd);
  });
}
