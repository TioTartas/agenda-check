import 'package:drift/drift.dart';

import 'base_de_datos.dart';

// Horarios de la jornada laboral (un registro por día; 1 = lunes ... 7 = domingo).
Stream<List<HorarioDia>> verHorarios(BaseDeDatos bd) {
  final consulta = bd.select(bd.horariosBase)
    ..orderBy([(t) => OrderingTerm(expression: t.diaSemana)]);
  return consulta.watch();
}

// Horario de un día (1 = lunes ... 7 = domingo); null si no hay registro.
Future<HorarioDia?> leerHorarioDia(BaseDeDatos bd, int diaSemana) {
  return (bd.select(
    bd.horariosBase,
  )..where((t) => t.diaSemana.equals(diaSemana))).getSingleOrNull();
}

Future<void> _guardarSinValidar(
  BaseDeDatos bd, {
  required int diaSemana,
  required bool abierto,
  required int inicioMinutos,
  required int finMinutos,
}) async {
  await bd
      .into(bd.horariosBase)
      .insert(
        HorariosBaseCompanion.insert(
          diaSemana: diaSemana,
          horaInicioMinutos: inicioMinutos,
          horaFinMinutos: finMinutos,
          abierto: Value(abierto),
        ),
        onConflict: DoUpdate(
          (_) => HorariosBaseCompanion(
            horaInicioMinutos: Value(inicioMinutos),
            horaFinMinutos: Value(finMinutos),
            abierto: Value(abierto),
          ),
          target: [bd.horariosBase.diaSemana],
        ),
      );
}

// Inserta o actualiza el horario de un día.
Future<void> guardarHorarioDia(
  BaseDeDatos bd, {
  required int diaSemana,
  required bool abierto,
  required int inicioMinutos,
  required int finMinutos,
}) async {
  if (abierto && finMinutos <= inicioMinutos) {
    throw ArgumentError('La hora de fin debe ser después de la de inicio');
  }
  await _guardarSinValidar(
    bd,
    diaSemana: diaSemana,
    abierto: abierto,
    inicioMinutos: inicioMinutos,
    finMinutos: finMinutos,
  );
}

// Deja los 7 días abiertos con el mismo horario.
Future<void> aplicarATodosLosDias(
  BaseDeDatos bd, {
  required int inicioMinutos,
  required int finMinutos,
}) async {
  if (finMinutos <= inicioMinutos) {
    throw ArgumentError('La hora de fin debe ser después de la de inicio');
  }
  await bd.transaction(() async {
    for (var dia = 1; dia <= 7; dia++) {
      await _guardarSinValidar(
        bd,
        diaSemana: dia,
        abierto: true,
        inicioMinutos: inicioMinutos,
        finMinutos: finMinutos,
      );
    }
  });
}
