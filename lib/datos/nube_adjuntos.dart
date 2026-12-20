import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'adjuntos_repo.dart' show maxAdjuntosPorCita;
import 'base_de_datos.dart';
import 'cache_imagenes.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'formato_imagen.dart';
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

  final ContextoNube _c;
  final CacheImagenes _cache;
  final Duration tiempoArchivo;

  final _descargas = <String, Future<Uint8List>>{};

  StorageFileApi get _almacen => _c.cliente.storage.from(_espacio);

  String _ruta(int citaId, String nombre) => '${_c.negocioId}/$citaId/$nombre';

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

  // De la caché o, si no está, del servidor. Dos peticiones del mismo archivo
  // comparten la descarga.
  @override
  Future<Uint8List> leer(CitaAdjunto a) {
    final ruta = _ruta(a.citaId, a.archivo);
    return _descargas[ruta] ??= _leer(ruta).whenComplete(() {
      // Sin flecha: devolver el Future quitado haría que se esperara a sí mismo.
      _descargas.remove(ruta);
    });
  }

  Future<Uint8List> _leer(String ruta) async {
    final copia = await _cache.leer(ruta);
    if (copia != null) return copia;
    try {
      final bytes = await _almacen.download(ruta).timeout(tiempoArchivo);
      await _cache.guardar(ruta, bytes);
      return bytes;
    } catch (e) {
      throw traducirErrorDatos(e);
    }
  }

  // Sube las imágenes una por una. Si una falla, las anteriores se quedan y el
  // error dice cuántas se subieron.
  @override
  Future<void> agregarAdjuntos(int citaId, List<Uint8List> imagenes) async {
    if (imagenes.isEmpty) return;
    final existentes = await _c.proteger(
      () => _c.cliente
          .from('cita_adjuntos')
          .count()
          .eq('negocio_id', _c.negocioId)
          .eq('cita_id', citaId),
    );
    if (existentes + imagenes.length > maxAdjuntosPorCita) {
      throw ErrorDatos('Máximo $maxAdjuntosPorCita imágenes por cita.');
    }
    for (final (i, imagen) in imagenes.indexed) {
      try {
        await _subir(citaId, imagen);
      } on ErrorDatos catch (e) {
        if (imagenes.length == 1) rethrow;
        throw ErrorDatos(
          'Se subieron $i de ${imagenes.length} imágenes. ${e.message}',
          esProblemaDeRed: e.esProblemaDeRed,
        );
      }
    }
  }

  Future<void> _subir(int citaId, Uint8List bytes) => _c.escribir(
    {'cita_adjuntos'},
    () async {
      final motivo = motivoImagenNoAdmitida(bytes);
      if (motivo != null) throw ErrorDatos(motivo);
      final formato = formatoImagen(bytes)!;
      final nombre = nombreImagenNueva(formato.extension);
      final ruta = _ruta(citaId, nombre);
      // Primero el archivo y luego la fila: quien vea la fila ya puede bajarlo.
      await _almacen.uploadBinary(
        ruta,
        bytes,
        fileOptions: FileOptions(contentType: formato.tipo),
      );
      // La copia evita volver a bajarla.
      await _cache.guardar(ruta, bytes);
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
}
