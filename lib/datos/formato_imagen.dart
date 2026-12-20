import 'dart:math';
import 'dart:typed_data';

// Lo que acepta el servidor (espacios "adjuntos" y "logos" de Storage).
const pesoMaximoImagen = 5 * 1024 * 1024;

final _azar = Random();

// Nombre único para una imagen. 0x100000000 y no 1 << 32: en el navegador los
// desplazamientos son de 32 bits y ese da 0.
String nombreImagenNueva(String extension) {
  final marca = DateTime.now().microsecondsSinceEpoch;
  final azar = _azar.nextInt(0x100000000).toRadixString(36);
  return 'adj_${marca}_$azar.$extension';
}

// Formato real según el inicio del archivo (ni el nombre ni el tipo que da el
// navegador son confiables). Null si no es JPG, PNG ni WebP.
({String extension, String tipo})? formatoImagen(Uint8List b) {
  if (b.length > 2 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return (extension: 'jpg', tipo: 'image/jpeg');
  }
  if (b.length > 3 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return (extension: 'png', tipo: 'image/png');
  }
  if (_texto(b, 0, 4) == 'RIFF' && _texto(b, 8, 12) == 'WEBP') {
    return (extension: 'webp', tipo: 'image/webp');
  }
  return null;
}

// Por qué no se puede usar la imagen, o null si está bien.
String? motivoImagenNoAdmitida(Uint8List b) {
  if (formatoImagen(b) == null) {
    return _esHeic(b)
        ? 'Las fotos HEIC de iPhone no se pueden usar aquí. '
              'Guárdala como JPG y elígela otra vez.'
        : 'Solo se pueden usar imágenes JPG, PNG o WebP.';
  }
  if (b.length > pesoMaximoImagen) {
    return 'La imagen pesa más de 5 MB. Elige una más ligera.';
  }
  return null;
}

// Separa las imágenes que sí se pueden usar. [aviso] explica qué pasó con las
// demás; es null si todas sirven.
({List<Uint8List> buenas, String? aviso}) revisarImagenes(
  List<Uint8List> elegidas,
) {
  final buenas = <Uint8List>[];
  String? motivo;
  for (final b in elegidas) {
    final m = motivoImagenNoAdmitida(b);
    if (m == null) {
      buenas.add(b);
    } else {
      motivo ??= m;
    }
  }
  final malas = elegidas.length - buenas.length;
  return (
    buenas: buenas,
    aviso: motivo == null || elegidas.length == 1
        ? motivo
        : 'No se agregaron $malas de ${elegidas.length} imágenes. $motivo',
  );
}

// HEIC y HEIF son contenedores con "ftyp" y una marca propia.
bool _esHeic(Uint8List b) =>
    _texto(b, 4, 8) == 'ftyp' &&
    const {
      'heic',
      'heix',
      'heim',
      'heis',
      'hevc',
      'hevx',
      'mif1',
      'msf1',
    }.contains(_texto(b, 8, 12));

String? _texto(Uint8List b, int desde, int hasta) =>
    b.length < hasta ? null : String.fromCharCodes(b, desde, hasta);
