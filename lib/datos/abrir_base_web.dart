import 'package:drift/drift.dart';

// En web no hay base local: si algo la usa, falla de forma visible.
Future<QueryExecutor> abrirConexion() async => LazyDatabase(
  () => throw UnsupportedError('La base local no existe en la web'),
);
