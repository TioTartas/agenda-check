import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/fidelidad_repo.dart';
import 'package:agenda_check/datos/tablas.dart';

import 'ayuda_citas.dart';

void main() {
  late BaseDeDatos bd;
  late int ana;
  late int bea;
  late int mani;
  late int gel;
  late int pedi;
  late int spa;

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    ana = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    bea = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Bea'));
    Future<int> serv(String n) => bd
        .into(bd.servicios)
        .insert(ServiciosCompanion.insert(nombre: n, duracionMinutos: 60));
    mani = await serv('Manicure');
    gel = await serv('Gel');
    pedi = await serv('Pedicure');
    spa = await serv('Spa');
  });
  tearDown(() async => bd.close());

  Future<int> cita(
    int cliente,
    int servicio,
    DateTime inicio, [
    EstadoCita estado = EstadoCita.completada,
  ]) {
    return insertarCitaDirecta(
      bd,
      clienteId: cliente,
      servicioId: servicio,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
      estado: Value(estado),
    );
  }

  DateTime dia(int d) => DateTime(2026, 11, d, 10);

  test('solo cuentan las completadas', () async {
    await cita(ana, mani, dia(1));
    await cita(ana, mani, dia(2), EstadoCita.programada);
    await cita(ana, mani, dia(3), EstadoCita.cancelada);
    await cita(ana, mani, dia(4), EstadoCita.noAsistio);
    final r = await verFidelidad(bd, ana).first;
    expect(r.visitas, 1);
    expect(r.ultimaVisita, dia(1));
    expect(r.contandoDesde, null);
  });

  test('completada -> noAsistio -> completada da 1 visita', () async {
    final id = await cita(ana, mani, dia(1), EstadoCita.programada);
    final ahora = DateTime(2026, 12, 1);
    await marcarEstado(bd, id, EstadoCita.completada, ahora: ahora);
    await marcarEstado(bd, id, EstadoCita.noAsistio, ahora: ahora);
    expect((await verFidelidad(bd, ana).first).visitas, 0);
    await marcarEstado(bd, id, EstadoCita.completada, ahora: ahora);
    expect((await verFidelidad(bd, ana).first).visitas, 1);
  });

  test(
    'reiniciar deja 0 visitas pero conserva ultimaVisita y favoritos',
    () async {
      await cita(ana, mani, dia(1));
      await cita(ana, gel, dia(2));
      await reiniciarContador(bd, ana, ahora: dia(10));
      var r = await verFidelidad(bd, ana).first;
      expect(r.visitas, 0);
      expect(r.ultimaVisita, dia(2));
      expect(r.contandoDesde, dia(10));
      expect(r.favoritos.length, 2);

      await cita(ana, mani, dia(12));
      r = await verFidelidad(bd, ana).first;
      expect(r.visitas, 1);
      expect(r.ultimaVisita, dia(12));
    },
  );

  test('reiniciar un cliente que no existe falla', () async {
    expect(() => reiniciarContador(bd, 999), throwsArgumentError);
  });

  test('favoritos ordenados por veces y nombre, máximo 3', () async {
    await cita(ana, mani, dia(1));
    await cita(ana, mani, dia(2));
    await cita(ana, mani, dia(3));
    await cita(ana, spa, dia(4));
    await cita(ana, gel, dia(5));
    await cita(ana, gel, dia(6));
    await cita(ana, pedi, dia(7));
    final r = await verFidelidad(bd, ana).first;
    expect(r.favoritos.map((f) => f.servicio.nombre), [
      'Manicure',
      'Gel',
      'Pedicure',
    ]);
    expect(r.favoritos.map((f) => f.veces), [3, 2, 1]);
  });

  test('favoritos cuentan cada servicio de una cita por separado', () async {
    final inicio = dia(1);
    final id = await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: Value(ana),
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 2)),
            estado: const Value(EstadoCita.completada),
          ),
        );
    final servicios = await (bd.select(
      bd.servicios,
    )..where((t) => t.id.isIn([gel, mani]))).get();
    servicios.sort((x, y) => x.id == gel ? -1 : 1);
    await agregarServiciosACita(bd, id, servicios);
    await cita(ana, gel, dia(5));
    final r = await verFidelidad(bd, ana).first;
    // Dos visitas, pero Gel se tomó 2 veces y Manicure 1.
    expect(r.visitas, 2);
    expect(r.favoritos.map((f) => '${f.servicio.nombre}:${f.veces}'), [
      'Gel:2',
      'Manicure:1',
    ]);
  });

  test('verVisitasPorCliente da el mapa correcto', () async {
    await cita(ana, mani, dia(1));
    await cita(ana, mani, dia(5));
    await cita(bea, gel, dia(2));
    await cita(bea, gel, dia(8));
    await cita(bea, gel, dia(9), EstadoCita.cancelada);
    await reiniciarContador(bd, bea, ahora: dia(5));
    expect(await verVisitasPorCliente(bd).first, {
      ana: (visitas: 2, meta: null),
      bea: (visitas: 1, meta: null),
    });
  });

  test('verFidelidad emite de nuevo al marcar una cita', () async {
    final id = await cita(ana, mani, dia(1), EstadoCita.programada);
    final futuro = expectLater(
      verFidelidad(bd, ana).map((r) => r.visitas),
      emitsThrough(1),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await marcarEstado(
      bd,
      id,
      EstadoCita.completada,
      ahora: DateTime(2026, 12, 1),
    );
    await futuro;
  });
}
