import 'package:drift/drift.dart';

import 'base_de_datos.dart';
import 'disponibilidad_repo.dart';
import 'promociones_repo.dart';
import 'tablas.dart';

// Una cita junto con su clienta y su servicio.
class CitaDetalle {
  final Cita cita;
  final Clienta clienta;
  final Servicio servicio;

  const CitaDetalle({
    required this.cita,
    required this.clienta,
    required this.servicio,
  });
}

// Crea una cita; el fin se calcula con la duración del servicio.
// Falla si la hora no está disponible. Devuelve el id.
Future<int> crearCita(
  BaseDeDatos bd, {
  required int clientaId,
  required int servicioId,
  required DateTime inicio,
  String? notas,
  DateTime? ahora,
}) {
  return bd.transaction(() async {
    final servicio = await (bd.select(
      bd.servicios,
    )..where((t) => t.id.equals(servicioId))).getSingleOrNull();
    if (servicio == null) throw ArgumentError('El servicio no existe.');
    final dur = servicio.duracionMinutos;
    final libres = await horasDisponibles(
      bd,
      fecha: inicio,
      duracionMinutos: dur,
      ahora: ahora,
    );
    if (!libres.contains(inicio)) {
      throw ArgumentError('Esa hora ya no está disponible.');
    }
    return bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clientaId: clientaId,
            servicioId: servicioId,
            inicio: inicio,
            fin: inicio.add(Duration(minutes: dur)),
            notas: Value(_limpiar(notas)),
          ),
        );
  });
}

// Mueve una cita programada a otra hora, conservando su duración.
Future<void> reprogramarCita(
  BaseDeDatos bd,
  int citaId,
  DateTime nuevoInicio, {
  DateTime? ahora,
}) {
  return bd.transaction(() async {
    final cita = await _leerFila(bd, citaId);
    if (cita.estado != EstadoCita.programada) {
      throw ArgumentError('Solo se pueden reprogramar citas programadas.');
    }
    final duracion = cita.fin.difference(cita.inicio);
    final libres = await horasDisponibles(
      bd,
      fecha: nuevoInicio,
      duracionMinutos: duracion.inMinutes,
      ahora: ahora,
      excluirCitaId: citaId,
    );
    if (!libres.contains(nuevoInicio)) {
      throw ArgumentError('Esa hora ya no está disponible.');
    }
    await (bd.update(bd.citas)..where((t) => t.id.equals(citaId))).write(
      CitasCompanion(
        inicio: Value(nuevoInicio),
        fin: Value(nuevoInicio.add(duracion)),
      ),
    );
  });
}

// Cancela una cita programada.
Future<void> cancelarCita(BaseDeDatos bd, int citaId) {
  return bd.transaction(() async {
    final cita = await _leerFila(bd, citaId);
    if (cita.estado != EstadoCita.programada) {
      throw ArgumentError('Solo se pueden cancelar citas programadas.');
    }
    await (bd.update(bd.citas)..where((t) => t.id.equals(citaId))).write(
      const CitasCompanion(estado: Value(EstadoCita.cancelada)),
    );
  });
}

// Marca una cita como completada o no asistió (también sirve para corregir).
// Solo si la cita ya empezó y no está cancelada.
// Devuelve el premio GANADO por esta acción (o null). Con [usarPremio] la cita
// reclama el premio pendiente más antiguo y no cuenta como visita.
Future<Premio?> marcarEstado(
  BaseDeDatos bd,
  int citaId,
  EstadoCita estado, {
  DateTime? ahora,
  bool usarPremio = false,
}) {
  if (estado != EstadoCita.completada && estado != EstadoCita.noAsistio) {
    throw ArgumentError('Estado no válido: solo completada o no asistió.');
  }
  return bd.transaction(() async {
    final cita = await _leerFila(bd, citaId);
    if (cita.estado == EstadoCita.cancelada) {
      throw ArgumentError('La cita está cancelada.');
    }
    if (cita.estado == estado) return null;
    if (cita.inicio.isAfter(ahora ?? DateTime.now())) {
      throw ArgumentError('La cita todavía no empieza.');
    }

    if (estado == EstadoCita.noAsistio &&
        cita.estado == EstadoCita.completada) {
      // Deshacer lo que esta cita provocó, antes de cambiarla.
      final ganado = await (bd.select(
        bd.premios,
      )..where((t) => t.citaGanadaId.equals(citaId))).getSingleOrNull();
      if (ganado != null && ganado.reclamadoEl != null) {
        throw ArgumentError(
          'Esta cita dio un premio que ya se reclamó; no se puede cambiar.',
        );
      }
      await (bd.update(
        bd.premios,
      )..where((t) => t.citaReclamoId.equals(citaId))).write(
        const PremiosCompanion(
          reclamadoEl: Value(null),
          citaReclamoId: Value(null),
        ),
      );
      if (ganado != null) {
        final masNuevo =
            await (bd.select(bd.premios)
                  ..where(
                    (t) =>
                        t.clientaId.equals(ganado.clientaId) &
                        t.id.equals(ganado.id).not() &
                        (t.ganadoEl.isBiggerThanValue(ganado.ganadoEl) |
                            (t.ganadoEl.equals(ganado.ganadoEl) &
                                t.id.isBiggerThanValue(ganado.id))),
                  )
                  ..limit(1))
                .getSingleOrNull();
        if (masNuevo != null) {
          throw ArgumentError(
            'Esta cita dio un premio y después se ganaron otros; no se puede cambiar.',
          );
        }
        await (bd.delete(
          bd.premios,
        )..where((t) => t.id.equals(ganado.id))).go();
        await (bd.update(
          bd.clientas,
        )..where((t) => t.id.equals(cita.clientaId))).write(
          ClientasCompanion(fidelidadDesde: Value(ganado.cicloDesdeAnterior)),
        );
      }
    }

    Premio? pendiente;
    if (estado == EstadoCita.completada && usarPremio) {
      pendiente =
          await (bd.select(bd.premios)
                ..where(
                  (t) =>
                      t.clientaId.equals(cita.clientaId) &
                      t.reclamadoEl.isNull(),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.ganadoEl),
                  (t) => OrderingTerm.asc(t.id),
                ])
                ..limit(1))
              .getSingleOrNull();
      if (pendiente == null) {
        throw ArgumentError('La clienta no tiene premios pendientes.');
      }
    }

    await (bd.update(bd.citas)..where((t) => t.id.equals(citaId))).write(
      CitasCompanion(estado: Value(estado)),
    );

    if (estado != EstadoCita.completada) return null;
    if (pendiente != null) {
      await (bd.update(
        bd.premios,
      )..where((t) => t.id.equals(pendiente!.id))).write(
        PremiosCompanion(
          reclamadoEl: Value(cita.inicio),
          citaReclamoId: Value(citaId),
        ),
      );
      return null;
    }
    final creados = await otorgarPremiosPendientes(bd, cita.clientaId);
    return creados.isEmpty ? null : creados.last;
  });
}

// Citas (todos los estados) con inicio en [desde, hasta), ordenadas por inicio.
Stream<List<CitaDetalle>> verCitasEntre(
  BaseDeDatos bd,
  DateTime desde,
  DateTime hasta,
) {
  final consulta = _consultaDetalle(bd)
    ..where(
      bd.citas.inicio.isBiggerOrEqualValue(desde) &
          bd.citas.inicio.isSmallerThanValue(hasta),
    )
    ..orderBy([OrderingTerm(expression: bd.citas.inicio)]);
  return consulta.watch().map((f) => f.map((r) => _aDetalle(bd, r)).toList());
}

// Todas las citas de una clienta, la más reciente primero.
Stream<List<CitaDetalle>> verCitasDeClienta(BaseDeDatos bd, int clientaId) {
  final consulta = _consultaDetalle(bd)
    ..where(bd.citas.clientaId.equals(clientaId))
    ..orderBy([OrderingTerm.desc(bd.citas.inicio)]);
  return consulta.watch().map((f) => f.map((r) => _aDetalle(bd, r)).toList());
}

Future<CitaDetalle?> leerCita(BaseDeDatos bd, int citaId) async {
  final fila = await (_consultaDetalle(
    bd,
  )..where(bd.citas.id.equals(citaId))).getSingleOrNull();
  return fila == null ? null : _aDetalle(bd, fila);
}

Stream<CitaDetalle?> verCita(BaseDeDatos bd, int citaId) {
  final consulta = _consultaDetalle(bd)..where(bd.citas.id.equals(citaId));
  return consulta.watchSingleOrNull().map(
    (f) => f == null ? null : _aDetalle(bd, f),
  );
}

Future<Cita> _leerFila(BaseDeDatos bd, int citaId) async {
  final cita = await (bd.select(
    bd.citas,
  )..where((t) => t.id.equals(citaId))).getSingleOrNull();
  if (cita == null) throw ArgumentError('La cita no existe.');
  return cita;
}

JoinedSelectStatement<HasResultSet, dynamic> _consultaDetalle(BaseDeDatos bd) {
  return bd.select(bd.citas).join([
    innerJoin(bd.clientas, bd.clientas.id.equalsExp(bd.citas.clientaId)),
    innerJoin(bd.servicios, bd.servicios.id.equalsExp(bd.citas.servicioId)),
  ]);
}

CitaDetalle _aDetalle(BaseDeDatos bd, TypedResult fila) => CitaDetalle(
  cita: fila.readTable(bd.citas),
  clienta: fila.readTable(bd.clientas),
  servicio: fila.readTable(bd.servicios),
);

String? _limpiar(String? texto) {
  final t = texto?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
