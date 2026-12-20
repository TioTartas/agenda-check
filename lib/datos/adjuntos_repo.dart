import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'adjuntos_almacen.dart';
import 'base_de_datos.dart';
import 'tablas.dart';

const maxAdjuntosPorCita = 5;

// Días que se conservan las imágenes de una cita ya no programada.
const diasConservarImagenes = 7;

// Fecha en que se borrarán las imágenes de una cita que terminó en [fin].
DateTime fechaBorradoImagenes(DateTime fin) =>
    fin.add(const Duration(days: diasConservarImagenes));

// Limpieza automática: borra filas y archivos de imágenes de citas completadas,
// canceladas o no asistidas cuyo fin pasó hace más de [diasConservarImagenes]
// días, y los archivos sueltos. Nunca lanza: registra el error y sigue.
Future<void> limpiarAdjuntos(
  BaseDeDatos bd,
  AdjuntosAlmacen almacen, {
  DateTime? ahora,
}) async {
  try {
    final limite = (ahora ?? DateTime.now()).subtract(
      const Duration(days: diasConservarImagenes),
    );
    final vencidas =
        await (bd.select(bd.citas)..where(
              (t) =>
                  t.estado.equalsValue(EstadoCita.programada).not() &
                  t.fin.isSmallerThanValue(limite),
            ))
            .map((c) => c.id)
            .get();
    if (vencidas.isNotEmpty) {
      final filas = await (bd.select(
        bd.citaAdjuntos,
      )..where((t) => t.citaId.isIn(vencidas))).get();
      if (filas.isNotEmpty) {
        await (bd.delete(
          bd.citaAdjuntos,
        )..where((t) => t.citaId.isIn(vencidas))).go();
        await borrarArchivos(almacen, [for (final f in filas) f.archivo]);
      }
    }
    await borrarArchivosSueltos(bd, almacen);
  } catch (e) {
    debugPrint('No se pudo limpiar las imágenes: $e');
  }
}

// Borra de adjuntos/ los archivos que ninguna fila referencia.
Future<void> borrarArchivosSueltos(
  BaseDeDatos bd,
  AdjuntosAlmacen almacen,
) async {
  final usados = {
    for (final f in await bd.select(bd.citaAdjuntos).get()) f.archivo,
  };
  final sueltos = [
    for (final n in await almacen.nombres())
      if (!usados.contains(n)) n,
  ];
  await borrarArchivos(almacen, sueltos);
}

// Imágenes de una cita, de la más antigua a la más reciente.
Stream<List<CitaAdjunto>> verAdjuntos(BaseDeDatos bd, int citaId) {
  return (bd.select(bd.citaAdjuntos)
        ..where((t) => t.citaId.equals(citaId))
        ..orderBy([
          (t) => OrderingTerm.asc(t.creadoEl),
          (t) => OrderingTerm.asc(t.id),
        ]))
      .watch();
}

// Guarda las imágenes en el almacén y las asocia a la cita. Falla si la cita no
// existe o si pasaría de [maxAdjuntosPorCita]. Si algo falla, no queda ningún
// archivo guardado.
Future<void> agregarAdjuntos(
  BaseDeDatos bd,
  AdjuntosAlmacen almacen,
  int citaId,
  List<Uint8List> imagenes, {
  DateTime? ahora,
}) async {
  if (imagenes.isEmpty) return;
  final guardados = <String>[];
  try {
    for (final imagen in imagenes) {
      guardados.add(await almacen.guardar(imagen));
    }
    await bd.transaction(() async {
      final cita = await (bd.select(
        bd.citas,
      )..where((t) => t.id.equals(citaId))).getSingleOrNull();
      if (cita == null) throw ArgumentError('La cita no existe.');
      final existentes = await _contar(bd, citaId);
      if (existentes + guardados.length > maxAdjuntosPorCita) {
        throw ArgumentError('Máximo $maxAdjuntosPorCita imágenes por cita.');
      }
      await insertarAdjuntos(bd, citaId, guardados, ahora: ahora);
    });
  } catch (_) {
    await borrarArchivos(almacen, guardados);
    rethrow;
  }
}

// Inserta las filas de archivos ya guardados al almacén (sin validar el máximo;
// quien llama lo valida). Pensado para usarse dentro de una transacción.
Future<void> insertarAdjuntos(
  BaseDeDatos bd,
  int citaId,
  List<String> archivos, {
  DateTime? ahora,
}) async {
  final creadoEl = ahora ?? DateTime.now();
  for (final archivo in archivos) {
    await bd
        .into(bd.citaAdjuntos)
        .insert(
          CitaAdjuntosCompanion.insert(
            citaId: citaId,
            archivo: archivo,
            creadoEl: creadoEl,
          ),
        );
  }
}

// Quita la imagen: primero la fila y luego el archivo.
Future<void> quitarAdjunto(
  BaseDeDatos bd,
  AdjuntosAlmacen almacen,
  int adjuntoId,
) async {
  final fila = await (bd.select(
    bd.citaAdjuntos,
  )..where((t) => t.id.equals(adjuntoId))).getSingleOrNull();
  if (fila == null) return;
  await (bd.delete(bd.citaAdjuntos)..where((t) => t.id.equals(adjuntoId))).go();
  await almacen.borrar(fila.archivo);
}

// Borra varios archivos sin fallar (para limpiar tras un error).
Future<void> borrarArchivos(
  AdjuntosAlmacen almacen,
  List<String> nombres,
) async {
  for (final n in nombres) {
    try {
      await almacen.borrar(n);
    } catch (_) {}
  }
}

Future<int> _contar(BaseDeDatos bd, int citaId) async {
  final cuenta = bd.citaAdjuntos.id.count();
  final q = bd.selectOnly(bd.citaAdjuntos)
    ..addColumns([cuenta])
    ..where(bd.citaAdjuntos.citaId.equals(citaId));
  return (await q.getSingle()).read(cuenta) ?? 0;
}
