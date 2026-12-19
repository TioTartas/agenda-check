import 'package:drift/drift.dart';

import 'base_de_datos.dart';

// Genera un intervalo con fecha completa por cada día entre [desde] y [hasta]
// (ambos incluidos, solo cuenta la fecha) cuyo día de la semana esté en
// [diasSemana] (1 = lunes ... 7 = domingo, como DateTime.weekday).
// Las horas son minutos desde medianoche.
List<({DateTime inicio, DateTime fin})> generarFechasSerie({
  required DateTime desde,
  required DateTime hasta,
  required Set<int> diasSemana,
  required int inicioMinutos,
  required int finMinutos,
}) {
  if (diasSemana.isEmpty) {
    throw ArgumentError('Elige al menos un día de la semana.');
  }
  if (finMinutos <= inicioMinutos) {
    throw ArgumentError('La hora de fin debe ser después de la de inicio.');
  }
  final primero = DateTime(desde.year, desde.month, desde.day);
  final ultimo = DateTime(hasta.year, hasta.month, hasta.day);
  if (ultimo.isBefore(primero)) {
    throw ArgumentError('La fecha "hasta" no puede ser antes de la inicial.');
  }
  final limite = DateTime(primero.year + 1, primero.month, primero.day);
  if (ultimo.isAfter(limite)) {
    throw ArgumentError('La repetición no puede pasar de 1 año.');
  }

  final resultado = <({DateTime inicio, DateTime fin})>[];
  // Se avanza con DateTime(y, m, d + i) para evitar problemas de horario de verano.
  for (var i = 0; ; i++) {
    final dia = DateTime(primero.year, primero.month, primero.day + i);
    if (dia.isAfter(ultimo)) break;
    if (!diasSemana.contains(dia.weekday)) continue;
    resultado.add((
      inicio: DateTime(dia.year, dia.month, dia.day, 0, inicioMinutos),
      fin: DateTime(dia.year, dia.month, dia.day, 0, finMinutos),
    ));
  }
  return resultado;
}

// Crea un bloqueo suelto (puede abarcar varios días). Si [todoElDia], va desde
// las 00:00 del día de [inicio] hasta las 00:00 del día siguiente al de [fin].
Future<int> crearBloqueo(
  BaseDeDatos bd, {
  required DateTime inicio,
  required DateTime fin,
  String? motivo,
  bool todoElDia = false,
}) {
  var i = inicio;
  var f = fin;
  if (todoElDia) {
    i = DateTime(inicio.year, inicio.month, inicio.day);
    f = DateTime(fin.year, fin.month, fin.day + 1);
  }
  if (!f.isAfter(i)) {
    throw ArgumentError('El fin debe ser después del inicio.');
  }
  return bd
      .into(bd.bloqueos)
      .insert(
        BloqueosCompanion.insert(
          inicio: i,
          fin: f,
          motivo: Value(_limpiar(motivo)),
          todoElDia: Value(todoElDia),
        ),
      );
}

// Crea un bloqueo por cada día de la serie, todos con el mismo serieId.
// Devuelve cuántos creó.
Future<int> crearSerieBloqueos(
  BaseDeDatos bd, {
  required DateTime desde,
  required DateTime hasta,
  required Set<int> diasSemana,
  required int inicioMinutos,
  required int finMinutos,
  String? motivo,
}) async {
  final fechas = generarFechasSerie(
    desde: desde,
    hasta: hasta,
    diasSemana: diasSemana,
    inicioMinutos: inicioMinutos,
    finMinutos: finMinutos,
  );
  if (fechas.isEmpty) return 0;
  final serieId = DateTime.now().microsecondsSinceEpoch.toString();
  await bd.transaction(() async {
    for (final f in fechas) {
      await bd
          .into(bd.bloqueos)
          .insert(
            BloqueosCompanion.insert(
              inicio: f.inicio,
              fin: f.fin,
              motivo: Value(_limpiar(motivo)),
              serieId: Value(serieId),
            ),
          );
    }
  });
  return fechas.length;
}

Future<void> borrarBloqueo(BaseDeDatos bd, int id) =>
    (bd.delete(bd.bloqueos)..where((t) => t.id.equals(id))).go();

// Borra los bloqueos de la serie cuyo inicio sea [desde] o posterior.
Future<int> borrarSerieDesde(BaseDeDatos bd, String serieId, DateTime desde) =>
    (bd.delete(bd.bloqueos)..where(
          (t) =>
              t.serieId.equals(serieId) & t.inicio.isBiggerOrEqualValue(desde),
        ))
        .go();

// Bloqueos que terminan después de [desde], ordenados por inicio.
Stream<List<Bloqueo>> verBloqueosDesde(BaseDeDatos bd, DateTime desde) {
  final consulta = bd.select(bd.bloqueos)
    ..where((t) => t.fin.isBiggerThanValue(desde))
    ..orderBy([(t) => OrderingTerm(expression: t.inicio)]);
  return consulta.watch();
}

// Bloqueos que se cruzan con el rango [desde, hasta) (si solo tocan el borde
// no cuentan), ordenados por inicio.
Stream<List<Bloqueo>> verBloqueosEntre(
  BaseDeDatos bd,
  DateTime desde,
  DateTime hasta,
) {
  final consulta = bd.select(bd.bloqueos)
    ..where(
      (t) =>
          t.inicio.isSmallerThanValue(hasta) & t.fin.isBiggerThanValue(desde),
    )
    ..orderBy([(t) => OrderingTerm(expression: t.inicio)]);
  return consulta.watch();
}

String? _limpiar(String? motivo) {
  final m = motivo?.trim();
  return (m == null || m.isEmpty) ? null : m;
}
