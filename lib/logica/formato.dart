// Helpers de formato de fechas y horas en español, sin dependencias de Flutter.

const _diasCortos = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _diasNombres = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _dos(int n) => n.toString().padLeft(2, '0');

/// "07/12/2026"
String fechaCorta(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}/${d.year}';

/// "07/12"
String diaMes(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}';

/// "09:05"
String hora(DateTime d) => '${_dos(d.hour)}:${_dos(d.minute)}';

/// Minutos desde medianoche a "09:05".
String horaMinutos(int minutos) =>
    '${_dos(minutos ~/ 60)}:${_dos(minutos % 60)}';

/// weekday (1 = lunes ... 7 = domingo) a "lun", "mar", "mié"...
String diaSemanaCorto(int weekday) => _diasCortos[weekday - 1];

/// weekday (1 = lunes ... 7 = domingo) a "lunes", "martes"...
String diaSemanaNombre(int weekday) => _diasNombres[weekday - 1];

/// "lun 07/12/2026"
String fechaConDia(DateTime d) =>
    '${diaSemanaCorto(d.weekday)} ${fechaCorta(d)}';

/// "lunes 7 de diciembre de 2026"
String fechaLarga(DateTime d) =>
    '${diaSemanaNombre(d.weekday)} ${d.day} de ${_meses[d.month - 1]} de ${d.year}';

/// "lunes 7 de diciembre", con el año solo si no es el de [ahora].
String fechaSinAnio(DateTime d, DateTime ahora) => d.year == ahora.year
    ? '${diaSemanaNombre(d.weekday)} ${d.day} de ${_meses[d.month - 1]}'
    : fechaLarga(d);

/// Medianoche del día de [d].
DateTime soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

/// Lunes de la semana de [d] (a medianoche).
DateTime lunesDe(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Semana que empieza en [lunes]: "14 – 20 dic" o "28 dic – 3 ene 2027" (con el
/// año solo si termina en otro que el de [ahora]).
String rangoSemana(DateTime lunes, DateTime ahora) {
  final dom = DateTime(lunes.year, lunes.month, lunes.day + 6);
  String mes(DateTime d) => _meses[d.month - 1].substring(0, 3);
  final izq = lunes.month == dom.month
      ? '${lunes.day}'
      : '${lunes.day} ${mes(lunes)}';
  final anio = dom.year == ahora.year ? '' : ' ${dom.year}';
  return '$izq – ${dom.day} ${mes(dom)}$anio';
}

// Días de calendario de [a] a [b] (b posterior = positivo).
int _diasEntre(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// "Hoy", "Ayer", "Hace N días" o "Nunca" si [fecha] es null.
String haceDias(DateTime? fecha, DateTime ahora) {
  if (fecha == null) return 'Nunca';
  final n = _diasEntre(fecha, ahora);
  if (n <= 0) return 'Hoy';
  if (n == 1) return 'Ayer';
  return 'Hace $n días';
}

/// "hoy", "mañana", el día de la semana (próximos 6 días) o "dd/mm".
String diaRelativo(DateTime fecha, DateTime ahora) {
  final n = _diasEntre(ahora, fecha);
  if (n == 0) return 'hoy';
  if (n == 1) return 'mañana';
  if (n >= 2 && n <= 6) return diaSemanaNombre(fecha.weekday);
  return diaMes(fecha);
}

/// Saludo según la hora: 5-11 días, 12-18 tardes, el resto noches.
String saludo(DateTime ahora) {
  final h = ahora.hour;
  if (h >= 5 && h < 12) return 'Buenos días';
  if (h >= 12 && h < 19) return 'Buenas tardes';
  return 'Buenas noches';
}
