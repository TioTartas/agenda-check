import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cache_imagenes.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';

// Logo del negocio en Supabase Storage: siempre negocio_id/logo.png. El ajuste
// "logo_version" dice si hay logo y cambia cada vez que se reemplaza; así se
// enteran los demás equipos (Realtime de ajustes) y se sabe si la copia de la
// caché sigue vigente.
class LogoNube implements DatosLogo {
  LogoNube(this._c, this._cache);

  static const _clave = 'logo_version';
  static const _tiempo = Duration(seconds: 60);

  final ContextoNube _c;
  final CacheImagenes _cache;

  StorageFileApi get _almacen => _c.cliente.storage.from('logos');
  String get _ruta => '${_c.negocioId}/logo.png';
  String _rutaCache(String version) => '${_c.negocioId}/logo_$version.png';

  // Primero la copia del equipo (sin esperar a la red) y luego lo que diga el
  // servidor.
  @override
  Stream<Uint8List?> verLogoNegocio() => Stream.multi((oyente) {
    var llego = false;
    final vivo = _c.avisos
        .ver('logo', {'ajustes'}, leerLogoNegocio)
        .listen(
          (bytes) {
            llego = true;
            oyente.add(bytes);
          },
          onError: oyente.addError,
          onDone: oyente.close,
        );
    oyente.onCancel = vivo.cancel;
    unawaited(
      _ultimaCopia().then((bytes) {
        if (bytes != null && !llego && !oyente.isClosed) oyente.add(bytes);
      }),
    );
  }, isBroadcast: true);

  @override
  Future<Uint8List?> leerLogoNegocio() async {
    final fila = await _c.proteger(
      () => _c.cliente
          .from('ajustes')
          .select('valor')
          .eq('negocio_id', _c.negocioId)
          .eq('clave', _clave)
          .maybeSingle(),
    );
    final version = fila?['valor'] as String?;
    if (version == null) {
      await _quitarCopias();
      return null;
    }
    try {
      final copia = _cache.archivo(_rutaCache(version));
      if (!kIsWeb && await copia.exists()) return await copia.readAsBytes();
    } on FileSystemException {
      // Se baja otra vez.
    }
    final Uint8List bytes;
    try {
      // cacheNonce: que ningún intermediario entregue el logo anterior.
      bytes = await _almacen
          .download(_ruta, cacheNonce: version)
          .timeout(_tiempo);
    } on StorageException catch (e) {
      // Al bajar, Storage contesta 400 y el 404 viene dentro del texto.
      if (e.statusCode == '404' || e.message.contains('"404"')) return null;
      throw traducirErrorDatos(e);
    } catch (e) {
      throw traducirErrorDatos(e);
    }
    await _guardarCopia(version, bytes);
    return bytes;
  }

  @override
  Future<void> guardarLogoNegocio(Uint8List png) => _c.escribir(
    {'ajustes'},
    () async {
      // Primero el archivo: quien vea la versión nueva ya puede bajarlo.
      await _almacen.uploadBinary(
        _ruta,
        png,
        fileOptions: const FileOptions(contentType: 'image/png', upsert: true),
      );
      final version = '${DateTime.now().microsecondsSinceEpoch}';
      await _c.cliente.from('ajustes').upsert({
        'negocio_id': _c.negocioId,
        'clave': _clave,
        'valor': version,
      }, onConflict: 'negocio_id,clave');
      await _guardarCopia(version, png);
    },
    tiempo: _tiempo,
  );

  // Sin la versión ya no hay logo; si el archivo no se puede borrar, el
  // siguiente logo lo reemplaza.
  @override
  Future<void> quitarLogoNegocio() async {
    await _c.escribir({'ajustes'}, () async {
      await _c.cliente
          .from('ajustes')
          .delete()
          .eq('negocio_id', _c.negocioId)
          .eq('clave', _clave);
    });
    try {
      await _almacen.remove([_ruta]).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<List<File>> _copias() async {
    if (kIsWeb) return const [];
    final carpeta = _cache.archivo(_ruta).parent;
    if (!await carpeta.exists()) return const [];
    return [
      await for (final f in carpeta.list())
        if (f is File &&
            p.basename(f.path).startsWith('logo_') &&
            f.path.endsWith('.png'))
          f,
    ];
  }

  Future<Uint8List?> _ultimaCopia() async {
    try {
      final copias = await _copias();
      return copias.isEmpty ? null : await copias.last.readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  // Deja solo la copia de [version].
  Future<void> _guardarCopia(String version, Uint8List bytes) async {
    try {
      await _quitarCopias();
      await _cache.guardar(_rutaCache(version), bytes);
    } on FileSystemException {
      // Sin espacio: se volverá a bajar.
    }
  }

  Future<void> _quitarCopias() async {
    try {
      for (final f in await _copias()) {
        await f.delete();
      }
    } on FileSystemException {
      // Se intentará en la siguiente lectura.
    }
  }
}
