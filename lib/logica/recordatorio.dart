// Cálculo del recordatorio semanal de respaldo (lógica pura, sin Flutter).
//
// El momento de recordatorio R ocurre cada semana en el día [dia]
// (1 = lunes ... 7 = domingo) a la hora [minutos] (desde medianoche).
// El ciclo de R es (R - 7 días, R]. Si hubo un respaldo en ese ciclo, no se
// avisa en R.

DateTime _momento(DateTime base, int diasDesplazados, int minutos) =>
    // Se construye con DateTime(y, m, d, h, min) para respetar el horario de verano.
    DateTime(
      base.year,
      base.month,
      base.day + diasDesplazados,
      minutos ~/ 60,
      minutos % 60,
    );

bool _hayRespaldoEnCiclo(DateTime r, DateTime? ultimoRespaldo) {
  if (ultimoRespaldo == null) return false;
  final inicio = DateTime(r.year, r.month, r.day - 7, r.hour, r.minute);
  return ultimoRespaldo.isAfter(inicio);
}

/// Último R que es <= [ahora].
DateTime momentoPrevio({
  required int dia,
  required int minutos,
  required DateTime ahora,
}) {
  final atras = (ahora.weekday - dia) % 7;
  final r = _momento(ahora, -atras, minutos);
  return r.isAfter(ahora) ? _momento(ahora, -atras - 7, minutos) : r;
}

/// Primer R que es > [ahora].
DateTime momentoSiguiente({
  required int dia,
  required int minutos,
  required DateTime ahora,
}) {
  final previo = momentoPrevio(dia: dia, minutos: minutos, ahora: ahora);
  return _momento(previo, 7, minutos);
}

/// Si debe mostrarse el aviso dentro de la app: ya pasó el último R y no hay
/// respaldo en su ciclo (el último respaldo es null o <= R previo - 7 días).
bool debeAvisar({
  required int dia,
  required int minutos,
  required DateTime ahora,
  DateTime? ultimoRespaldo,
}) {
  final previo = momentoPrevio(dia: dia, minutos: minutos, ahora: ahora);
  if (ahora.isBefore(previo)) return false;
  return !_hayRespaldoEnCiclo(previo, ultimoRespaldo);
}

/// Próximos R > [ahora] en los que se debe notificar (omite los que ya
/// tienen un respaldo dentro de su ciclo).
List<DateTime> proximosRecordatorios({
  required int dia,
  required int minutos,
  required DateTime ahora,
  DateTime? ultimoRespaldo,
  int cuantos = 8,
}) {
  final resultado = <DateTime>[];
  var r = momentoSiguiente(dia: dia, minutos: minutos, ahora: ahora);
  while (resultado.length < cuantos) {
    if (!_hayRespaldoEnCiclo(r, ultimoRespaldo)) resultado.add(r);
    r = _momento(r, 7, minutos);
  }
  return resultado;
}
