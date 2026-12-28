// Drift permite que una columna se nombre a sí misma dentro de .check(...).
// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

// Clientes: cada persona a la que se atiende.
@DataClassName('Cliente')
class Clientes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text()();
  TextColumn get telefono => text().nullable()();
  DateTimeColumn get cumpleanos => dateTime().nullable()();
  TextColumn get notas => text().nullable()();
  // Fecha del último reinicio del contador de fidelidad (null = nunca, cuenta todo).
  DateTimeColumn get fidelidadDesde => dateTime().nullable()();
  // Promoción a la que está suscrita (null = ninguna).
  IntColumn get promocionId =>
      integer().nullable().references(Promociones, #id)();
  DateTimeColumn get creadaEn => dateTime().withDefault(currentDateAndTime)();
}

// Tipo de premio de una promoción (se guarda el nombre como texto).
enum TipoPremio { servicioGratis, descuento }

extension TipoPremioEtiqueta on TipoPremio {
  String get etiqueta => switch (this) {
    TipoPremio.servicioGratis => 'Servicio gratis',
    TipoPremio.descuento => 'Descuento',
  };
}

// Promociones del catálogo: tras N visitas el cliente gana un premio.
@DataClassName('Promocion')
class Promociones extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().check(nombre.length.isBiggerThanValue(0))();
  IntColumn get visitasNecesarias =>
      integer().check(visitasNecesarias.isBiggerOrEqualValue(1))();
  TextColumn get tipoPremio => textEnum<TipoPremio>().check(
    tipoPremio.isIn(TipoPremio.values.map((e) => e.name)),
  )();
  // Solo para descuentos (1 a 100); null para servicio gratis.
  IntColumn get descuentoPorcentaje => integer().nullable().check(
    descuentoPorcentaje.isBetweenValues(1, 100) | descuentoPorcentaje.isNull(),
  )();
  BoolColumn get activa => boolean().withDefault(const Constant(true))();
  DateTimeColumn get creadaEn => dateTime().withDefault(currentDateAndTime)();
}

// Premios ganados por los clientes (pendientes o reclamados).
@DataClassName('Premio')
class Premios extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get clienteId => integer().references(Clientes, #id)();
  IntColumn get promocionId => integer().references(Promociones, #id)();
  DateTimeColumn get ganadoEl => dateTime()();
  // Cita que completó el ciclo (null si se ganó al suscribirse).
  @ReferenceName('premiosGanados')
  IntColumn get citaGanadaId => integer().nullable().references(Citas, #id)();
  // fidelidadDesde del cliente antes de ganar (para poder deshacer).
  DateTimeColumn get cicloDesdeAnterior => dateTime().nullable()();
  DateTimeColumn get reclamadoEl => dateTime().nullable()();
  @ReferenceName('premiosReclamados')
  IntColumn get citaReclamoId =>
      integer().nullable().unique().references(Citas, #id)();
}

// Servicios del catálogo (corte, consulta, sesión, etc.).
@DataClassName('Servicio')
class Servicios extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text()();
  IntColumn get duracionMinutos => integer()();
  RealColumn get precio => real().nullable()();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();
}

// Estados posibles de una cita (se guarda el nombre como texto).
enum EstadoCita { programada, completada, cancelada, noAsistio }

extension EstadoCitaEtiqueta on EstadoCita {
  // Texto para mostrar en pantalla.
  String get etiqueta => switch (this) {
    EstadoCita.programada => 'Programada',
    EstadoCita.completada => 'Completada',
    EstadoCita.cancelada => 'Cancelada',
    EstadoCita.noAsistio => 'No asistió',
  };
}

// Citas: un cliente, uno o más servicios (ver CitaServicios), un inicio y un fin.
@DataClassName('Cita')
class Citas extends Table {
  IntColumn get id => integer().autoIncrement()();
  // Nulo en las citas de invitado (sin cliente registrado).
  IntColumn get clienteId => integer().nullable().references(Clientes, #id)();
  DateTimeColumn get inicio => dateTime()();
  DateTimeColumn get fin => dateTime()();
  // CHECK en SQL: la base rechaza cualquier texto que no sea un EstadoCita.
  TextColumn get estado => textEnum<EstadoCita>()
      .withDefault(Constant(EstadoCita.programada.name))
      .check(estado.isIn(EstadoCita.values.map((e) => e.name)))();
  TextColumn get notas => text().nullable()();
  // Nombre temporal de la persona cuando la cita es de invitado (sin cliente).
  TextColumn get invitadoNombre => text().nullable()();

  // Toda cita tiene un cliente o, si es de invitado, un nombre temporal.
  @override
  List<String> get customConstraints => [
    'CHECK (cliente_id IS NOT NULL OR invitado_nombre IS NOT NULL)',
  ];
}

// Servicios de cada cita, en el orden en que se marcaron. Guarda la duración y
// el precio del servicio al momento de crear la cita.
@DataClassName('CitaServicio')
@TableIndex(name: 'cita_servicios_cita', columns: {#citaId})
class CitaServicios extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get citaId => integer().references(Citas, #id)();
  IntColumn get servicioId => integer().references(Servicios, #id)();
  // Posición dentro de la cita (empieza en 0).
  IntColumn get orden => integer()();
  IntColumn get duracionMinutos => integer()();
  RealColumn get precio => real().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {citaId, servicioId},
  ];
}

// Imágenes adjuntas a una cita. Solo se guarda el nombre del archivo (único);
// el archivo vive en la carpeta adjuntos/ (ver AdjuntosAlmacen).
@DataClassName('CitaAdjunto')
@TableIndex(name: 'cita_adjuntos_cita', columns: {#citaId})
class CitaAdjuntos extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get citaId => integer().references(Citas, #id)();
  TextColumn get archivo => text().unique()();
  DateTimeColumn get creadoEl => dateTime()();
}

// Horario base: un registro por día de la semana.
// diaSemana: 1 = lunes ... 7 = domingo.
// Las horas se guardan como minutos desde medianoche (9:00 = 540).
@DataClassName('HorarioDia')
class HorariosBase extends Table {
  IntColumn get id => integer().autoIncrement()();
  // Único (un registro por día) y entre 1 y 7.
  IntColumn get diaSemana =>
      integer().unique().check(diaSemana.isBetweenValues(1, 7))();
  IntColumn get horaInicioMinutos => integer()();
  IntColumn get horaFinMinutos => integer()();
  BoolColumn get abierto => boolean().withDefault(const Constant(true))();
}

// Bloqueos: tiempos en los que no se puede dar cita (vacaciones, comida, etc.).
@DataClassName('Bloqueo')
class Bloqueos extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get inicio => dateTime()();
  DateTimeColumn get fin => dateTime()();
  TextColumn get motivo => text().nullable()();
  // Une los bloqueos creados juntos por repetición (null = bloqueo suelto).
  TextColumn get serieId => text().nullable()();
  BoolColumn get todoElDia => boolean().withDefault(const Constant(false))();
}

// Ajustes del negocio (clave/valor): nombre, colores del tema.
@DataClassName('Ajuste')
class Ajustes extends Table {
  TextColumn get clave => text()();
  TextColumn get valor => text()();

  @override
  Set<Column> get primaryKey => {clave};
}
