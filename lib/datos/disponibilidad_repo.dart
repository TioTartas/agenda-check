import 'package:drift/drift.dart';

import '../logica/disponibilidad.dart';
import 'base_de_datos.dart';
import 'tablas.dart';

// Horas en que puede empezar un servicio de [duracionMinutos] en [fecha],
// según la jornada del día, los bloqueos y las citas (programadas o completadas).
Future<List<DateTime>> horasDisponibles(
  BaseDeDatos bd, {
  required DateTime fecha,
  required int duracionMinutos,
  DateTime? ahora,
  int? excluirCitaId,
}) async {
  final inicioDia = DateTime(fecha.year, fecha.month, fecha.day);
  final finDia = DateTime(fecha.year, fecha.month, fecha.day + 1);

  final horario = await (bd.select(
    bd.horariosBase,
  )..where((t) => t.diaSemana.equals(fecha.weekday))).getSingleOrNull();
  final jornada = horario == null
      ? null
      : JornadaDia(
          abierto: horario.abierto,
          inicioMinutos: horario.horaInicioMinutos,
          finMinutos: horario.horaFinMinutos,
        );

  final bloqueos =
      await (bd.select(bd.bloqueos)..where(
            (t) =>
                t.inicio.isSmallerThanValue(finDia) &
                t.fin.isBiggerThanValue(inicioDia),
          ))
          .get();
  final citas =
      await (bd.select(bd.citas)..where(
            (t) =>
                t.inicio.isSmallerThanValue(finDia) &
                t.fin.isBiggerThanValue(inicioDia) &
                t.estado.isIn([
                  EstadoCita.programada.name,
                  EstadoCita.completada.name,
                ]) &
                (excluirCitaId == null
                    ? const Constant(true)
                    : t.id.equals(excluirCitaId).not()),
          ))
          .get();

  final ocupados = [
    for (final b in bloqueos) Intervalo(inicio: b.inicio, fin: b.fin),
    for (final c in citas) Intervalo(inicio: c.inicio, fin: c.fin),
  ];

  return calcularHorasDisponibles(
    fecha: fecha,
    duracionMinutos: duracionMinutos,
    jornada: jornada,
    ocupados: ocupados,
    ahora: ahora ?? DateTime.now(),
  );
}
