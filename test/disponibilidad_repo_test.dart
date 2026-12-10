import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/bloqueos_repo.dart';
import 'package:agenda_check/datos/disponibilidad_repo.dart';
import 'package:agenda_check/datos/horarios_repo.dart';
import 'package:agenda_check/datos/tablas.dart';

void main() {
  late BaseDeDatos bd;
  // Lunes 7 de diciembre de 2026; "ahora" es un día anterior.
  final lunes = DateTime(2026, 12, 7);
  final ahora = DateTime(2026, 12, 1);

  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() async => bd.close());

  Future<List<DateTime>> consultar([DateTime? dia]) => horasDisponibles(
    bd,
    fecha: dia ?? lunes,
    duracionMinutos: 60,
    ahora: ahora,
  );

  Future<void> jornada() => guardarHorarioDia(
    bd,
    diaSemana: 1,
    abierto: true,
    inicioMinutos: 540,
    finMinutos: 720,
  );

  Future<void> crearCita(EstadoCita estado, int h1, int h2) async {
    final cliente = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    final servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
    await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: cliente,
            servicioId: servicio,
            inicio: DateTime(2026, 12, 7, h1),
            fin: DateTime(2026, 12, 7, h2),
            estado: Value(estado),
          ),
        );
  }

  String h(List<DateTime> l) => l.map((d) => '${d.hour}:${d.minute}').join(',');

  test('sin horario no hay horas', () async {
    expect(await consultar(), isEmpty);
  });

  test('jornada 9-12 con servicio de 60 min', () async {
    await jornada();
    expect(
      h(await consultar()),
      '9:0,9:15,9:30,9:45,10:0,10:15,10:30,10:45,11:0',
    );
  });

  test('un bloqueo de serie quita sus horas', () async {
    await jornada();
    await crearSerieBloqueos(
      bd,
      desde: lunes,
      hasta: lunes,
      diasSemana: {1},
      inicioMinutos: 600,
      finMinutos: 660,
    );
    expect(h(await consultar()), '9:0,11:0');
  });

  test('una cita programada quita sus horas', () async {
    await jornada();
    await crearCita(EstadoCita.programada, 9, 10);
    expect(h(await consultar()), '10:0,10:15,10:30,10:45,11:0');
  });

  test('una cita cancelada no quita nada', () async {
    await jornada();
    await crearCita(EstadoCita.cancelada, 9, 10);
    expect((await consultar()).length, 9);
  });

  test('vacaciones de varios días dejan vacío el día de en medio', () async {
    await guardarHorarioDia(
      bd,
      diaSemana: 2,
      abierto: true,
      inicioMinutos: 540,
      finMinutos: 720,
    );
    await crearBloqueo(
      bd,
      inicio: DateTime(2026, 12, 7),
      fin: DateTime(2026, 12, 9),
      todoElDia: true,
    );
    expect(await consultar(DateTime(2026, 12, 8)), isEmpty);
  });

  test('un bloqueo de otro día no afecta', () async {
    await jornada();
    await crearBloqueo(
      bd,
      inicio: DateTime(2026, 12, 8, 9),
      fin: DateTime(2026, 12, 8, 12),
    );
    expect((await consultar()).length, 9);
  });
}
