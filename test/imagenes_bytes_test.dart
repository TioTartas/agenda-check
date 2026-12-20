import 'dart:typed_data';

import 'package:agenda_check/datos/cache_imagenes.dart';
import 'package:agenda_check/datos/formato_imagen.dart';
import 'package:agenda_check/widgets/imagen_adjunta.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _b(List<int> inicio, [String texto = '']) =>
    Uint8List.fromList([...inicio, ...texto.codeUnits]);

void main() {
  group('formato', () {
    final jpg = _b([0xFF, 0xD8, 0xFF, 0xE0]);
    final heic = _b([0, 0, 0, 24], 'ftypheic');

    test('reconoce JPG, PNG y WebP por su contenido', () {
      expect(formatoImagen(jpg)?.tipo, 'image/jpeg');
      expect(formatoImagen(_b([0x89, 0x50, 0x4E, 0x47]))?.tipo, 'image/png');
      expect(formatoImagen(_b([], 'RIFF1234WEBP'))?.tipo, 'image/webp');
    });

    test('rechaza lo demás con su motivo', () {
      expect(motivoImagenNoAdmitida(jpg), isNull);
      expect(motivoImagenNoAdmitida(heic), contains('HEIC'));
      for (final otra in [
        _b([], 'GIF89a'),
        _b([0, 0, 0, 24], 'ftypmp42'),
        Uint8List(0),
      ]) {
        expect(motivoImagenNoAdmitida(otra), contains('JPG, PNG o WebP'));
      }
      final limite = Uint8List(pesoMaximoImagen)..setAll(0, jpg);
      expect(motivoImagenNoAdmitida(limite), isNull);
      final pasada = Uint8List(pesoMaximoImagen + 1)..setAll(0, jpg);
      expect(motivoImagenNoAdmitida(pasada), contains('5 MB'));
    });

    test('revisarImagenes conserva las buenas y cuenta las demás', () {
      expect(revisarImagenes([]).aviso, isNull);
      expect(revisarImagenes([heic]).aviso, startsWith('Las fotos HEIC'));
      final r = revisarImagenes([heic, jpg, heic]);
      expect(r.buenas, [jpg]);
      expect(r.aviso, startsWith('No se agregaron 2 de 3 imágenes.'));
    });

    test('los nombres nuevos no se repiten', () {
      final nombres = {for (var i = 0; i < 100; i++) nombreImagenNueva('png')};
      expect(nombres, hasLength(100));
      expect(nombres.first, matches(r'^adj_\d+_[0-9a-z]+\.png$'));
    });
  });

  group('CacheEnMemoria', () {
    test('al pasar del tope sale la que lleva más tiempo sin verse', () async {
      final c = CacheEnMemoria(tope: 10);
      await c.guardar('5/7/a', Uint8List(4));
      await c.guardar('5/7/b', Uint8List(4));
      await c.leer('5/7/a');
      await c.guardar('5/7/c', Uint8List(4));
      expect(await c.leer('5/7/b'), isNull);
      expect(await c.leer('5/7/a'), hasLength(4));
      expect(await c.leer('5/7/c'), hasLength(4));
    });

    test(
      'reemplazar no cuenta doble y algo enorme no vacía lo demás',
      () async {
        final c = CacheEnMemoria(tope: 10);
        await c.guardar('a', Uint8List(4));
        for (var i = 0; i < 5; i++) {
          await c.guardar('b', Uint8List(6));
        }
        await c.guardar('enorme', Uint8List(11));
        expect(await c.leer('a'), isNotNull);
        expect(await c.leer('b'), isNotNull);
        expect(await c.leer('enorme'), isNull);
      },
    );

    test('rutasEn solo da las de esa carpeta', () async {
      final c = CacheEnMemoria();
      await c.guardar('5/logo_1.png', Uint8List(1));
      await c.guardar('5/7/a.jpg', Uint8List(1));
      expect(await c.rutasEn('5'), ['5/logo_1.png']);
    });

    test('cerrar la vacía y ya no guarda', () async {
      final c = CacheEnMemoria();
      await c.guardar('a', Uint8List(1));
      await c.cerrar();
      expect(await c.leer('a'), isNull);
      await c.guardar('a', Uint8List(1));
      expect(await c.leer('a'), isNull);
    });
  });

  test('FuenteImagen lee una vez, y otra si falló', () async {
    var n = 0;
    final f = FuenteImagen(() async {
      if (++n == 1) throw StateError('x');
      return Uint8List(3);
    });
    await expectLater(f.leer(), throwsStateError);
    expect(f.bytes, isNull);
    await f.leer();
    await f.leer();
    expect(n, 2);
    expect(f.bytes, hasLength(3));
  });
}
