import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;

// Copias en el equipo de las imágenes de la nube (fotos de citas y logo). Se
// pueden volver a bajar, así que nada de aquí es indispensable. Se borra al
// cerrar sesión: son imágenes del negocio y de sus clientes.
class CacheImagenes {
  CacheImagenes(Directory base) : carpeta = _carpetaEn(base);

  static const _sinUsar = Duration(days: 30);

  static Directory _carpetaEn(Directory base) =>
      Directory(p.join(base.path, 'adjuntos_nube'));

  final Directory carpeta;
  bool _cerrada = false;

  // [ruta] va separada con "/", como en el servidor.
  File archivo(String ruta) =>
      File(p.joinAll([carpeta.path, ...ruta.split('/')]));

  // Escribe con otro nombre y renombra: nunca queda una imagen a medias.
  Future<void> guardar(String ruta, Uint8List bytes) async {
    if (_cerrada || kIsWeb) return;
    final destino = archivo(ruta);
    await destino.parent.create(recursive: true);
    final parcial = File('${destino.path}.parcial');
    await parcial.writeAsBytes(bytes, flush: true);
    await parcial.rename(destino.path);
    // Se cerró la sesión mientras se escribía.
    if (_cerrada) await borrar(ruta);
  }

  Future<void> borrar(String ruta) => _borrarSinFallar(archivo(ruta));

  Future<void> cerrar() {
    _cerrada = true;
    return _borrarSinFallar(carpeta);
  }

  // Quita lo que lleva más de 30 días. Nunca lanza.
  static Future<void> limpiar(Directory base, {DateTime? ahora}) async {
    try {
      final raiz = _carpetaEn(base);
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
    if (kIsWeb) return;
    try {
      await f.delete(recursive: true);
    } on FileSystemException {
      // Ya no estaba.
    }
  }
}
