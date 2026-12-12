import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/bloqueos_repo.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/disponibilidad_repo.dart';
import 'package:agenda_check/datos/horarios_repo.dart';
import 'package:agenda_check/datos/tablas.dart';

void main() {
  late BaseDeDatos bd;
  late int cliente;
  late int servicio; // 60 min
  // Lunes 7 de diciembre de 2026, jornada 9:00-12:00.
  final ahora = DateTime(2026, 12, 1);
  DateTime lun(int h, [int m = 0]) => DateTime(2026, 12, 7, h, m);

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    await guardarHorarioDia(
      bd,
      diaSemana: 1,
      abierto: true,
      inicioMinutos: 540,
      finMinutos: 720,
    );
    cliente = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
  });
  tearDown(() async => bd.close());

  Future<int> crear(DateTime inicio, {String? notas}) => crearCita(
    bd,
    clienteId: cliente,
    servicioIds: [servicio],
    inicio: inicio,
    notas: notas,
    ahora: ahora,
  );

  test('crea cita y calcula el fin', () async {
    final id = await crear(lun(9), notas: '  ');
    final d = (await leerCita(bd, id))!;
    expect(d.cita.fin, lun(10));
    expect(d.cita.notas, isNull);
    expect(d.cita.estado, EstadoCita.programada);
  });

  test('crea cita a las 9:00 con ahora = 9:05 (dentro de la gracia)', () async {
    final id = await crearCita(
      bd,
      clienteId: cliente,
      servicioIds: [servicio],
      inicio: lun(9),
      ahora: lun(9, 5),
    );
    expect((await leerCita(bd, id))!.cita.inicio, lun(9));
  });

  test('servicio inexistente falla', () async {
    expect(
      () => crearCita(
        bd,
        clienteId: cliente,
        servicioIds: [999],
        inicio: lun(9),
        ahora: ahora,
      ),
      throwsArgumentError,
    );
  });

  group('varios servicios', () {
    late int gel; // 30 min
    late int spa; // 45 min

    setUp(() async {
      gel = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(
              nombre: 'Gel',
              duracionMinutos: 30,
              precio: const Value(120),
            ),
          );
      spa = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Spa', duracionMinutos: 45),
          );
    });

    Future<int> crearVarios(List<int> ids, DateTime inicio) => crearCita(
      bd,
      clienteId: cliente,
      servicioIds: ids,
      inicio: inicio,
      ahora: ahora,
    );

    test('el fin es inicio más la suma y guarda las filas en orden', () async {
      final id = await crearVarios([spa, gel, servicio], lun(9));
      final d = (await leerCita(bd, id))!;
      expect(d.cita.fin, lun(9).add(const Duration(minutes: 135)));
      expect(d.nombresServicios, ['Spa', 'Gel', 'Manicure']);
      expect(d.servicios.map((s) => s.duracionMinutos), [45, 30, 60]);
      expect(d.servicios.map((s) => s.precio), [null, 120, null]);
      final filas =
          await (bd.select(bd.citaServicios)
                ..where((t) => t.citaId.equals(id))
                ..orderBy([(t) => OrderingTerm(expression: t.orden)]))
              .get();
      expect(filas.map((f) => f.orden), [0, 1, 2]);
      expect(filas.map((f) => f.servicioId), [spa, gel, servicio]);
    });

    test('rechaza lista vacía, repetidos e inexistentes', () async {
      await expectLater(crearVarios([], lun(9)), throwsArgumentError);
      await expectLater(crearVarios([gel, gel], lun(9)), throwsArgumentError);
      await expectLater(crearVarios([gel, 999], lun(9)), throwsArgumentError);
      expect(await bd.select(bd.citas).get(), isEmpty);
      expect(await bd.select(bd.citaServicios).get(), isEmpty);
    });

    test('el choque usa la suma de las duraciones', () async {
      await crear(lun(10, 15)); // ocupa 10:15 a 11:15
      // 9:00 + 30 + 45 = 10:15: cabe justo.
      await crearVarios([gel, spa], lun(9));
      // 9:30 + 75 min llega a 10:45 y choca.
      expect(() => crearVarios([gel, spa], lun(9, 30)), throwsArgumentError);
    });

    test('reprogramar conserva servicios y duración', () async {
      final id = await crearVarios([gel, spa], lun(9));
      await reprogramarCita(bd, id, lun(10), ahora: ahora);
      final d = (await leerCita(bd, id))!;
      expect(d.cita.fin, lun(10).add(const Duration(minutes: 75)));
      expect(d.nombresServicios, ['Gel', 'Spa']);
    });

    test('las listas traen los servicios de cada cita en orden', () async {
      await crearVarios([spa, gel], lun(9));
      await crear(lun(11));
      final r = await verCitasEntre(bd, lun(0), DateTime(2026, 12, 8)).first;
      expect(r.map((c) => c.nombresServicios), [
        ['Spa', 'Gel'],
        ['Manicure'],
      ]);
    });
  });

  test('rechaza cita encimada', () async {
    await crear(lun(9));
    expect(() => crear(lun(9, 30)), throwsArgumentError);
    await crear(lun(10));
  });

  test('rechaza fuera de jornada o sobre bloqueo', () async {
    expect(() => crear(lun(11, 30)), throwsArgumentError);
    expect(() => crear(lun(8)), throwsArgumentError);
    await crearBloqueo(bd, inicio: lun(10), fin: lun(11));
    expect(() => crear(lun(10)), throwsArgumentError);
  });

  test('una cita cancelada libera su hora', () async {
    final id = await crear(lun(9));
    await cancelarCita(bd, id);
    await crear(lun(9));
  });

  test('reprogramar a hora libre conserva el id', () async {
    final id = await crear(lun(9));
    await reprogramarCita(bd, id, lun(10), ahora: ahora);
    final d = (await leerCita(bd, id))!;
    expect(d.cita.inicio, lun(10));
    expect(d.cita.fin, lun(11));
    expect((await bd.select(bd.citas).get()).length, 1);
  });

  test('reprogramar solapando solo consigo misma funciona', () async {
    final id = await crear(lun(9));
    await reprogramarCita(bd, id, lun(9, 15), ahora: ahora);
    expect((await leerCita(bd, id))!.cita.fin, lun(10, 15));
  });

  test('reprogramar sobre otra cita falla', () async {
    final id = await crear(lun(9));
    await crear(lun(10));
    expect(
      () => reprogramarCita(bd, id, lun(9, 30), ahora: ahora),
      throwsArgumentError,
    );
  });

  test('no se puede reprogramar ni cancelar una cancelada', () async {
    final id = await crear(lun(9));
    await cancelarCita(bd, id);
    expect(
      () => reprogramarCita(bd, id, lun(10), ahora: ahora),
      throwsArgumentError,
    );
    expect(() => cancelarCita(bd, id), throwsArgumentError);
  });

  test(
    'marcarEstado rechaza si no ha empezado y funciona si ya empezó',
    () async {
      final id = await crear(lun(9));
      expect(
        () => marcarEstado(bd, id, EstadoCita.completada, ahora: lun(8)),
        throwsArgumentError,
      );
      await marcarEstado(bd, id, EstadoCita.completada, ahora: lun(9, 30));
      expect((await leerCita(bd, id))!.cita.estado, EstadoCita.completada);
      await marcarEstado(bd, id, EstadoCita.noAsistio, ahora: lun(9, 30));
      expect((await leerCita(bd, id))!.cita.estado, EstadoCita.noAsistio);
    },
  );

  test('marcarEstado rechaza estados no válidos y citas canceladas', () async {
    final id = await crear(lun(9));
    expect(
      () => marcarEstado(bd, id, EstadoCita.cancelada, ahora: lun(10)),
      throwsArgumentError,
    );
    await cancelarCita(bd, id);
    expect(
      () => marcarEstado(bd, id, EstadoCita.completada, ahora: lun(10)),
      throwsArgumentError,
    );
  });

  test('verCitasEntre devuelve cliente y servicio', () async {
    await crear(lun(10));
    await crear(lun(9));
    final r = await verCitasEntre(bd, lun(0), DateTime(2026, 12, 8)).first;
    expect(r.map((c) => c.cita.inicio.hour), [9, 10]);
    expect(r.first.cliente.nombre, 'Ana');
    expect(r.first.nombresServicios, ['Manicure']);
    expect(
      await verCitasEntre(
        bd,
        DateTime(2026, 12, 8),
        DateTime(2026, 12, 9),
      ).first,
      isEmpty,
    );
  });

  test('verCitasDeCliente ordena de más reciente a más antigua', () async {
    await crear(lun(9));
    await crear(lun(10));
    final r = await verCitasDeCliente(bd, cliente).first;
    expect(r.map((c) => c.cita.inicio.hour), [10, 9]);
  });

  test('horasDisponibles con excluirCitaId', () async {
    final id = await crear(lun(9));
    final sin = await horasDisponibles(
      bd,
      fecha: lun(9),
      duracionMinutos: 60,
      ahora: ahora,
    );
    final con = await horasDisponibles(
      bd,
      fecha: lun(9),
      duracionMinutos: 60,
      ahora: ahora,
      excluirCitaId: id,
    );
    expect(sin.contains(lun(9)), isFalse);
    expect(con.contains(lun(9)), isTrue);
  });
}
