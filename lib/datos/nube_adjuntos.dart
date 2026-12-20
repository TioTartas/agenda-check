import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'adjuntos_repo.dart' show maxAdjuntosPorCita;
import 'base_de_datos.dart';
import 'cache_imagenes.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'mapeos.dart';

// Imágenes de las citas en Supabase Storage (espacio privado "adjuntos").
// La ruta del archivo es negocio_id/cita_id/nombre y la tabla cita_adjuntos
// solo guarda el nombre. Lo ya visto queda en [CacheImagenes] con esa misma
// ruta.
class AdjuntosNube implements DatosAdjuntos {
  AdjuntosNube(this._c, this._cache, {this.tiempoArchivo = tiempoPorArchivo});

  static const _espacio = 'adjuntos';
  // Una foto tarda más que una consulta: tiempo máximo por archivo.
  static const tiempoPorArchivo = Duration(seconds: 60);
  static final _azar = Random();

  final ContextoNube _c;
  final CacheImagenes _cache;
  final Duration tiempoArchivo;

  final _descargas = <String, Future<void>>{};

  StorageFileApi get _almacen => _c.cliente.storage.from(_espacio);

  String _ruta(int citaId, String nombre) => '${_c.negocioId}/$citaId/$nombre';

  @override
  File archivo(CitaAdjunto a) => _cache.archivo(_ruta(a.citaId, a.archivo));

  @override
  Stream<List<CitaAdjunto>> verAdjuntos(int citaId) => _c.avisos.ver(
    'adjuntos:$citaId',
    {'cita_adjuntos'},
    () => _c.proteger(() async {
      final filas = await _c.cliente
          .from('cita_adjuntos')
          .select()
          .eq('negocio_id', _c.negocioId)
          .eq('cita_id', citaId)
          .order('id', ascending: true);
      return [for (final f in filas) adjuntoDeJson(f)];
    }),
  );

  // Baja la imagen a la caché si no está. Dos peticiones del mismo archivo
  // comparten la descarga.
  @override
  Future<void> descargar(CitaAdjunto a) {
    final ruta = _ruta(a.citaId, a.archivo);
    return _descargas[ruta] ??= _descargar(ruta).whenComplete(() {
      // Sin flecha: devolver el Future quitado haría que se esperara a sí mismo.
      _descargas.remove(ruta);
    });
  }

  Future<void> _descargar(String ruta) async {
    if (await _cache.archivo(ruta).exists()) return;
    try {
      final bytes = await _almacen.download(ruta).timeout(tiempoArchivo);
      await _cache.guardar(ruta, bytes);
    } catch (e) {
      throw traducirErrorDatos(e);
    }
  }

  // Sube las imágenes una por una. Si una falla, las anteriores se quedan y el
  // error dice cuántas se subieron.
  @override
  Future<void> agregarAdjuntos(int citaId, List<String> rutasOrigen) async {
    if (rutasOrigen.isEmpty) return;
    final existentes = await _c.proteger(
      () => _c.cliente
          .from('cita_adjuntos')
          .count()
          .eq('negocio_id', _c.negocioId)
          .eq('cita_id', citaId),
    );
    if (existentes + rutasOrigen.length > maxAdjuntosPorCita) {
      throw ErrorDatos('Máximo $maxAdjuntosPorCita imágenes por cita.');
    }
    for (final (i, origen) in rutasOrigen.indexed) {
      try {
        await _subir(citaId, origen);
      } on ErrorDatos catch (e) {
        if (rutasOrigen.length == 1) rethrow;
        throw ErrorDatos(
          'Se subieron $i de ${rutasOrigen.length} imágenes. ${e.message}',
          esProblemaDeRed: e.esProblemaDeRed,
        );
      }
    }
  }

  Future<void> _subir(int citaId, String origen) => _c.escribir(
    {'cita_adjuntos'},
    () async {
      final bytes = await File(origen).readAsBytes();
      final (extension, tipo) = _formato(bytes);
      final marca = DateTime.now().microsecondsSinceEpoch;
      final nombre =
          'adj_${marca}_${_azar.nextInt(1 << 32).toRadixString(36)}.$extension';
      final ruta = _ruta(citaId, nombre);
      // Primero el archivo y luego la fila: quien vea la fila ya puede bajarlo.
      await _almacen.uploadBinary(
        ruta,
        bytes,
        fileOptions: FileOptions(contentType: tipo),
      );
      // La copia local evita volver a bajarla; si falla, se bajará.
      try {
        await _cache.guardar(ruta, bytes);
      } on FileSystemException {
        // Sin espacio en el equipo: la imagen ya está en el servidor.
      }
      try {
        await _c.cliente.from('cita_adjuntos').insert({
          'negocio_id': _c.negocioId,
          'cita_id': citaId,
          'archivo': nombre,
        });
      } on PostgrestException {
        // El servidor rechazó la fila: el archivo sobra. Con un fallo de red no
        // se borra, porque la fila pudo haberse guardado.
        await _borrarDelServidor(ruta);
        await _cache.borrar(ruta);
        rethrow;
      }
    },
    tiempo: tiempoArchivo,
  );

  // Primero la fila y luego el archivo: si el archivo no se puede borrar queda
  // suelto y lo recoge la limpieza del servidor.
  @override
  Future<void> quitarAdjunto(int adjuntoId) async {
    final filas = await _c.escribir(
      {'cita_adjuntos'},
      () => _c.cliente
          .from('cita_adjuntos')
          .delete()
          .eq('negocio_id', _c.negocioId)
          .eq('id', adjuntoId)
          .select(),
    );
    for (final f in filas) {
      final a = adjuntoDeJson(f);
      final ruta = _ruta(a.citaId, a.archivo);
      await _borrarDelServidor(ruta);
      await _cache.borrar(ruta);
    }
  }

  Future<void> _borrarDelServidor(String ruta) async {
    try {
      await _almacen.remove([ruta]).timeout(const Duration(seconds: 10));
    } catch (_) {
      // Lo recoge la limpieza del servidor.
    }
  }

  // La galería puede entregar PNG o WebP: se mira el inicio del archivo.
  static (String, String) _formato(Uint8List b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E) {
      return ('png', 'image/png');
    }
    if (b.length > 11 &&
        String.fromCharCodes(b, 0, 4) == 'RIFF' &&
        String.fromCharCodes(b, 8, 12) == 'WEBP') {
      return ('webp', 'image/webp');
    }
    return ('jpg', 'image/jpeg');
  }
}
