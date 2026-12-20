import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'adjuntos_repo.dart' show maxAdjuntosPorCita;
import 'base_de_datos.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'mapeos.dart';

// Imágenes de las citas en Supabase Storage (espacio privado "adjuntos").
// La ruta del archivo es negocio_id/cita_id/nombre y la tabla cita_adjuntos
// solo guarda el nombre. Lo ya visto queda en una caché del equipo con esa
// misma ruta; se borra al cerrar sesión.
class AdjuntosNube implements DatosAdjuntos {
  AdjuntosNube(this._c, Directory base, {this.tiempoArchivo = tiempoPorArchivo})
    : carpeta = carpetaEn(base);

  static const _espacio = 'adjuntos';
  // Una foto tarda más que una consulta: tiempo máximo por archivo.
  static const tiempoPorArchivo = Duration(seconds: 60);
  static const _sinUsar = Duration(days: 30);
  static final _azar = Random();

  static Directory carpetaEn(Directory base) =>
      Directory(p.join(base.path, 'adjuntos_nube'));

  final ContextoNube _c;
  // Raíz de la caché.
  final Directory carpeta;
  final Duration tiempoArchivo;

  final _descargas = <String, Future<void>>{};
  bool _cerrado = false;

  StorageFileApi get _almacen => _c.cliente.storage.from(_espacio);

  String _ruta(int citaId, String nombre) => '${_c.negocioId}/$citaId/$nombre';

  File _enCache(String ruta) =>
      File(p.joinAll([carpeta.path, ...ruta.split('/')]));

  @override
  File archivo(CitaAdjunto a) => _enCache(_ruta(a.citaId, a.archivo));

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
    if (await _enCache(ruta).exists()) return;
    try {
      final bytes = await _almacen.download(ruta).timeout(tiempoArchivo);
      await _guardarEnCache(ruta, bytes);
    } catch (e) {
      throw traducirErrorDatos(e);
    }
  }

  // Escribe con otro nombre y renombra: nunca queda una imagen a medias.
  Future<void> _guardarEnCache(String ruta, Uint8List bytes) async {
    if (_cerrado) return;
    final destino = _enCache(ruta);
    await destino.parent.create(recursive: true);
    final parcial = File('${destino.path}.parcial');
    await parcial.writeAsBytes(bytes, flush: true);
    await parcial.rename(destino.path);
    // Se cerró la sesión mientras se escribía.
    if (_cerrado) await _borrarSinFallar(destino);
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
        await _guardarEnCache(ruta, bytes);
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
        await _borrarSinFallar(_enCache(ruta));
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
      await _borrarDelServidor(_ruta(a.citaId, a.archivo));
      await _borrarSinFallar(archivo(a));
    }
  }

  Future<void> _borrarDelServidor(String ruta) async {
    try {
      await _almacen.remove([ruta]).timeout(const Duration(seconds: 10));
    } catch (_) {
      // Lo recoge la limpieza del servidor.
    }
  }

  // Al salir de la cuenta no quedan fotos de clientes en el equipo.
  Future<void> cerrar() {
    _cerrado = true;
    return _borrarSinFallar(carpeta);
  }

  // Quita de la caché lo que lleva más de 30 días (si hace falta se vuelve a
  // bajar). Nunca lanza.
  static Future<void> limpiarCache(Directory base, {DateTime? ahora}) async {
    try {
      final raiz = carpetaEn(base);
      if (!await raiz.exists()) return;
      final limite = (ahora ?? DateTime.now()).subtract(_sinUsar);
      await for (final f in raiz.list(recursive: true)) {
        if (f is File && (await f.lastModified()).isBefore(limite)) {
          await _borrarSinFallar(f);
        }
      }
    } on FileSystemException {
      // La caché no es indispensable.
    }
  }

  static Future<void> _borrarSinFallar(FileSystemEntity f) async {
    try {
      await f.delete(recursive: true);
    } on FileSystemException {
      // Ya no estaba.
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
