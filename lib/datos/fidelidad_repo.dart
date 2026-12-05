import 'dart:math';

import 'package:drift/drift.dart';

import 'base_de_datos.dart';
import 'tablas.dart';

// Un servicio y cuántas veces lo ha tomado la clienta.
class ServicioFrecuente {
  final Servicio servicio;
  final int veces;

  const ServicioFrecuente({required this.servicio, required this.veces});
}

// Resumen del programa de fidelidad de una clienta.
class ResumenFidelidad {
  final int visitas; // desde el último reinicio
  final DateTime? ultimaVisita; // de todo el historial
  final DateTime? contandoDesde; // null = nunca reiniciado
  final List<ServicioFrecuente> favoritos; // hasta 3, de todo el historial
  final Promocion? promocion; // promoción a la que está suscrita
  final int premiosPendientes;

  const ResumenFidelidad({
    required this.visitas,
    required this.ultimaVisita,
    required this.contandoDesde,
    required this.favoritos,
    this.promocion,
    this.premiosPendientes = 0,
  });

  // Visitas necesarias de su promoción (null si no tiene).
  int? get meta => promocion?.visitasNecesarias;

  // Visitas que faltan para el premio (null si no tiene promoción).
  int? get faltan => meta == null ? null : max(meta! - visitas, 0);
}

// Calcula el resumen a partir de las citas. Solo cuentan las completadas;
// las citas de [citasReclamo] (donde se usó un premio) no suman visitas.
ResumenFidelidad calcularFidelidad({
  required List<({Cita cita, Servicio servicio})> citas,
  DateTime? contandoDesde,
  Set<int> citasReclamo = const {},
  Promocion? promocion,
  int premiosPendientes = 0,
}) {
  final completadas = citas
      .where((c) => c.cita.estado == EstadoCita.completada)
      .toList();

  final visitas = completadas
      .where(
        (c) =>
            !citasReclamo.contains(c.cita.id) &&
            (contandoDesde == null || !c.cita.inicio.isBefore(contandoDesde)),
      )
      .length;

  DateTime? ultima;
  final porServicio = <int, ({Servicio servicio, int veces})>{};
  for (final c in completadas) {
    if (ultima == null || c.cita.inicio.isAfter(ultima)) ultima = c.cita.inicio;
    final previo = porServicio[c.servicio.id];
    porServicio[c.servicio.id] = (
      servicio: c.servicio,
      veces: (previo?.veces ?? 0) + 1,
    );
  }

  final favoritos =
      porServicio.values
          .map((e) => ServicioFrecuente(servicio: e.servicio, veces: e.veces))
          .toList()
        ..sort((a, b) {
          final porVeces = b.veces.compareTo(a.veces);
          return porVeces != 0
              ? porVeces
              : a.servicio.nombre.compareTo(b.servicio.nombre);
        });

  return ResumenFidelidad(
    visitas: visitas,
    ultimaVisita: ultima,
    contandoDesde: contandoDesde,
    favoritos: favoritos.take(3).toList(),
    promocion: promocion,
    premiosPendientes: premiosPendientes,
  );
}

// Regla única de "visita que cuenta" (SQL; alias c = clientas, t = citas):
// completada, dentro del ciclo actual y que no sea cita donde se reclamó un premio.
const _condicionVisita =
    "t.estado = 'completada' "
    'AND (c.fidelidad_desde IS NULL OR t.inicio >= c.fidelidad_desde) '
    'AND t.id NOT IN (SELECT cita_reclamo_id FROM premios '
    'WHERE cita_reclamo_id IS NOT NULL)';

// Cuántas visitas cuentan hoy para el ciclo actual de la clienta.
Future<int> contarVisitas(BaseDeDatos bd, int clientaId) async {
  final fila = await bd
      .customSelect(
        'SELECT COUNT(t.id) AS n FROM clientas c '
        'JOIN citas t ON t.clienta_id = c.id '
        'WHERE c.id = ? AND $_condicionVisita',
        variables: [Variable.withInt(clientaId)],
        readsFrom: {bd.clientas, bd.citas, bd.premios},
      )
      .getSingle();
  return fila.read<int>('n');
}

// Resumen de fidelidad de una clienta; se actualiza con citas, clienta,
// servicios, promociones y premios.
Stream<ResumenFidelidad> verFidelidad(BaseDeDatos bd, int clientaId) {
  final aviso = bd.customSelect(
    'SELECT 1 AS x',
    readsFrom: {
      bd.clientas,
      bd.citas,
      bd.servicios,
      bd.promociones,
      bd.premios,
    },
  );
  return aviso.watch().asyncMap((_) => _leerFidelidad(bd, clientaId));
}

Future<ResumenFidelidad> _leerFidelidad(BaseDeDatos bd, int clientaId) async {
  final clienta = await (bd.select(
    bd.clientas,
  )..where((t) => t.id.equals(clientaId))).getSingleOrNull();
  final filas =
      await (bd.select(bd.citas).join([
              innerJoin(
                bd.servicios,
                bd.servicios.id.equalsExp(bd.citas.servicioId),
              ),
            ])
            ..where(bd.citas.clientaId.equals(clientaId)))
          .get();
  final citas = [
    for (final f in filas)
      (cita: f.readTable(bd.citas), servicio: f.readTable(bd.servicios)),
  ];
  final premios = await (bd.select(
    bd.premios,
  )..where((t) => t.clientaId.equals(clientaId))).get();
  Promocion? promo;
  final promoId = clienta?.promocionId;
  if (promoId != null) {
    promo = await (bd.select(
      bd.promociones,
    )..where((t) => t.id.equals(promoId))).getSingleOrNull();
  }
  return calcularFidelidad(
    citas: citas,
    contandoDesde: clienta?.fidelidadDesde,
    citasReclamo: {
      for (final p in premios)
        if (p.citaReclamoId != null) p.citaReclamoId!,
    },
    promocion: promo,
    premiosPendientes: premios.where((p) => p.reclamadoEl == null).length,
  );
}

// Visitas actuales y meta por clienta (clientaId -> visitas y meta).
// Aparecen las que tienen visitas o promoción; meta es null sin promoción.
Stream<Map<int, ({int visitas, int? meta})>> verVisitasPorClienta(
  BaseDeDatos bd,
) {
  final consulta = bd.customSelect(
    'SELECT c.id AS clienta_id, COUNT(t.id) AS visitas, '
    'p.visitas_necesarias AS meta '
    'FROM clientas c '
    'LEFT JOIN promociones p ON p.id = c.promocion_id '
    'LEFT JOIN citas t ON t.clienta_id = c.id AND $_condicionVisita '
    'GROUP BY c.id '
    'HAVING COUNT(t.id) > 0 OR p.id IS NOT NULL',
    readsFrom: {bd.clientas, bd.citas, bd.promociones, bd.premios},
  );
  return consulta.watch().map(
    (filas) => {
      for (final f in filas)
        f.read<int>('clienta_id'): (
          visitas: f.read<int>('visitas'),
          meta: f.readNullable<int>('meta'),
        ),
    },
  );
}

// Reinicia el contador de visitas de una clienta (el historial se conserva).
Future<void> reiniciarContador(
  BaseDeDatos bd,
  int clientaId, {
  DateTime? ahora,
}) async {
  final filas =
      await (bd.update(
        bd.clientas,
      )..where((t) => t.id.equals(clientaId))).write(
        ClientasCompanion(fidelidadDesde: Value(ahora ?? DateTime.now())),
      );
  if (filas == 0) throw ArgumentError('La clienta no existe.');
}
