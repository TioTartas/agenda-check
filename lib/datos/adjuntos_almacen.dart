import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:path/path.dart' as p;

import 'formato_imagen.dart';

// Guarda las imágenes adjuntas a las citas en la subcarpeta adjuntos/ de una
// carpeta base. En la base de datos solo se anota el nombre del archivo.
class AdjuntosAlmacen {
  AdjuntosAlmacen(this.base);

  // Carpeta donde vive adjuntos/ (en la app: la de documentos).
  final Directory base;

  Directory get carpeta => Directory(p.join(base.path, 'adjuntos'));

  // Guarda la imagen con un nombre único y devuelve ese nombre. Siempre termina
  // en .jpg, sea cual sea el formato: nadie se guía por él.
  Future<String> guardar(Uint8List bytes) async {
    await carpeta.create(recursive: true);
    final nombre = nombreImagenNueva('jpg');
    await archivo(nombre).writeAsBytes(bytes);
    return nombre;
  }

  File archivo(String nombre) => File(p.join(carpeta.path, nombre));

  // Borra un archivo; no falla si ya no existe.
  Future<void> borrar(String nombre) async {
    try {
      await archivo(nombre).delete();
    } on PathNotFoundException {
      // Ya no estaba.
    }
  }

  // Nombres de los archivos que hay en adjuntos/ (vacío si no existe).
  Future<List<String>> nombres() async {
    if (!await carpeta.exists()) return const [];
    return [
      await for (final f in carpeta.list())
        if (f is File) p.basename(f.path),
    ];
  }

  // Borra todos los archivos de adjuntos/.
  Future<void> vaciar() async {
    if (await carpeta.exists()) {
      await carpeta.delete(recursive: true);
    }
  }
}

// Almacén que usa la app. main.dart lo apunta a la carpeta de documentos; las
// pruebas lo sustituyen por una carpeta temporal. Mientras no se configure usa
// una carpeta temporal del sistema para no fallar.
AdjuntosAlmacen almacenAdjuntos = AdjuntosAlmacen(
  Directory(p.join(Directory.systemTemp.path, 'agenda_check_sin_configurar')),
);

// Función que abre la galería y devuelve los bytes de las imágenes
// elegidas (como máximo [maximo]). Se inyecta en las pantallas para poder
// simularla en pruebas.
typedef ElegirImagenes = Future<List<Uint8List>> Function(int maximo);

const ladoMaximoImagen = 1600.0;
const calidadImagen = 80;

void _usarPhotoPicker() {
  final plataforma = ImagePickerPlatform.instance;
  if (plataforma is ImagePickerAndroid) {
    plataforma.useAndroidPhotoPicker = true;
  }
}

// Una sola imagen de la galería (para el logo), reducida igual que las demás.
// Se usa pickImage porque pickMultiImage exige un límite de al menos 2. El
// parámetro [maximo] solo existe para cumplir el tipo [ElegirImagenes].
Future<List<Uint8List>> elegirUnaImagenDeGaleria(int maximo) async {
  if (maximo <= 0) return const [];
  _usarPhotoPicker();
  final x = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: ladoMaximoImagen,
    maxHeight: ladoMaximoImagen,
    imageQuality: calidadImagen,
    requestFullMetadata: false,
  );
  return x == null ? const [] : [await x.readAsBytes()];
}

// Implementación real: galería del sistema (Photo Picker en Android), con las
// imágenes reducidas a 1600 px y JPEG calidad 80. En el navegador, una que este
// no sepa abrir (HEIC en Chrome) llega tal cual: ver revisarImagenes.
Future<List<Uint8List>> elegirImagenesDeGaleria(int maximo) async {
  if (maximo <= 0) return const [];
  _usarPhotoPicker();
  final elegidas = await ImagePicker().pickMultiImage(
    maxWidth: ladoMaximoImagen,
    maxHeight: ladoMaximoImagen,
    imageQuality: calidadImagen,
    limit: maximo,
    requestFullMetadata: false,
  );
  return [for (final x in elegidas.take(maximo)) await x.readAsBytes()];
}
