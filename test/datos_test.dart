import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/datos/tablas.dart';

void main() {
  late BaseDeDatos bd;

  setUp(() {
    // Base de datos en memoria: se borra al terminar cada prueba.
    bd = BaseDeDatos(NativeDatabase.memory());
  });

  tearDown(() async {
    await bd.close();
  });

  test('guarda y lee una clienta y un servicio', () async {
    await bd
        .into(bd.clientas)
        .insert(
          ClientasCompanion.insert(
            nombre: 'Ana Prueba',
            telefono: const Value('5551234'),
          ),
        );
    await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 45),
        );

    final clientas = await bd.select(bd.clientas).get();
    final servicios = await bd.select(bd.servicios).get();

    expect(clientas.length, 1);
    expect(clientas.first.nombre, 'Ana Prueba');
    expect(clientas.first.fidelidadDesde, null);
    expect(servicios.first.duracionMinutos, 45);
    expect(servicios.first.activo, true);
  });

  test('no permite una cita con una clienta que no existe', () async {
    await bd
        .into(bd.servicios)
        .insert(ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 60));

    final inicio = DateTime(2026, 12, 10, 10, 0);
    expect(
      () => bd
          .into(bd.citas)
          .insert(
            CitasCompanion.insert(
              clientaId: 999,
              servicioId: 1,
              inicio: inicio,
              fin: inicio.add(const Duration(minutes: 60)),
            ),
          ),
      throwsA(anything),
    );
  });

  test('una cita nueva queda como programada', () async {
    final clientaId = await bd
        .into(bd.clientas)
        .insert(ClientasCompanion.insert(nombre: 'Luisa'));
    final servicioId = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Pedicure', duracionMinutos: 60),
        );
    final inicio = DateTime(2026, 12, 10, 11, 0);

    await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clientaId: clientaId,
            servicioId: servicioId,
            inicio: inicio,
            fin: inicio.add(const Duration(minutes: 60)),
          ),
        );

    final citas = await bd.select(bd.citas).get();
    expect(citas.length, 1);
    expect(citas.first.estado, EstadoCita.programada);
  });

  test('no permite dos horarios con el mismo día de la semana', () async {
    await bd
        .into(bd.horariosBase)
        .insert(
          HorariosBaseCompanion.insert(
            diaSemana: 1,
            horaInicioMinutos: 540,
            horaFinMinutos: 1080,
          ),
        );
    await expectLater(
      bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: 1,
              horaInicioMinutos: 600,
              horaFinMinutos: 900,
            ),
          ),
      throwsA(anything),
    );
  });

  test('no permite un horario con día de la semana 8', () async {
    await expectLater(
      bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: 8,
              horaInicioMinutos: 540,
              horaFinMinutos: 1080,
            ),
          ),
      throwsA(anything),
    );
  });

  test('la base rechaza un estado de cita con texto inválido', () async {
    final clientaId = await bd
        .into(bd.clientas)
        .insert(ClientasCompanion.insert(nombre: 'Marta'));
    final servicioId = await bd
        .into(bd.servicios)
        .insert(ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 60));
    await expectLater(
      bd.customStatement(
        'INSERT INTO citas (clienta_id, servicio_id, inicio, fin, estado) '
        "VALUES ($clientaId, $servicioId, 1800000000, 1800003600, 'completado')",
      ),
      throwsA(anything),
    );
  });
}
