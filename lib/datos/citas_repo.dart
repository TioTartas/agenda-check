import 'package:drift/drift.dart';

import 'adjuntos_repo.dart';
import 'base_de_datos.dart';
import 'disponibilidad_repo.dart';
import 'promociones_repo.dart';
import 'tablas.dart';

// Un servicio de una cita: el nombre sale del catálogo; la duración y el
// precio son los de cuando se creó la cita.
class ServicioDeCita {
  final int servicioId;
  final String nombre;
  final int duracionMinutos;
  final double? precio;

  const ServicioDeCita({
    required this.servicioId,
    required this.nombre,
    required this.duracionMinutos,
    this.precio,
  });
}

// Una cita junto con su cliente y sus servicios (en el orden en que se
// marcaron; siempre hay al menos uno).
class CitaDetalle {
  final Cita cita;
  // Nulo en las citas de invitado.
  final Cliente? cliente;
  final List<ServicioDeCita> servicios;

  const CitaDetalle({
    required this.cita,
    required this.cliente,
    required this.servicios,
  });

  List<String> get nombresServicios => [for (final s in servicios) s.nombre];

  bool get esInvitado => cita.clienteId == null;

  // Nombre del cliente o, en una cita de invitado, su nombre temporal.
  String get nombre => cliente?.nombre ?? cita.invitadoNombre ?? '';
}

// Crea una cita con uno o más servicios (en el orden dado, sin repetidos). El
// fin se calcula con la suma de sus duraciones. Falla si la hora no está
// disponible. Devuelve el id.
// [adjuntos] son nombres de archivos YA copiados al almacén (máximo 5); si la
// creación falla, quien llama debe borrarlos (ver borrarArchivos).
Future<int> crearCita(
  BaseDeDatos bd, {
  int? clienteId,
  String? invitadoNombre,
  required List<int> servicioIds,
  required DateTime inicio,
  String? notas,
  DateTime? ahora,
  List<String> adjuntos = const [],
}) async {
  if ((clienteId == null) == (invitadoNombre == null)) {
    throw ArgumentError(
      'La cita lleva un cliente o un invitado, pero no ambos ni ninguno.',
    );
  }
  final nombreInvitado = invitadoNombre?.trim();
  if (nombreInvitado != null && nombreInvitado.isEmpty) {
    throw ArgumentError('Escribe el nombre del invitado.');
  }
  if (servicioIds.isEmpty) {
    throw ArgumentError('Elige al menos un servicio.');
  }
  if (servicioIds.toSet().length != servicioIds.length) {
    throw ArgumentError('Un servicio no puede repetirse en la cita.');
  }
  if (adjuntos.length > maxAdjuntosPorCita) {
    throw ArgumentError('Máximo $maxAdjuntosPorCita imágenes por cita.');
  }
  return bd.transaction(() async {
    final encontrados = await (bd.select(
      bd.servicios,
    )..where((t) => t.id.isIn(servicioIds))).get();
    final porId = {for (final s in encontrados) s.id: s};
    if (porId.length != servicioIds.length) {
      throw ArgumentError('El servicio no existe.');
    }
    final servicios = [for (final id in servicioIds) porId[id]!];
    final dur = servicios.fold<int>(0, (a, s) => a + s.duracionMinutos);
    final libres = await horasDisponibles(
      bd,
      fecha: inicio,
      duracionMinutos: dur,
      ahora: ahora,
    );
    if (!libres.contains(inicio)) {
      throw ArgumentError('Esa hora ya no está disponible.');
    }
    final citaId = await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: Value(clienteId),
            invitadoNombre: Value(nombreInvitado),
            inicio: inicio,
            fin: inicio.add(Duration(minutes: dur)),
            notas: Value(_limpiar(notas)),
          ),
        );
    await agregarServiciosACita(bd, citaId, servicios);
    await insertarAdjuntos(bd, citaId, adjuntos, ahora: ahora);
    return citaId;
  });
}

// Guarda los servicios de una cita (orden = posición en la lista) con la
// duración y el precio actuales del catálogo.
Future<void> agregarServiciosACita(
  BaseDeDatos bd,
  int citaId,
  List<Servicio> servicios,
) async {
  for (final (i, s) in servicios.indexed) {
    await bd
        .into(bd.citaServicios)
        .insert(
          CitaServiciosCompanion.insert(
            citaId: citaId,
            servicioId: s.id,
            orden: i,
            duracionMinutos: s.duracionMinutos,
            precio: Value(s.precio),
          ),
        );
  }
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
    final clienteId = cita.clienteId;
    if (clienteId == null && usarPremio) {
      throw ArgumentError('Las citas de invitado no tienen premios.');
    }
    if (cita.estado == EstadoCita.cancelada) {
      throw ArgumentError('La cita está cancelada.');
    }
    if (cita.estado == estado) return null;
    if (cita.inicio.isAfter(ahora ?? DateTime.now())) {
      throw ArgumentError('La cita todavía no empieza.');
    }

    // Una cita de invitado nunca da ni reclama premios: no hay nada que deshacer.
    if (clienteId != null &&
        estado == EstadoCita.noAsistio &&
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
                        t.clienteId.equals(ganado.clienteId) &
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
          bd.clientes,
        )..where((t) => t.id.equals(clienteId))).write(
          ClientesCompanion(fidelidadDesde: Value(ganado.cicloDesdeAnterior)),
        );
      }
    }

    Premio? pendiente;
    if (estado == EstadoCita.completada && usarPremio) {
      pendiente =
          await (bd.select(bd.premios)
                ..where(
                  (t) =>
                      t.clienteId.equals(clienteId!) & t.reclamadoEl.isNull(),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.ganadoEl),
                  (t) => OrderingTerm.asc(t.id),
                ])
                ..limit(1))
              .getSingleOrNull();
      if (pendiente == null) {
        throw ArgumentError('El cliente no tiene premios pendientes.');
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
    if (clienteId == null) return null;
    final creados = await otorgarPremiosPendientes(bd, clienteId);
    return creados.isEmpty ? null : creados.last;
  });
}

// Liga una cita de invitado YA completada a un cliente: solo cambia esa fila
// (por id, nunca por nombre) y la cita pasa a contar como visita del cliente.
// Devuelve el premio ganado por esta acción (o null), como [marcarEstado].
Future<Premio?> ligarCitaInvitado(BaseDeDatos bd, int citaId, int clienteId) {
  return bd.transaction(() async {
    final cita = await _leerFila(bd, citaId);
    if (cita.clienteId != null) {
      throw ArgumentError('La cita ya tiene cliente.');
    }
    if (cita.estado != EstadoCita.completada) {
      throw ArgumentError('Solo se pueden ligar citas completadas.');
    }
    final cliente = await (bd.select(
      bd.clientes,
    )..where((t) => t.id.equals(clienteId))).getSingleOrNull();
    if (cliente == null) throw ArgumentError('El cliente no existe.');
    await (bd.update(bd.citas)..where((t) => t.id.equals(citaId))).write(
      CitasCompanion(
        clienteId: Value(clienteId),
        invitadoNombre: const Value(null),
      ),
    );
    final creados = await otorgarPremiosPendientes(bd, clienteId);
    return creados.isEmpty ? null : creados.last;
  });
}

// Citas (todos los estados) con inicio en [desde, hasta), ordenadas por inicio.
Stream<List<CitaDetalle>> verCitasEntre(
  BaseDeDatos bd,
  DateTime desde,
  DateTime hasta,
) {
  final consulta = consultaDetalle(bd)
    ..where(
      bd.citas.inicio.isBiggerOrEqualValue(desde) &
          bd.citas.inicio.isSmallerThanValue(hasta),
    )
    ..orderBy([
      OrderingTerm(expression: bd.citas.inicio),
      ...ordenServiciosDeCita(bd),
    ]);
  return consulta.watch().map((f) => agruparDetalles(bd, f));
}

// Todas las citas de un cliente, la más reciente primero.
Stream<List<CitaDetalle>> verCitasDeCliente(BaseDeDatos bd, int clienteId) {
  final consulta = consultaDetalle(bd)
    ..where(bd.citas.clienteId.equals(clienteId))
    ..orderBy([
      OrderingTerm.desc(bd.citas.inicio),
      ...ordenServiciosDeCita(bd),
    ]);
  return consulta.watch().map((f) => agruparDetalles(bd, f));
}

Future<CitaDetalle?> leerCita(BaseDeDatos bd, int citaId) async {
  final filas =
      await (consultaDetalle(bd)
            ..where(bd.citas.id.equals(citaId))
            ..orderBy(ordenServiciosDeCita(bd)))
          .get();
  return _primerDetalle(bd, filas);
}

Stream<CitaDetalle?> verCita(BaseDeDatos bd, int citaId) {
  final consulta = consultaDetalle(bd)
    ..where(bd.citas.id.equals(citaId))
    ..orderBy(ordenServiciosDeCita(bd));
  return consulta.watch().map((f) => _primerDetalle(bd, f));
}

Future<Cita> _leerFila(BaseDeDatos bd, int citaId) async {
  final cita = await (bd.select(
    bd.citas,
  )..where((t) => t.id.equals(citaId))).getSingleOrNull();
  if (cita == null) throw ArgumentError('La cita no existe.');
  return cita;
}

// Citas con su cliente y sus servicios en una sola consulta (una fila por
// cita y servicio). Quien la use debe terminar el orden con
// [ordenServiciosDeCita] y convertir las filas con [agruparDetalles].
JoinedSelectStatement<HasResultSet, dynamic> consultaDetalle(BaseDeDatos bd) {
  return bd.select(bd.citas).join([
    leftOuterJoin(bd.clientes, bd.clientes.id.equalsExp(bd.citas.clienteId)),
    leftOuterJoin(
      bd.citaServicios,
      bd.citaServicios.citaId.equalsExp(bd.citas.id),
    ),
    leftOuterJoin(
      bd.servicios,
      bd.servicios.id.equalsExp(bd.citaServicios.servicioId),
    ),
  ]);
}

// Criterios finales de orden para que las filas de una misma cita queden
// juntas y en el orden de sus servicios.
List<OrderingTerm> ordenServiciosDeCita(BaseDeDatos bd) => [
  OrderingTerm(expression: bd.citas.id),
  OrderingTerm(expression: bd.citaServicios.orden),
];

// Une las filas de [consultaDetalle] en un detalle por cita, conservando el
// orden en que aparecen las citas.
List<CitaDetalle> agruparDetalles(BaseDeDatos bd, List<TypedResult> filas) {
  final citas = <int, (Cita, Cliente?, List<ServicioDeCita>)>{};
  for (final f in filas) {
    final cita = f.readTable(bd.citas);
    final entrada = citas.putIfAbsent(
      cita.id,
      () => (cita, f.readTableOrNull(bd.clientes), <ServicioDeCita>[]),
    );
    final cs = f.readTableOrNull(bd.citaServicios);
    final s = f.readTableOrNull(bd.servicios);
    if (cs != null && s != null) {
      entrada.$3.add(
        ServicioDeCita(
          servicioId: s.id,
          nombre: s.nombre,
          duracionMinutos: cs.duracionMinutos,
          precio: cs.precio,
        ),
      );
    }
  }
  return [
    for (final e in citas.values)
      CitaDetalle(cita: e.$1, cliente: e.$2, servicios: e.$3),
  ];
}

CitaDetalle? _primerDetalle(BaseDeDatos bd, List<TypedResult> filas) {
  final l = agruparDetalles(bd, filas);
  return l.isEmpty ? null : l.first;
}

String? _limpiar(String? texto) {
  final t = texto?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
