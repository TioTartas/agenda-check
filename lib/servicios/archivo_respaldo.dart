import 'dart:convert';

import 'package:file_picker/file_picker.dart';

// Abre el selector de archivos y devuelve el texto del respaldo JSON elegido
// (null si se cancela). Se sustituye en pruebas.
typedef ElegirRespaldo = Future<String?> Function();

Future<String?> elegirArchivoDeRespaldo() async {
  final elegidos = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (elegidos.isEmpty) return null;
  final bytes = await elegidos.first.readAsBytes();
  return utf8.decode(bytes);
}
