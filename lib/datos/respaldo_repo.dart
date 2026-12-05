import 'dart:convert';

import 'package:drift/drift.dart';

import 'base_de_datos.dart';

const _appId = 'nailsCheck';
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
  final int clientas;
  final int citas;
  final int servicios;
  final int promociones;
  final int premios;
  final int bloqueos;

  const ResumenRespaldo({
    required this.creadoEl,
    required this.versionApp,
    required this.versionBaseDeDatos,
    required this.clientas,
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
      'clientas': filas(await bd.select(bd.clientas).get()),
      'citas': filas(await bd.select(bd.citas).get()),
      'premios': filas(await bd.select(bd.premios).get()),
      'ajustes': filas(await bd.select(bd.ajustes).get()),
    },
  };
}

// JSON con sangría de un espacio, listo para guardar en un archivo.
String respaldoATexto(Map<String, dynamic> respaldo) =>
    const JsonEncoder.withIndent(' ').convert(respaldo);

ArgumentError _noEsRespaldo() =>
    ArgumentError('El archivo no es un respaldo de nailsCheck.');

// Valida el texto y devuelve su resumen. [versionBaseDeDatosActual] es el
// schemaVersion de la app que importa.
ResumenRespaldo leerResumen(
  String texto, {
  required int versionBaseDeDatosActual,
}) => _leer(texto, versionBaseDeDatosActual).$1;

(ResumenRespaldo, Map<String, dynamic>) _leer(String texto, int versionActual) {
  final Object? json;
  try {
    json = jsonDecode(texto);
  } on FormatException {
    throw _noEsRespaldo();
  }
  if (json is! Map<String, dynamic> ||
      json['app'] != _appId ||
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
  final tablas = json['tablas'] as Map<String, dynamic>;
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
    clientas: cuenta('clientas'),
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
  await bd.delete(bd.citas).go();
  await bd.delete(bd.clientas).go();
  await bd.delete(bd.promociones).go();
  await bd.delete(bd.bloqueos).go();
  await bd.delete(bd.horariosBase).go();
  await bd.delete(bd.servicios).go();
}

// Borra todas las filas de todas las tablas en una transacción.
// Borra también nombre y colores (vuelven a los de por defecto). No toca los
// ajustes de respaldo (viven en SharedPreferences).
Future<void> borrarTodosLosDatos(BaseDeDatos bd) =>
    bd.transaction(() async {
      await _borrarTablas(bd);
      await bd.delete(bd.ajustes).go();
    });

// Conteos de lo que hay ahora en la base de datos.
Future<ResumenRespaldo> resumenActual(BaseDeDatos bd) async => leerResumen(
  respaldoATexto(await exportarRespaldo(bd, versionApp: '')),
  versionBaseDeDatosActual: bd.schemaVersion,
);

// Reemplaza todos los datos por los del respaldo, conservando los ids.
// Todo ocurre en una transacción: si algo falla, los datos previos quedan.
Future<void> importarRespaldo(BaseDeDatos bd, String texto) async {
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

  try {
    await bd.transaction(() async {
      await _borrarTablas(bd);

      await insertar(bd.servicios, 'servicios', Servicio.fromJson);
      await insertar(bd.horariosBase, 'horariosBase', HorarioDia.fromJson);
      await insertar(bd.bloqueos, 'bloqueos', Bloqueo.fromJson);
      await insertar(bd.promociones, 'promociones', Promocion.fromJson);
      await insertar(bd.clientas, 'clientas', Clienta.fromJson);
      await insertar(bd.citas, 'citas', Cita.fromJson);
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
}
