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
