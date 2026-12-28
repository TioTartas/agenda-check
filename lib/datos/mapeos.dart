import 'ajustes_repo.dart';
import 'base_de_datos.dart';
import 'citas_repo.dart' show CitaDetalle, ServicioDeCita;
import 'fidelidad_repo.dart' show ResumenFidelidad, ServicioFrecuente;
import 'tablas.dart';

// Funciones puras entre el JSON de Supabase (snake_case) y los datos de la
// app. Fechas con hora (timestamptz): se leen a hora local y se escriben en
// UTC. Fechas sin hora (date): `yyyy-MM-dd` <-> día local a medianoche, sin
// pasar por UTC para no correr el día.

int _entero(Object? v) => (v as num).toInt();

int? _enteroONulo(Object? v) => v == null ? null : (v as num).toInt();

double? _decimalONulo(Object? v) => v == null ? null : (v as num).toDouble();

// timestamptz -> hora local.
DateTime instanteDeJson(Object? v) => DateTime.parse('$v').toLocal();

DateTime? instanteONuloDeJson(Object? v) =>
    v == null ? null : instanteDeJson(v);

// Hora local -> texto ISO en UTC.
String instanteAJson(DateTime fecha) => fecha.toUtc().toIso8601String();

// date ('yyyy-MM-dd', se ignora cualquier hora) -> día local a medianoche.
DateTime fechaDeJson(Object? v) {
  final texto = '$v';
  final partes = texto.substring(0, 10).split('-');
  return DateTime(
    int.parse(partes[0]),
    int.parse(partes[1]),
    int.parse(partes[2]),
  );
}

DateTime? fechaONulaDeJson(Object? v) => v == null ? null : fechaDeJson(v);

// Fila de cita_adjuntos.
CitaAdjunto adjuntoDeJson(Map<String, dynamic> j) => CitaAdjunto(
  id: _entero(j['id']),
  citaId: _entero(j['cita_id']),
  archivo: j['archivo'] as String,
  creadoEl: instanteDeJson(j['creado_el']),
);

// Día local -> 'yyyy-MM-dd' (solo año, mes y día).
String fechaAJson(DateTime fecha) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${fecha.year.toString().padLeft(4, '0')}-${dos(fecha.month)}-${dos(fecha.day)}';
}

Cliente clienteDeJson(Map<String, dynamic> j) => Cliente(
  id: _entero(j['id']),
  nombre: j['nombre'] as String,
  telefono: j['telefono'] as String?,
  cumpleanos: fechaONulaDeJson(j['cumpleanos']),
  notas: j['notas'] as String?,
  fidelidadDesde: instanteONuloDeJson(j['fidelidad_desde']),
  promocionId: _enteroONulo(j['promocion_id']),
  creadaEn: instanteDeJson(j['creada_en']),
);

Servicio servicioDeJson(Map<String, dynamic> j) => Servicio(
  id: _entero(j['id']),
  nombre: j['nombre'] as String,
  duracionMinutos: _entero(j['duracion_minutos']),
  precio: _decimalONulo(j['precio']),
  activo: j['activo'] as bool,
);

HorarioDia horarioDiaDeJson(Map<String, dynamic> j) => HorarioDia(
  id: _entero(j['id']),
  diaSemana: _entero(j['dia_semana']),
  horaInicioMinutos: _entero(j['hora_inicio_minutos']),
  horaFinMinutos: _entero(j['hora_fin_minutos']),
  abierto: j['abierto'] as bool,
);

Bloqueo bloqueoDeJson(Map<String, dynamic> j) => Bloqueo(
  id: _entero(j['id']),
  inicio: instanteDeJson(j['inicio']),
  fin: instanteDeJson(j['fin']),
  motivo: j['motivo'] as String?,
  serieId: j['serie_id'] as String?,
  todoElDia: j['todo_el_dia'] as bool,
);

Promocion promocionDeJson(Map<String, dynamic> j) => Promocion(
  id: _entero(j['id']),
  nombre: j['nombre'] as String,
  visitasNecesarias: _entero(j['visitas_necesarias']),
  tipoPremio: TipoPremio.values.byName(j['tipo_premio'] as String),
  descuentoPorcentaje: _enteroONulo(j['descuento_porcentaje']),
  activa: j['activa'] as bool,
  creadaEn: instanteDeJson(j['creada_en']),
);

Cita citaDeJson(Map<String, dynamic> j) => Cita(
  id: _entero(j['id']),
  clienteId: _enteroONulo(j['cliente_id']),
  invitadoNombre: j['invitado_nombre'] as String?,
  inicio: instanteDeJson(j['inicio']),
  fin: instanteDeJson(j['fin']),
  estado: EstadoCita.values.byName(j['estado'] as String),
  notas: j['notas'] as String?,
);

// Cita con su cliente (embed 'clientes') y sus servicios (embed
// 'cita_servicios' con 'servicios(nombre)'). Los servicios van por 'orden'; la
// duración y el precio son los de la cita, el nombre el del catálogo.
CitaDetalle citaDetalleDeJson(Map<String, dynamic> j) {
  final filas = [
    for (final s in (j['cita_servicios'] as List? ?? const []))
      s as Map<String, dynamic>,
  ]..sort((a, b) => _entero(a['orden']).compareTo(_entero(b['orden'])));
  return CitaDetalle(
    cita: citaDeJson(j),
    cliente: j['clientes'] == null
        ? null
        : clienteDeJson(j['clientes'] as Map<String, dynamic>),
    servicios: [
      for (final s in filas)
        ServicioDeCita(
          servicioId: _entero(s['servicio_id']),
          nombre: (s['servicios'] as Map<String, dynamic>)['nombre'] as String,
          duracionMinutos: _entero(s['duracion_minutos']),
          precio: _decimalONulo(s['precio']),
        ),
    ],
  );
}

Premio premioDeJson(Map<String, dynamic> j) => Premio(
  id: _entero(j['id']),
  clienteId: _entero(j['cliente_id']),
  promocionId: _entero(j['promocion_id']),
  ganadoEl: instanteDeJson(j['ganado_el']),
  citaGanadaId: _enteroONulo(j['cita_ganada_id']),
  cicloDesdeAnterior: instanteONuloDeJson(j['ciclo_desde_anterior']),
  reclamadoEl: instanteONuloDeJson(j['reclamado_el']),
  citaReclamoId: _enteroONulo(j['cita_reclamo_id']),
);

// Nombre (negocios.nombre) y filas clave/valor de la tabla ajustes.
AjustesNegocio ajustesDeJson({
  String? nombreNegocio,
  required List<Map<String, dynamic>> filas,
}) {
  final mapa = <String, String>{
    for (final f in filas) '${f['clave']}': '${f['valor']}',
  };
  if (nombreNegocio != null) mapa[claveAjusteNombre] = nombreNegocio;
  return ajustesDesdeMapa(mapa);
}

// Filas de la tabla ajustes (sin negocio_id) para modo y colores.
Map<String, String> ajustesAFilas({
  bool? oscuro,
  int? principal,
  int? textoClaro,
  int? textoOscuro,
}) => {
  if (oscuro != null) claveAjusteModo: oscuro ? 'oscuro' : 'claro',
  if (principal != null) claveAjustePrincipal: colorAHex(principal),
  if (textoClaro != null) claveAjusteTextoClaro: colorAHex(textoClaro),
  if (textoOscuro != null) claveAjusteTextoOscuro: colorAHex(textoOscuro),
};

// Resultado de resumen_fidelidad: visitas, última visita, favoritos (hasta 3,
// cada uno con la fila del servicio), promoción (o null) y premios pendientes.
ResumenFidelidad resumenFidelidadDeJson(Map<String, dynamic> j) {
  final promocion = j['promocion'];
  return ResumenFidelidad(
    visitas: _entero(j['visitas']),
    ultimaVisita: instanteONuloDeJson(j['ultima_visita']),
    contandoDesde: instanteONuloDeJson(j['contando_desde']),
    favoritos: [
      for (final f in (j['favoritos'] as List? ?? const []))
        ServicioFrecuente(
          servicio: servicioDeJson(
            (f as Map<String, dynamic>)['servicio'] as Map<String, dynamic>,
          ),
          veces: _entero(f['veces']),
        ),
    ],
    promocion: promocion == null
        ? null
        : promocionDeJson(promocion as Map<String, dynamic>),
    premiosPendientes: _entero(j['premios_pendientes']),
  );
}
