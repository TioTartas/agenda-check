import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/tablas.dart';

void main() {
  // Miércoles 11 de marzo de 2026, 11:07.
  final ahora = DateTime(2026, 3, 11, 11, 7);
  late BaseDeDatos bd;

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    await cargarDatosDeEjemplo(bd, ahora: ahora);
  });
  tearDown(() => bd.close());

  test(
    'crea servicios, clientes, promociones y citas pasadas y futuras',
    () async {
      final servicios = await bd.select(bd.servicios).get();
      expect(servicios.length, 12);
      expect(servicios.every((s) => s.duracionMinutos % 15 == 0), isTrue);
      expect((await bd.select(bd.clientes).get()).length, 24);
      expect((await bd.select(bd.promociones).get()).length, 4);
      expect((await bd.select(bd.horariosBase).get()).length, 7);
      expect((await bd.select(bd.bloqueos).get()).length, 2);
      final citas = await bd.select(bd.citas).get();
      expect(
        citas.where((c) => c.inicio.isBefore(ahora)).length,
        greaterThan(150),
      );
      final futuras = citas.where((c) => c.inicio.isAfter(ahora)).toList();
      expect(futuras.length, greaterThan(60));
      expect(futuras.every((c) => c.estado == EstadoCita.programada), isTrue);
      expect(citas.where((c) => c.estado == EstadoCita.cancelada), isNotEmpty);
      expect(citas.where((c) => c.estado == EstadoCita.noAsistio), isNotEmpty);
    },
  );

  test(
    'las citas no se traslapan, caen en la jornada y no hay domingos',
    () async {
      final horarios = {
        for (final h in await bd.select(bd.horariosBase).get()) h.diaSemana: h,
      };
      final citas = await (bd.select(
        bd.citas,
      )..orderBy([(t) => OrderingTerm.asc(t.inicio)])).get();
      for (final c in citas) {
        expect(c.inicio.weekday, isNot(DateTime.sunday));
        expect(c.inicio.minute % 15, 0);
        final h = horarios[c.inicio.weekday]!;
        expect(h.abierto, isTrue);
        final ini = c.inicio.hour * 60 + c.inicio.minute;
        final fin = c.fin.hour * 60 + c.fin.minute;
        expect(c.fin.day, c.inicio.day);
        expect(ini, greaterThanOrEqualTo(h.horaInicioMinutos));
        expect(fin, lessThanOrEqualTo(h.horaFinMinutos));
      }
      for (var i = 1; i < citas.length; i++) {
        expect(
          citas[i].inicio.isBefore(citas[i - 1].fin),
          isFalse,
          reason: 'Cita ${citas[i].id} se traslapa con ${citas[i - 1].id}',
        );
      }
    },
  );

  test('el bloqueo no choca con citas programadas', () async {
    final bloqueos = await bd.select(bd.bloqueos).get();
    expect(bloqueos.length, 2);
    expect({for (final b in bloqueos) b.inicio.day}.length, 2);
    final citas = await bd.select(bd.citas).get();
    for (final b in bloqueos) {
      expect(b.fin.difference(b.inicio), const Duration(hours: 2));
      expect(b.inicio.isAfter(ahora), isTrue);
      for (final c in citas) {
        expect(c.inicio.isBefore(b.fin) && c.fin.isAfter(b.inicio), isFalse);
      }
    }
  });

  test('hay premios pendientes y reclamados coherentes', () async {
    final premios = await bd.select(bd.premios).get();
    expect(premios.where((p) => p.reclamadoEl == null).length, greaterThan(1));
    final reclamados = premios.where((p) => p.citaReclamoId != null).toList();
    expect(reclamados.length, greaterThan(1));
    for (final p in reclamados) {
      final cita = await (bd.select(
        bd.citas,
      )..where((t) => t.id.equals(p.citaReclamoId!))).getSingle();
      expect(cita.estado, EstadoCita.completada);
      expect(cita.clienteId, p.clienteId);
      expect(cita.inicio.isAfter(p.ganadoEl), isTrue);
    }
  });

  test('cargar dos veces deja el mismo número de filas', () async {
    Future<List<int>> conteos() async => [
      (await bd.select(bd.servicios).get()).length,
      (await bd.select(bd.clientes).get()).length,
      (await bd.select(bd.promociones).get()).length,
      (await bd.select(bd.citas).get()).length,
      (await bd.select(bd.premios).get()).length,
      (await bd.select(bd.bloqueos).get()).length,
      (await bd.select(bd.horariosBase).get()).length,
    ];
    final antes = await conteos();
    await cargarDatosDeEjemplo(bd, ahora: ahora);
    expect(await conteos(), antes);
  });

  test(
    'funciona a distintas horas, incluso con el día casi terminado',
    () async {
      for (final a in [
        DateTime(2026, 3, 14, 14, 50), // sábado tarde
        DateTime(2026, 3, 15, 9, 0), // domingo
        DateTime(2026, 3, 12, 18, 59),
      ]) {
        await cargarDatosDeEjemplo(bd, ahora: a);
        final citas = await bd.select(bd.citas).get();
        for (final c in citas.where((c) => c.estado == EstadoCita.programada)) {
          expect(c.inicio.isAfter(a), isTrue);
        }
      }
    },
  );

  test('algunas citas llevan dos servicios y su fin es la suma', () async {
    final citas = await bd.select(bd.citas).get();
    final filas = await bd.select(bd.citaServicios).get();
    final porCita = <int, List<CitaServicio>>{};
    for (final f in filas) {
      porCita.putIfAbsent(f.citaId, () => []).add(f);
    }
    expect(porCita.length, citas.length);
    final dobles = porCita.values.where((l) => l.length == 2).toList();
    expect(dobles.length, inInclusiveRange(3, 5));
    for (final c in citas) {
      final l = porCita[c.id]!..sort((a, b) => a.orden.compareTo(b.orden));
      expect(l.map((f) => f.orden), List.generate(l.length, (i) => i));
      final suma = l.fold<int>(0, (a, f) => a + f.duracionMinutos);
      expect(c.fin.difference(c.inicio).inMinutes, suma);
    }
  });
}
