import 'package:drift/drift.dart';

import 'base_de_datos.dart';
import 'tablas.dart';

// "1 servicio gratis" o "30% de descuento".
String descripcionPremio(Promocion p) => switch (p.tipoPremio) {
  TipoPremio.servicioGratis => '1 servicio gratis',
  TipoPremio.descuento => '${p.descuentoPorcentaje}% de descuento',
};

// ---------------------------------------------------------------- Catálogo

// Valida y devuelve el porcentaje a guardar (null si es servicio gratis).
int? _validar(
  String nombre,
  int visitasNecesarias,
  TipoPremio tipoPremio,
  int? descuentoPorcentaje,
) {
  if (nombre.trim().isEmpty) {
    throw ArgumentError('El nombre de la promoción no puede estar vacío.');
  }
  if (visitasNecesarias < 1) {
    throw ArgumentError('Las visitas necesarias deben ser al menos 1.');
  }
  if (tipoPremio == TipoPremio.servicioGratis) return null;
  if (descuentoPorcentaje == null ||
      descuentoPorcentaje < 1 ||
      descuentoPorcentaje > 100) {
    throw ArgumentError('El descuento debe estar entre 1% y 100%.');
  }
  return descuentoPorcentaje;
}

// Crea una promoción activa. Devuelve el id.
Future<int> crearPromocion(
  BaseDeDatos bd, {
  required String nombre,
  required int visitasNecesarias,
  required TipoPremio tipoPremio,
  int? descuentoPorcentaje,
}) {
  final pct = _validar(
    nombre,
    visitasNecesarias,
    tipoPremio,
    descuentoPorcentaje,
  );
  return bd
      .into(bd.promociones)
      .insert(
        PromocionesCompanion.insert(
          nombre: nombre.trim(),
          visitasNecesarias: visitasNecesarias,
          tipoPremio: tipoPremio,
          descuentoPorcentaje: Value(pct),
        ),
      );
}

// Edita una promoción; aplica a todas sus clientas.
Future<void> editarPromocion(
  BaseDeDatos bd,
  int promocionId, {
  required String nombre,
  required int visitasNecesarias,
  required TipoPremio tipoPremio,
  int? descuentoPorcentaje,
}) async {
  final pct = _validar(
    nombre,
    visitasNecesarias,
    tipoPremio,
    descuentoPorcentaje,
  );
  await bd.transaction(() async {
    final filas =
        await (bd.update(
          bd.promociones,
        )..where((t) => t.id.equals(promocionId))).write(
          PromocionesCompanion(
            nombre: Value(nombre.trim()),
            visitasNecesarias: Value(visitasNecesarias),
            tipoPremio: Value(tipoPremio),
            descuentoPorcentaje: Value(pct),
          ),
        );
    if (filas == 0) throw ArgumentError('La promoción no existe.');
    // Con una meta menor, algunas clientas pueden haber ganado ya el premio.
    final clientas = await (bd.select(
      bd.clientas,
    )..where((t) => t.promocionId.equals(promocionId))).get();
    for (final c in clientas) {
      await otorgarPremiosPendientes(bd, c.id);
    }
  });
}

// Baja lógica: las clientas suscritas la conservan, pero ya no se ofrece.
Future<void> quitarPromocion(BaseDeDatos bd, int promocionId) async {
  final filas =
      await (bd.update(bd.promociones)..where((t) => t.id.equals(promocionId)))
          .write(const PromocionesCompanion(activa: Value(false)));
  if (filas == 0) throw ArgumentError('La promoción no existe.');
}

Stream<List<Promocion>> verPromociones(
  BaseDeDatos bd, {
  bool soloActivas = true,
}) {
  final q = bd.select(bd.promociones)
    ..orderBy([(t) => OrderingTerm(expression: t.nombre)]);
  if (soloActivas) q.where((t) => t.activa.equals(true));
  return q.watch();
}

// ------------------------------------------------------------ Suscripción

// Crea todos los premios pendientes de la clienta: mientras las visitas del
// ciclo lleguen a la meta, un premio por cada grupo de [meta] visitas. Cada
// premio se gana en la cita N-ésima y el ciclo reinicia al fin de esa cita.
// Úsese dentro de una transacción. Devuelve los premios creados, en orden.
Future<List<Premio>> otorgarPremiosPendientes(
  BaseDeDatos bd,
  int clientaId,
) async {
  final clienta = await (bd.select(
    bd.clientas,
  )..where((t) => t.id.equals(clientaId))).getSingleOrNull();
  final promoId = clienta?.promocionId;
  if (clienta == null || promoId == null) return [];
  final promo = await (bd.select(
    bd.promociones,
  )..where((t) => t.id.equals(promoId))).getSingleOrNull();
  if (promo == null) return [];

  final reclamo = bd.selectOnly(bd.premios)
    ..addColumns([bd.premios.citaReclamoId])
    ..where(bd.premios.citaReclamoId.isNotNull());
  final todas =
      await (bd.select(bd.citas)
            ..where(
              (t) =>
                  t.clientaId.equals(clientaId) &
                  t.estado.equalsValue(EstadoCita.completada) &
                  t.id.isNotInQuery(reclamo),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.inicio),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();

  var desde = clienta.fidelidadDesde;
  var restantes = [
    for (final c in todas)
      if (desde == null || !c.inicio.isBefore(desde)) c,
  ];
  final creados = <Premio>[];
  final meta = promo.visitasNecesarias;
  while (restantes.length >= meta) {
    final ganadora = restantes[meta - 1];
    final id = await bd
        .into(bd.premios)
        .insert(
          PremiosCompanion.insert(
            clientaId: clientaId,
            promocionId: promoId,
            ganadoEl: ganadora.inicio,
            citaGanadaId: Value(ganadora.id),
            cicloDesdeAnterior: Value(desde),
          ),
        );
    creados.add(
      await (bd.select(bd.premios)..where((t) => t.id.equals(id))).getSingle(),
    );
    desde = ganadora.fin;
    restantes = [
      for (final c in restantes)
        if (!c.inicio.isBefore(desde)) c,
    ];
  }
  if (creados.isNotEmpty) {
    await (bd.update(bd.clientas)..where((t) => t.id.equals(clientaId))).write(
      ClientasCompanion(fidelidadDesde: Value(desde)),
    );
  }
  return creados;
}

// Suscribe a la clienta a una promoción activa (cambia la anterior si había).
Future<void> suscribir(
  BaseDeDatos bd,
  int clientaId,
  int promocionId, {
  required bool conservarVisitas,
  DateTime? ahora,
}) {
  final ahoraReal = ahora ?? DateTime.now();
  return bd.transaction(() async {
    final clienta = await (bd.select(
      bd.clientas,
    )..where((t) => t.id.equals(clientaId))).getSingleOrNull();
    if (clienta == null) throw ArgumentError('La clienta no existe.');
    final promo = await (bd.select(
      bd.promociones,
    )..where((t) => t.id.equals(promocionId))).getSingleOrNull();
    if (promo == null) throw ArgumentError('La promoción no existe.');
    if (!promo.activa) throw ArgumentError('La promoción ya no está activa.');
    await (bd.update(bd.clientas)..where((t) => t.id.equals(clientaId))).write(
      ClientasCompanion(
        promocionId: Value(promocionId),
        fidelidadDesde: conservarVisitas
            ? Value(clienta.fidelidadDesde)
            : Value(ahoraReal),
      ),
    );
    if (conservarVisitas) {
      await otorgarPremiosPendientes(bd, clientaId);
    }
  });
}

// Quita la promoción de la clienta (las visitas no se tocan).
Future<void> desuscribir(BaseDeDatos bd, int clientaId) async {
  final filas =
      await (bd.update(bd.clientas)..where((t) => t.id.equals(clientaId)))
          .write(const ClientasCompanion(promocionId: Value(null)));
  if (filas == 0) throw ArgumentError('La clienta no existe.');
}

// ---------------------------------------------------------------- Premios

// Pendientes primero, luego por fecha ganada (la más reciente primero).
Stream<List<Premio>> verPremios(BaseDeDatos bd, int clientaId) {
  final q = bd.select(bd.premios)
    ..where((t) => t.clientaId.equals(clientaId))
    ..orderBy([
      (t) => OrderingTerm(
        expression: t.reclamadoEl.isNull(),
        mode: OrderingMode.desc,
      ),
      (t) => OrderingTerm.desc(t.ganadoEl),
      (t) => OrderingTerm.desc(t.id),
    ]);
  return q.watch();
}

// Una clienta con premios por entregar.
class PremiosDeClienta {
  const PremiosDeClienta({
    required this.clienta,
    required this.pendientes,
    required this.descripcion,
    required this.ganadoDesde,
  });

  final Clienta clienta;
  final int pendientes;
  // Descripciones distintas de sus premios, del más antiguo al más reciente,
  // separadas por " · ".
  final String descripcion;
  // Fecha del premio pendiente más antiguo.
  final DateTime ganadoDesde;
}

// Clientas con premios pendientes (reclamadoEl nulo), las que llevan más
// tiempo esperando primero.
Stream<List<PremiosDeClienta>> verPremiosPendientes(BaseDeDatos bd) {
  final q =
      bd.select(bd.premios).join([
          innerJoin(
            bd.clientas,
            bd.clientas.id.equalsExp(bd.premios.clientaId),
          ),
          innerJoin(
            bd.promociones,
            bd.promociones.id.equalsExp(bd.premios.promocionId),
          ),
        ])
        ..where(bd.premios.reclamadoEl.isNull())
        ..orderBy([
          OrderingTerm.asc(bd.premios.ganadoEl),
          OrderingTerm.asc(bd.premios.id),
        ]);
  return q.watch().map((filas) {
    // Los grupos quedan en orden de su premio más antiguo (orden de inserción).
    final porClienta = <int, List<TypedResult>>{};
    for (final f in filas) {
      porClienta.putIfAbsent(f.readTable(bd.clientas).id, () => []).add(f);
    }
    return [
      for (final grupo in porClienta.values)
        PremiosDeClienta(
          clienta: grupo.first.readTable(bd.clientas),
          pendientes: grupo.length,
          descripcion: {
            for (final f in grupo)
              descripcionPremio(f.readTable(bd.promociones)),
          }.join(' · '),
          ganadoDesde: grupo.first.readTable(bd.premios).ganadoEl,
        ),
    ];
  });
}

Expression<bool> _citaLibre(BaseDeDatos bd) {
  final reclamo = bd.selectOnly(bd.premios)
    ..addColumns([bd.premios.citaReclamoId])
    ..where(bd.premios.citaReclamoId.isNotNull());
  final ganada = bd.selectOnly(bd.premios)
    ..addColumns([bd.premios.citaGanadaId])
    ..where(bd.premios.citaGanadaId.isNotNull());
  return bd.citas.id.isNotInQuery(reclamo) & bd.citas.id.isNotInQuery(ganada);
}

// Citas completadas de la clienta donde se puede reclamar un premio.
Future<List<Cita>> citasParaReclamar(BaseDeDatos bd, int clientaId) {
  final q = bd.select(bd.citas)
    ..where(
      (t) =>
          t.clientaId.equals(clientaId) &
          t.estado.equalsValue(EstadoCita.completada) &
          _citaLibre(bd),
    )
    ..orderBy([(t) => OrderingTerm.desc(t.inicio)]);
  return q.get();
}

// Reclama un premio pendiente en una cita completada de la misma clienta.
Future<void> reclamarPremio(BaseDeDatos bd, int premioId, int citaId) {
  return bd.transaction(() async {
    final premio = await (bd.select(
      bd.premios,
    )..where((t) => t.id.equals(premioId))).getSingleOrNull();
    if (premio == null) throw ArgumentError('El premio no existe.');
    if (premio.reclamadoEl != null) {
      throw ArgumentError('El premio ya fue reclamado.');
    }
    final cita = await (bd.select(
      bd.citas,
    )..where((t) => t.id.equals(citaId))).getSingleOrNull();
    if (cita == null) throw ArgumentError('La cita no existe.');
    if (cita.clientaId != premio.clientaId) {
      throw ArgumentError('La cita es de otra clienta.');
    }
    if (cita.estado != EstadoCita.completada) {
      throw ArgumentError('La cita debe estar completada.');
    }
    final validas = await citasParaReclamar(bd, premio.clientaId);
    if (!validas.any((c) => c.id == citaId)) {
      throw ArgumentError('Esa cita no se puede usar para reclamar.');
    }
    await (bd.update(bd.premios)..where((t) => t.id.equals(premioId))).write(
      PremiosCompanion(
        reclamadoEl: Value(cita.inicio),
        citaReclamoId: Value(citaId),
      ),
    );
  });
}
