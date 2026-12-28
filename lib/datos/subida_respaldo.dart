import 'ajustes_repo.dart';
import 'mapeos.dart' show fechaAJson, instanteAJson;
import 'respaldo_repo.dart';
import 'tablas.dart' show EstadoCita;

// Prepara un respaldo JSON de la app para subirlo a la nube (RPC
// importar_respaldo). No conoce Supabase: solo lee, valida y convierte al
// formato del servidor (claves en snake_case, fechas en UTC).

const textoRespaldoDanadoSubida =
    'No se pudo subir el respaldo: los datos están dañados. No se subió nada.';

const textoCitasEncimadasSubida =
    'El respaldo tiene citas encimadas. No se subió nada.';

// Cuántos pares de citas encimadas se guardan para mostrarlos (el total se
// cuenta aparte).
const maximoParesEncimados = 200;

// Una cita lleva un cliente o, si es de invitado, un nombre no vacío; si no
// trae ninguno de los dos, el respaldo está dañado.
String? _nombreInvitado(Map<String, dynamic> cita) {
  final nombre = cita['invitadoNombre'] as String?;
  if (cita['clienteId'] == null && (nombre == null || nombre.trim().isEmpty)) {
    throw _danado();
  }
  return nombre;
}

ArgumentError _danado() => ArgumentError(textoRespaldoDanadoSubida);

// Una cita de un par encimado: hora local y nombre del cliente.
class CitaEncimada {
  const CitaEncimada({
    required this.inicio,
    required this.fin,
    required this.cliente,
  });

  final DateTime inicio;
  final DateTime fin;
  final String cliente;
}

// Dos citas activas (programadas o completadas) que se cruzan; [primera]
// empieza antes (o a la vez) que [segunda].
class ParEncimado {
  const ParEncimado(this.primera, this.segunda);

  final CitaEncimada primera;
  final CitaEncimada segunda;
}

// Un respaldo listo para subir.
class SubidaPreparada {
  const SubidaPreparada({
    required this.resumen,
    required this.datos,
    required this.conteos,
    required this.nombreNegocio,
    required this.encimadas,
    required this.totalEncimadas,
  });

  final ResumenRespaldo resumen;
  // Parámetro p_datos de importar_respaldo.
  final Map<String, Object?> datos;
  // Filas que debe insertar el servidor en cada tabla (mismas claves que su
  // respuesta).
  final Map<String, int> conteos;
  // Nombre que tomará el negocio (null si el respaldo no trae uno).
  final String? nombreNegocio;
  // Los primeros pares encimados (hasta [maximoParesEncimados]).
  final List<ParEncimado> encimadas;
  // Total de pares encimados.
  final int totalEncimadas;

  bool get hayEncimadas => totalEncimadas > 0;
}

DateTime _fecha(Object? v) => v is int
    ? DateTime.fromMillisecondsSinceEpoch(v)
    : DateTime.parse(v as String);

// Sin zona el texto es hora local; con zona se respeta. Sale en UTC con Z.
String _instante(Object? v) => instanteAJson(_fecha(v));

String? _instanteONulo(Object? v) => v == null ? null : _instante(v);

// Solo el día (local), sin hora ni zona.
String? _soloFecha(Object? v) {
  if (v == null) return null;
  var d = _fecha(v);
  if (d.isUtc) d = d.toLocal();
  return fechaAJson(d);
}

class _CitaActiva {
  _CitaActiva(this.inicio, this.fin, this.cliente);
  final DateTime inicio;
  final DateTime fin;
  final CitaEncimada cliente;
}

// Lee, valida y convierte el respaldo [texto]. Lanza ArgumentError con un
// mensaje en español si no es un respaldo, es de una versión más nueva o sus
// datos están dañados.
SubidaPreparada prepararSubida(
  String texto, {
  required int versionBaseDeDatosActual,
}) {
  final (resumen, tablas) = leerRespaldoNormalizado(
    texto,
    versionBaseDeDatosActual: versionBaseDeDatosActual,
  );
  try {
    return _convertir(resumen, tablas);
  } catch (_) {
    throw _danado();
  }
}

SubidaPreparada _convertir(
  ResumenRespaldo resumen,
  Map<String, dynamic> tablas,
) {
  List<Map<String, dynamic>> filas(String n) {
    final t = tablas[n];
    if (t == null) return const [];
    return [for (final f in t as List) f as Map<String, dynamic>];
  }

  final servicios = [
    for (final f in filas('servicios'))
      {
        'id': f['id'] as int,
        'nombre': f['nombre'] as String,
        'duracion_minutos': f['duracionMinutos'] as int,
        'precio': f['precio'] as num?,
        'activo': f['activo'] as bool,
      },
  ];
  final horarios = [
    for (final f in filas('horariosBase'))
      {
        'dia_semana': f['diaSemana'] as int,
        'hora_inicio_minutos': f['horaInicioMinutos'] as int,
        'hora_fin_minutos': f['horaFinMinutos'] as int,
        'abierto': f['abierto'] as bool,
      },
  ];
  final bloqueos = [
    for (final f in filas('bloqueos'))
      {
        'inicio': _instante(f['inicio']),
        'fin': _instante(f['fin']),
        'motivo': f['motivo'] as String?,
        'serie_id': f['serieId'] as String?,
        'todo_el_dia': f['todoElDia'] as bool,
      },
  ];
  final promociones = [
    for (final f in filas('promociones'))
      {
        'id': f['id'] as int,
        'nombre': f['nombre'] as String,
        'visitas_necesarias': f['visitasNecesarias'] as int,
        'tipo_premio': f['tipoPremio'] as String,
        'descuento_porcentaje': f['descuentoPorcentaje'] as int?,
        'activa': f['activa'] as bool,
        'creada_en': _instante(f['creadaEn']),
      },
  ];
  final filasClientes = filas('clientes');
  final clientes = [
    for (final f in filasClientes)
      {
        'id': f['id'] as int,
        'nombre': f['nombre'] as String,
        'telefono': f['telefono'] as String?,
        'cumpleanos': _soloFecha(f['cumpleanos']),
        'notas': f['notas'] as String?,
        'fidelidad_desde': _instanteONulo(f['fidelidadDesde']),
        'promocion_id': f['promocionId'] as int?,
        'creada_en': _instante(f['creadaEn']),
      },
  ];
  final filasCitas = filas('citas');
  final citas = [
    for (final f in filasCitas)
      {
        'id': f['id'] as int,
        'cliente_id': f['clienteId'] as int?,
        'invitado_nombre': _nombreInvitado(f),
        'inicio': _instante(f['inicio']),
        'fin': _instante(f['fin']),
        'estado': f['estado'] as String,
        'notas': f['notas'] as String?,
      },
  ];
  final citaServicios = [
    for (final f in filas('citaServicios'))
      {
        'cita_id': f['citaId'] as int,
        'servicio_id': f['servicioId'] as int,
        'orden': f['orden'] as int,
        'duracion_minutos': f['duracionMinutos'] as int,
        'precio': f['precio'] as num?,
      },
  ];
  final premios = [
    for (final f in filas('premios'))
      {
        'cliente_id': f['clienteId'] as int,
        'promocion_id': f['promocionId'] as int,
        'ganado_el': _instante(f['ganadoEl']),
        'cita_ganada_id': f['citaGanadaId'] as int?,
        'ciclo_desde_anterior': _instanteONulo(f['cicloDesdeAnterior']),
        'reclamado_el': _instanteONulo(f['reclamadoEl']),
        'cita_reclamo_id': f['citaReclamoId'] as int?,
      },
  ];

  // Nombre, modo y colores: solo estos ajustes viajan (el logo no).
  final locales = {
    for (final f in filas('ajustes'))
      f['clave'] as String: f['valor'] as String,
  };
  final nombre = locales[claveAjusteNombre]?.trim();
  final nombreNegocio =
      (nombre == null || nombre.isEmpty || nombre == nombreNegocioPorDefecto)
      ? null
      : nombre;
  final ajustes = <Map<String, String>>[];
  final modo = locales[claveAjusteModo];
  if (modo == 'claro' || modo == 'oscuro') {
    ajustes.add({'clave': claveAjusteModo, 'valor': modo!});
  }
  for (final clave in const [
    claveAjustePrincipal,
    claveAjusteTextoClaro,
    claveAjusteTextoOscuro,
  ]) {
    final color = hexAColor(locales[clave] ?? '');
    if (color != null) {
      ajustes.add({'clave': clave, 'valor': colorAHex(color)});
    }
  }

  final nombres = {
    for (final f in filasClientes) f['id'] as int: f['nombre'] as String,
  };
  final (encimadas, total) = _buscarEncimadas(filasCitas, nombres);

  return SubidaPreparada(
    resumen: resumen,
    nombreNegocio: nombreNegocio,
    datos: {
      'nombre': ?nombreNegocio,
      'ajustes': ajustes,
      'servicios': servicios,
      'horarios_base': horarios,
      'bloqueos': bloqueos,
      'promociones': promociones,
      'clientes': clientes,
      'citas': citas,
      'cita_servicios': citaServicios,
      'premios': premios,
    },
    conteos: {
      'servicios': servicios.length,
      'horarios_base': horarios.length,
      'bloqueos': bloqueos.length,
      'promociones': promociones.length,
      'clientes': clientes.length,
      'citas': citas.length,
      'cita_servicios': citaServicios.length,
      'premios': premios.length,
    },
    encimadas: encimadas,
    totalEncimadas: total,
  );
}

// Pares de citas programadas o completadas que se cruzan (tocarse en el borde
// no cuenta). Se ordenan por inicio y se compara cada una con todas las que
// siguen abiertas, así se encuentran también las que cubre una cita larga.
(List<ParEncimado>, int) _buscarEncimadas(
  List<Map<String, dynamic>> citas,
  Map<int, String> nombres,
) {
  final activas = <_CitaActiva>[];
  for (final f in citas) {
    final estado = f['estado'];
    if (estado != EstadoCita.programada.name &&
        estado != EstadoCita.completada.name) {
      continue;
    }
    final inicio = _fecha(f['inicio']);
    final fin = _fecha(f['fin']);
    // Una cita sin duración no ocupa tiempo (el servidor la rechaza aparte).
    if (!fin.isAfter(inicio)) continue;
    activas.add(
      _CitaActiva(
        inicio,
        fin,
        CitaEncimada(
          inicio: inicio.toLocal(),
          fin: fin.toLocal(),
          cliente:
              nombres[f['clienteId'] as int?] ??
              ((f['invitadoNombre'] as String?) ?? ''),
        ),
      ),
    );
  }
  activas.sort((a, b) {
    final c = a.inicio.compareTo(b.inicio);
    return c != 0 ? c : a.fin.compareTo(b.fin);
  });

  final pares = <ParEncimado>[];
  var total = 0;
  final abiertas = <_CitaActiva>[];
  for (final c in activas) {
    abiertas.removeWhere((a) => !a.fin.isAfter(c.inicio));
    for (final a in abiertas) {
      total++;
      if (pares.length < maximoParesEncimados) {
        pares.add(ParEncimado(a.cliente, c.cliente));
      }
    }
    abiertas.add(c);
  }
  return (pares, total);
}
