import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<QueryExecutor> abrirConexion() async {
  final carpeta = await getApplicationDocumentsDirectory();
  final archivo = File(p.join(carpeta.path, 'agendacheck.sqlite'));
  return NativeDatabase.createInBackground(archivo);
}
