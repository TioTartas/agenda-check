import 'package:drift/drift.dart';

import 'base_de_datos.dart';

// Clientes ordenados por nombre, con aviso de cambios.
Stream<List<Cliente>> verClientes(BaseDeDatos bd) {
  final consulta = bd.select(bd.clientes)
    ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);
  return consulta.watch();
}

// Lectura puntual de los clientes, ordenados por nombre.
Future<List<Cliente>> leerClientes(BaseDeDatos bd) {
  final consulta = bd.select(bd.clientes)
    ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);
  return consulta.get();
}

// Un cliente por id (null si no existe).
Future<Cliente?> leerCliente(BaseDeDatos bd, int id) {
  return (bd.select(
    bd.clientes,
  )..where((t) => t.id.equals(id))).getSingleOrNull();
}

// Crea un cliente y devuelve su id.
Future<int> crearCliente(
  BaseDeDatos bd, {
  required String nombre,
  String? telefono,
  DateTime? cumpleanos,
  String? notas,
}) {
  return bd
      .into(bd.clientes)
      .insert(
        ClientesCompanion.insert(
          nombre: nombre,
          telefono: Value(telefono),
          cumpleanos: Value(cumpleanos),
          notas: Value(notas),
        ),
      );
}

// Actualiza los datos del cliente. Los valores nulos se escriben (borran el
// campo); no se tocan la fidelidad ni la promoción.
Future<void> editarCliente(
  BaseDeDatos bd,
  int id, {
  required String nombre,
  String? telefono,
  DateTime? cumpleanos,
  String? notas,
}) async {
  await (bd.update(bd.clientes)..where((t) => t.id.equals(id))).write(
    ClientesCompanion(
      nombre: Value(nombre),
      telefono: Value(telefono),
      cumpleanos: Value(cumpleanos),
      notas: Value(notas),
    ),
  );
}
