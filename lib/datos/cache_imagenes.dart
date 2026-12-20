import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

// Copias de las imágenes de la nube (fotos de citas y logo). Se pueden volver a
// bajar, así que nada de aquí es indispensable y ningún método lanza por no
// poder leer o escribir. Se borra al cerrar sesión: son imágenes del negocio y
// de sus clientes.
//
// Las rutas van separadas con "/", como en el servidor.
abstract class CacheImagenes {
  // Null si no está.
  Future<Uint8List?> leer(String ruta);
  Future<void> guardar(String ruta, Uint8List bytes);
  Future<void> borrar(String ruta);
  // Rutas guardadas directamente en [carpeta].
  Future<List<String>> rutasEn(String carpeta);
  // Borra todo; después ya no guarda nada.
  Future<void> cerrar();
}

// La del navegador: vive mientras la página esté abierta. Al pasar de [tope]
// bytes salen las que llevan más tiempo sin verse.
class CacheEnMemoria implements CacheImagenes {
  CacheEnMemoria({this.tope = 50 * 1024 * 1024});

  final int tope;
  // Un Map de Dart conserva el orden de inserción: primero la menos reciente.
  final _imagenes = <String, Uint8List>{};
  int _peso = 0;
  bool _cerrada = false;

  @override
  Future<Uint8List?> leer(String ruta) async {
    final bytes = _imagenes.remove(ruta);
    if (bytes != null) _imagenes[ruta] = bytes;
    return bytes;
  }

  @override
  Future<void> guardar(String ruta, Uint8List bytes) async {
    _quitar(ruta);
    if (_cerrada || bytes.length > tope) return;
    _imagenes[ruta] = bytes;
    _peso += bytes.length;
    while (_peso > tope) {
      _quitar(_imagenes.keys.first);
    }
  }

  @override
  Future<void> borrar(String ruta) async => _quitar(ruta);

  @override
  Future<List<String>> rutasEn(String carpeta) async => [
    for (final r in _imagenes.keys)
      if (p.url.dirname(r) == carpeta) r,
  ];

  @override
  Future<void> cerrar() async {
    _cerrada = true;
    _imagenes.clear();
    _peso = 0;
  }

  void _quitar(String ruta) => _peso -= _imagenes.remove(ruta)?.length ?? 0;
}

// La de Android: una subcarpeta propia dentro de la carpeta base.
class CacheEnDisco implements CacheImagenes {
  CacheEnDisco(Directory base) : carpeta = _carpetaEn(base);

  static const _sinUsar = Duration(days: 30);

  static Directory _carpetaEn(Directory base) =>
      Directory(p.join(base.path, 'adjuntos_nube'));

  final Directory carpeta;
  bool _cerrada = false;

  File _archivo(String ruta) =>
      File(p.joinAll([carpeta.path, ...ruta.split('/')]));

  @override
  Future<Uint8List?> leer(String ruta) async {
    try {
      final f = _archivo(ruta);
      return await f.exists() ? await f.readAsBytes() : null;
    } on FileSystemException {
      return null;
    }
  }

  // Escribe con otro nombre y renombra: nunca queda una imagen a medias.
  @override
  Future<void> guardar(String ruta, Uint8List bytes) async {
    if (_cerrada) return;
    try {
      final destino = _archivo(ruta);
      await destino.parent.create(recursive: true);
      final parcial = File('${destino.path}.parcial');
      await parcial.writeAsBytes(bytes, flush: true);
      await parcial.rename(destino.path);
    } on FileSystemException {
      // Sin espacio en el equipo: se volverá a bajar.
    }
    // Se cerró la sesión mientras se escribía.
    if (_cerrada) await borrar(ruta);
  }

  @override
  Future<void> borrar(String ruta) => _borrarSinFallar(_archivo(ruta));

  @override
  Future<List<String>> rutasEn(String carpeta) async {
    try {
      final dir = Directory(
        p.joinAll([this.carpeta.path, ...carpeta.split('/')]),
      );
      if (!await dir.exists()) return const [];
      return [
        await for (final f in dir.list())
          if (f is File) '$carpeta/${p.basename(f.path)}',
      ];
    } on FileSystemException {
      return const [];
    }
  }

  @override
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
    try {
      await f.delete(recursive: true);
    } on FileSystemException {
      // Ya no estaba.
    }
  }
}
