import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/bloqueos_repo.dart';

void main() {
  late BaseDeDatos bd;

  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() => bd.close());

  group('generarFechasSerie', () {
    test('L/M/X durante 2 semanas da 6 fechas correctas', () {
      // 7 dic 2026 es lunes.
      final f = generarFechasSerie(
        desde: DateTime(2026, 12, 7),
        hasta: DateTime(2026, 12, 20),
        diasSemana: {1, 2, 3},
        inicioMinutos: 10 * 60,
        finMinutos: 11 * 60 + 30,
      );
      expect(f.length, 6);
      expect(f.map((e) => e.inicio.day), [7, 8, 9, 14, 15, 16]);
      for (final e in f) {
        expect(e.inicio.month, 12);
        expect(e.inicio.year, 2026);
        expect(e.inicio.hour, 10);
        expect(e.inicio.minute, 0);
        expect(e.fin.day, e.inicio.day);
        expect(e.fin.hour, 11);
        expect(e.fin.minute, 30);
      }
    });

    test('cruza de mes y de año', () {
      final f = generarFechasSerie(
        desde: DateTime(2026, 12, 28),
        hasta: DateTime(2027, 1, 8),
        diasSemana: {1, 2, 3, 4, 5, 6, 7},
        inicioMinutos: 540,
        finMinutos: 600,
      );
      expect(f.length, 12);
      expect(f.first.inicio, DateTime(2026, 12, 28, 9));
      expect(f[3].inicio, DateTime(2026, 12, 31, 9));
      expect(f[4].inicio, DateTime(2027, 1, 1, 9));
      expect(f.last.inicio, DateTime(2027, 1, 8, 9));
    });

    test('validaciones', () {
      final d = DateTime(2026, 12, 7);
      expect(
        () => generarFechasSerie(
          desde: d,
          hasta: d,
          diasSemana: {},
          inicioMinutos: 60,
          finMinutos: 120,
        ),
        throwsArgumentError,
      );
      expect(
        () => generarFechasSerie(
          desde: d,
          hasta: d,
          diasSemana: {1},
          inicioMinutos: 120,
          finMinutos: 120,
        ),
        throwsArgumentError,
      );
      expect(
        () => generarFechasSerie(
          desde: d,
          hasta: DateTime(2026, 12, 6),
          diasSemana: {1},
          inicioMinutos: 60,
          finMinutos: 120,
        ),
        throwsArgumentError,
      );
      expect(
        () => generarFechasSerie(
          desde: d,
          hasta: DateTime(2027, 12, 8),
          diasSemana: {1},
          inicioMinutos: 60,
          finMinutos: 120,
        ),
        throwsArgumentError,
      );
    });
  });

  Future<int> serie() => crearSerieBloqueos(
    bd,
    desde: DateTime(2026, 12, 7),
    hasta: DateTime(2026, 12, 20),
    diasSemana: {1, 2, 3},
    inicioMinutos: 600,
    finMinutos: 660,
    motivo: 'Comida',
  );

  test('crearSerieBloqueos inserta todas con el mismo serieId', () async {
    expect(await serie(), 6);
    final todos = await bd.select(bd.bloqueos).get();
    expect(todos.length, 6);
    expect(todos.first.serieId, isNotNull);
    expect(todos.map((b) => b.serieId).toSet().length, 1);
    expect(todos.every((b) => b.motivo == 'Comida' && !b.todoElDia), isTrue);
  });

  test('borrarSerieDesde borra solo desde la fecha', () async {
    await serie();
    final todos = await bd.select(bd.bloqueos).get();
    await borrarSerieDesde(bd, todos.first.serieId!, DateTime(2026, 12, 14));
    final quedan = await bd.select(bd.bloqueos).get();
    expect(quedan.map((b) => b.inicio.day).toList()..sort(), [7, 8, 9]);
  });

  test('borrarBloqueo borra solo uno', () async {
    await serie();
    final todos = await bd.select(bd.bloqueos).get();
    await borrarBloqueo(bd, todos.first.id);
    expect((await bd.select(bd.bloqueos).get()).length, 5);
  });

  test(
    'bloqueo de todo el día va de 00:00 a 00:00 del día siguiente',
    () async {
      await crearBloqueo(
        bd,
        inicio: DateTime(2026, 12, 30, 15),
        fin: DateTime(2026, 12, 31, 8),
        todoElDia: true,
        motivo: 'Vacaciones',
      );
      final b = (await bd.select(bd.bloqueos).get()).single;
      expect(b.inicio, DateTime(2026, 12, 30));
      expect(b.fin, DateTime(2027, 1, 1));
      expect(b.todoElDia, isTrue);
      expect(b.serieId, isNull);
    },
  );

  test('verBloqueosDesde filtra y ordena', () async {
    await crearBloqueo(
      bd,
      inicio: DateTime(2026, 12, 10, 9),
      fin: DateTime(2026, 12, 10, 10),
    );
    await crearBloqueo(
      bd,
      inicio: DateTime(2026, 12, 1, 9),
      fin: DateTime(2026, 12, 1, 10),
    );
    await crearBloqueo(
      bd,
      inicio: DateTime(2026, 12, 5, 9),
      fin: DateTime(2026, 12, 5, 10),
    );
    final l = await verBloqueosDesde(bd, DateTime(2026, 12, 4)).first;
    expect(l.map((b) => b.inicio.day), [5, 10]);
  });
}
