import 'package:drift/drift.dart';

import 'base_de_datos.dart';

// Servicios activos ordenados por nombre, con aviso de cambios.
Stream<List<Servicio>> verServiciosActivos(BaseDeDatos bd) {
  final consulta = bd.select(bd.servicios)
    ..where((t) => t.activo.equals(true))
    ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);
  return consulta.watch();
}

// Lectura puntual de los servicios activos, ordenados por nombre.
Future<List<Servicio>> leerServiciosActivos(BaseDeDatos bd) {
  final consulta = bd.select(bd.servicios)
    ..where((t) => t.activo.equals(true))
    ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);
  return consulta.get();
}

// Crea un servicio (activo) y devuelve su id.
Future<int> crearServicio(
  BaseDeDatos bd, {
  required String nombre,
  required int duracionMinutos,
  double? precio,
}) {
  return bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(
          nombre: nombre,
          duracionMinutos: duracionMinutos,
          precio: Value(precio),
        ),
      );
}

// Actualiza nombre, duración y precio (el precio nulo se escribe: lo quita).
Future<void> editarServicio(
  BaseDeDatos bd,
  int id, {
  required String nombre,
  required int duracionMinutos,
  double? precio,
}) async {
  await (bd.update(bd.servicios)..where((t) => t.id.equals(id))).write(
    ServiciosCompanion(
      nombre: Value(nombre),
      duracionMinutos: Value(duracionMinutos),
      precio: Value(precio),
    ),
  );
}

// Quita el servicio de la lista (las citas anteriores lo siguen mostrando).
Future<void> desactivarServicio(BaseDeDatos bd, int id) async {
  await (bd.update(bd.servicios)..where((t) => t.id.equals(id))).write(
    const ServiciosCompanion(activo: Value(false)),
  );
}
