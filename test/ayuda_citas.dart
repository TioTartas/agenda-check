import 'package:drift/drift.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/tablas.dart';

// Inserta una cita directo en la base (sin validar disponibilidad) con un
// servicio, como hacía la tabla antes de permitir varios por cita. La duración
// y el precio de la fila de cita_servicios salen del catálogo (si el servicio
// no existe, la duración es fin - inicio).
Future<int> insertarCitaDirecta(
  BaseDeDatos bd, {
  int? clienteId,
  String? invitadoNombre,
  required int servicioId,
  required DateTime inicio,
  required DateTime fin,
  Value<EstadoCita> estado = const Value.absent(),
  Value<String?> notas = const Value.absent(),
}) async {
  final citaId = await bd
      .into(bd.citas)
      .insert(
        CitasCompanion.insert(
          clienteId: Value(clienteId),
          invitadoNombre: Value(invitadoNombre),
          inicio: inicio,
          fin: fin,
          estado: estado,
          notas: notas,
        ),
      );
  final servicio = await (bd.select(
    bd.servicios,
  )..where((t) => t.id.equals(servicioId))).getSingleOrNull();
  await bd
      .into(bd.citaServicios)
      .insert(
        CitaServiciosCompanion.insert(
          citaId: citaId,
          servicioId: servicioId,
          orden: 0,
          duracionMinutos:
              servicio?.duracionMinutos ?? fin.difference(inicio).inMinutes,
          precio: Value(servicio?.precio),
        ),
      );
  return citaId;
}
