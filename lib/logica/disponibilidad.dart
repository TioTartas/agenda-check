/// Intervalo de tiempo [inicio, fin) (fin exclusivo).
class Intervalo {
  final DateTime inicio;
  final DateTime fin;

  const Intervalo({required this.inicio, required this.fin});
}

/// Jornada de un día: minutos desde medianoche (9:00 = 540, 21:00 = 1260).
class JornadaDia {
  final bool abierto;
  final int inicioMinutos;
  final int finMinutos;

  const JornadaDia({
    required this.abierto,
    required this.inicioMinutos,
    required this.finMinutos,
  });
}

/// Minutos de gracia: una hora que ya empezó hace menos (o igual) a esto
/// sigue disponible.
const minutosDeGracia = 15;

/// Calcula las horas en que puede EMPEZAR un servicio en [fecha].
/// Se descartan las horas cuyo inicio sea anterior a `ahora - graciaMinutos`.
List<DateTime> calcularHorasDisponibles({
  required DateTime fecha,
  required int duracionMinutos,
  required JornadaDia? jornada,
  required List<Intervalo> ocupados,
  required DateTime ahora,
  int pasoMinutos = 15,
  int graciaMinutos = minutosDeGracia,
}) {
  if (graciaMinutos < 0) {
    throw ArgumentError.value(graciaMinutos, 'graciaMinutos', 'debe ser >= 0');
  }
  if (duracionMinutos <= 0) {
    throw ArgumentError.value(
      duracionMinutos,
      'duracionMinutos',
      'debe ser > 0',
    );
  }
  if (pasoMinutos <= 0) {
    throw ArgumentError.value(pasoMinutos, 'pasoMinutos', 'debe ser > 0');
  }
  if (jornada == null || !jornada.abierto) return [];

  final limite = ahora.subtract(Duration(minutes: graciaMinutos));
  final resultado = <DateTime>[];
  for (
    var m = jornada.inicioMinutos;
    m + duracionMinutos <= jornada.finMinutos;
    m += pasoMinutos
  ) {
    final inicio = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      m ~/ 60,
      m % 60,
    );
    final fin = inicio.add(Duration(minutes: duracionMinutos));
    if (inicio.isBefore(limite)) continue;
    // Tocarse en el borde no cuenta como cruce.
    final cruza = ocupados.any(
      (o) => inicio.isBefore(o.fin) && o.inicio.isBefore(fin),
    );
    if (!cruza) resultado.add(inicio);
  }
  return resultado;
}
