import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:flutter/foundation.dart' show debugPrint;

import 'adjuntos_almacen.dart';
import 'adjuntos_repo.dart';
import 'base_de_datos.dart';

const _appId = 'AgendaCheck';
// Respaldos anteriores al cambio de nombre.
const _appIdAnterior = 'nailsCheck';
const _formatoActual = 1;

// Fechas como texto ISO 8601 (no milisegundos); los enums ya salen por nombre.
final _serializador = ValueSerializer.defaults(
  serializeDateTimeValuesAsString: true,
);

// Resumen de un respaldo, para mostrarlo antes de importar.
class ResumenRespaldo {
  final DateTime? creadoEl;
  final String versionApp;
  final int versionBaseDeDatos;
  final int clientes;
  final int citas;
  final int servicios;
  final int promociones;
  final int premios;
  final int bloqueos;

  const ResumenRespaldo({
    required this.creadoEl,
    required this.versionApp,
    required this.versionBaseDeDatos,
    required this.clientes,
    required this.citas,
    required this.servicios,
    required this.promociones,
    required this.premios,
    required this.bloqueos,
  });
}

// Genera el JSON del respaldo con todas las filas de todas las tablas.
Future<Map<String, dynamic>> exportarRespaldo(
  BaseDeDatos bd, {
  required String versionApp,
  DateTime? ahora,
}) async {
  List<Map<String, dynamic>> filas(List<DataClass> l) => [
    for (final f in l) f.toJson(serializer: _serializador),
  ];

  return {
    'app': _appId,
    'formato': _formatoActual,
    'versionApp': versionApp,
    'versionBaseDeDatos': bd.schemaVersion,
    'creadoEl': (ahora ?? DateTime.now()).toIso8601String(),
    'tablas': {
      'servicios': filas(await bd.select(bd.servicios).get()),
      'horariosBase': filas(await bd.select(bd.horariosBase).get()),
      'bloqueos': filas(await bd.select(bd.bloqueos).get()),
      'promociones': filas(await bd.select(bd.promociones).get()),
      'clientes': filas(await bd.select(bd.clientes).get()),
      'citas': filas(await bd.select(bd.citas).get()),
      'citaServicios': filas(await bd.select(bd.citaServicios).get()),
      // Solo nombres de archivo: las fotos no viajan en el respaldo.
      'citaAdjuntos': filas(await bd.select(bd.citaAdjuntos).get()),
      'premios': filas(await bd.select(bd.premios).get()),
      'ajustes': filas(await bd.select(bd.ajustes).get()),
    },
  };
}

// JSON con sangría de un espacio, listo para guardar en un archivo.
String respaldoATexto(Map<String, dynamic> respaldo) =>
    const JsonEncoder.withIndent(' ').convert(respaldo);

ArgumentError _noEsRespaldo() =>
    ArgumentError('El archivo no es un respaldo de Agenda Check.');

// Valida el texto y devuelve su resumen. [versionBaseDeDatosActual] es el
// schemaVersion de la app que importa.
ResumenRespaldo leerResumen(
  String texto, {
  required int versionBaseDeDatosActual,
}) => _leer(texto, versionBaseDeDatosActual).$1;

// Como [leerResumen], pero devuelve también las tablas ya normalizadas (para
// subir el respaldo a la nube).
(ResumenRespaldo, Map<String, dynamic>) leerRespaldoNormalizado(
  String texto, {
  required int versionBaseDeDatosActual,
}) => _leer(texto, versionBaseDeDatosActual);

// Compatibilidad: los respaldos anteriores a la versión 7 usan la clave
// 'clientas' y el campo 'clientaId'; se pasan a 'clientes' y 'clienteId'.
Map<String, dynamic> _normalizarTablas(Map<String, dynamic> original) {
  final tablas = Map<String, dynamic>.of(original);
  if (tablas['clientes'] == null && tablas['clientas'] != null) {
    tablas['clientes'] = tablas['clientas'];
  }
  tablas.remove('clientas');
  for (final nombre in const ['citas', 'premios']) {
    final t = tablas[nombre];
    if (t is! List) continue;
    tablas[nombre] = [
      for (final f in t)
        if (f is Map<String, dynamic> &&
            f.containsKey('clientaId') &&
            !f.containsKey('clienteId'))
          {
            for (final e in f.entries)
              (e.key == 'clientaId' ? 'clienteId' : e.key): e.value,
          }
        else
          f,
    ];
  }
  _convertirServicioDeCita(tablas);
  return tablas;
}

// Compatibilidad: los respaldos anteriores a la versión 8 guardan un solo
// servicio por cita (citas.servicioId) y no traen 'citaServicios'. Se genera
// una fila por cita (orden 0) con la duración y el precio del servicio del
// mismo respaldo; si ese servicio no existe, la duración es fin - inicio y el
// precio queda vacío.
void _convertirServicioDeCita(Map<String, dynamic> tablas) {
  final citas = tablas['citas'];
  if (citas is! List) return;
  final traeServicio = citas.any(
    (f) => f is Map<String, dynamic> && f.containsKey('servicioId'),
  );
  if (!traeServicio) return;
  final servicios = <Object?, Map<String, dynamic>>{
    if (tablas['servicios'] is List)
      for (final s in tablas['servicios'] as List)
        if (s is Map<String, dynamic>) s['id']: s,
  };
  final generar = tablas['citaServicios'] == null;
  final filas = <Map<String, dynamic>>[];
  final nuevas = <Object?>[];
  for (final f in citas) {
    if (f is! Map<String, dynamic> || !f.containsKey('servicioId')) {
      nuevas.add(f);
      continue;
    }
    final sinServicio = {
      for (final e in f.entries)
        if (e.key != 'servicioId') e.key: e.value,
    };
    nuevas.add(sinServicio);
    if (!generar) continue;
    final servicio = servicios[f['servicioId']];
    final inicio = DateTime.tryParse('${f['inicio']}');
    final fin = DateTime.tryParse('${f['fin']}');
    filas.add({
      'id': filas.length + 1,
      'citaId': f['id'],
      'servicioId': f['servicioId'],
      'orden': 0,
      'duracionMinutos':
          servicio?['duracionMinutos'] ??
          ((inicio != null && fin != null)
              ? fin.difference(inicio).inMinutes
              : 0),
      'precio': servicio?['precio'],
    });
  }
  tablas['citas'] = nuevas;
  if (generar) tablas['citaServicios'] = filas;
}

(ResumenRespaldo, Map<String, dynamic>) _leer(String texto, int versionActual) {
  final Object? json;
  try {
    json = jsonDecode(texto);
  } on FormatException {
    throw _noEsRespaldo();
  }
  if (json is! Map<String, dynamic> ||
      (json['app'] != _appId && json['app'] != _appIdAnterior) ||
      json['tablas'] is! Map<String, dynamic>) {
    throw _noEsRespaldo();
  }
  final formato = json['formato'];
  final versionBd = json['versionBaseDeDatos'];
  if (formato is! int || versionBd is! int) throw _noEsRespaldo();
  if (formato > _formatoActual || versionBd > versionActual) {
    throw ArgumentError(
      'El respaldo es de una versión más nueva de la app. '
      'Actualiza la app antes de importarlo.',
    );
  }
  final tablas = _normalizarTablas(json['tablas'] as Map<String, dynamic>);
  int cuenta(String n) {
    final t = tablas[n];
    if (t == null) return 0;
    if (t is! List) throw _noEsRespaldo();
    return t.length;
  }

  final resumen = ResumenRespaldo(
    creadoEl: DateTime.tryParse('${json['creadoEl']}'),
    versionApp: '${json['versionApp'] ?? ''}',
    versionBaseDeDatos: versionBd,
    clientes: cuenta('clientes'),
    citas: cuenta('citas'),
    servicios: cuenta('servicios'),
    promociones: cuenta('promociones'),
    premios: cuenta('premios'),
    bloqueos: cuenta('bloqueos'),
  );
  return (resumen, tablas);
}

// Borrado en orden inverso de dependencias.
Future<void> _borrarTablas(BaseDeDatos bd) async {
  await bd.delete(bd.premios).go();
  await bd.delete(bd.citaAdjuntos).go();
  await bd.delete(bd.citaServicios).go();
  await bd.delete(bd.citas).go();
  await bd.delete(bd.clientes).go();
  await bd.delete(bd.promociones).go();
  await bd.delete(bd.bloqueos).go();
  await bd.delete(bd.horariosBase).go();
  await bd.delete(bd.servicios).go();
}

// Borra todas las filas de todas las tablas en una transacción.
// Borra también nombre y colores (vuelven a los de por defecto). No toca los
// ajustes de respaldo (viven en SharedPreferences).
// Los archivos de adjuntos se borran solo cuando la transacción terminó bien.
Future<void> borrarTodosLosDatos(
  BaseDeDatos bd, {
  AdjuntosAlmacen? almacen,
}) async {
  await bd.transaction(() => borrarFilasDeTodo(bd));
  await (almacen ?? almacenAdjuntos).vaciar();
}

// Borra las filas de todas las tablas (también los ajustes del negocio). Debe
// llamarse dentro de una transacción; no toca los archivos de adjuntos.
Future<void> borrarFilasDeTodo(BaseDeDatos bd) async {
  await _borrarTablas(bd);
  await bd.delete(bd.ajustes).go();
}

// Conteos de lo que hay ahora en la base de datos.
Future<ResumenRespaldo> resumenActual(BaseDeDatos bd) async => leerResumen(
  respaldoATexto(await exportarRespaldo(bd, versionApp: '')),
  versionBaseDeDatosActual: bd.schemaVersion,
);

// Reemplaza todos los datos por los del respaldo, conservando los ids.
// Todo ocurre en una transacción: si algo falla, los datos previos quedan.
Future<void> importarRespaldo(
  BaseDeDatos bd,
  String texto, {
  AdjuntosAlmacen? almacen,
}) async {
  final tablas = _leer(texto, bd.schemaVersion).$2;

  List<Map<String, dynamic>> filas(String n) {
    final t = tablas[n];
    if (t == null) return const [];
    return [for (final f in t as List) f as Map<String, dynamic>];
  }

  Future<void> insertar<T extends DataClass>(
    TableInfo<Table, T> tabla,
    String nombre,
    T Function(Map<String, dynamic>, {ValueSerializer? serializer}) leer,
  ) async {
    for (final f in filas(nombre)) {
      await bd
          .into(tabla)
          .insert(leer(f, serializer: _serializador) as Insertable<T>);
    }
  }

  final alm = almacen ?? almacenAdjuntos;
  // Solo se conservan las imágenes cuyo archivo está en esta tablet y cuya
  // cita viene en el respaldo. Respaldos viejos no traen 'citaAdjuntos'.
  final idsCitas = {for (final c in filas('citas')) c['id']};
  final adjuntos = [
    for (final f in filas('citaAdjuntos'))
      if (f['archivo'] is String &&
          !(f['archivo'] as String).contains('/') &&
          !(f['archivo'] as String).contains('\\') &&
          idsCitas.contains(f['citaId']) &&
          alm.archivo(f['archivo'] as String).existsSync())
        f,
  ];

  try {
    await bd.transaction(() async {
      await _borrarTablas(bd);

      await insertar(bd.servicios, 'servicios', Servicio.fromJson);
      await insertar(bd.horariosBase, 'horariosBase', HorarioDia.fromJson);
      await insertar(bd.bloqueos, 'bloqueos', Bloqueo.fromJson);
      await insertar(bd.promociones, 'promociones', Promocion.fromJson);
      await insertar(bd.clientes, 'clientes', Cliente.fromJson);
      await insertar(bd.citas, 'citas', Cita.fromJson);
      await insertar(bd.citaServicios, 'citaServicios', CitaServicio.fromJson);
      for (final f in adjuntos) {
        await bd
            .into(bd.citaAdjuntos)
            .insert(CitaAdjunto.fromJson(f, serializer: _serializador));
      }
      await insertar(bd.premios, 'premios', Premio.fromJson);
      // Respaldos viejos no traen ajustes: se conservan los actuales.
      if (tablas['ajustes'] != null) {
        await bd.delete(bd.ajustes).go();
        await insertar(bd.ajustes, 'ajustes', Ajuste.fromJson);
      }
    });
  } catch (_) {
    throw ArgumentError(
      'No se pudo importar el respaldo: los datos están dañados. '
      'Tus datos actuales no se modificaron.',
    );
  }
  // Se borran los archivos que ninguna fila conserva.
  try {
    await borrarArchivosSueltos(bd, alm);
  } catch (e) {
    debugPrint('No se pudieron borrar las imágenes sobrantes: $e');
  }
}
