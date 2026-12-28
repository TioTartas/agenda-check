import 'package:drift/drift.dart';

import 'abrir_base_web.dart' if (dart.library.ffi) 'abrir_base_nativa.dart';
import 'base_de_datos.steps.dart';
import 'tablas.dart';

part 'base_de_datos.g.dart';

@DriftDatabase(
  tables: [
    Clientes,
    Servicios,
    Citas,
    CitaServicios,
    CitaAdjuntos,
    HorariosBase,
    Bloqueos,
    Promociones,
    Premios,
    Ajustes,
  ],
)
class BaseDeDatos extends _$BaseDeDatos {
  BaseDeDatos(super.e);

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        // Recrea Citas con el CHECK de estado (y pasa no_asistio a noAsistio).
        await m.alterTable(
          TableMigration(
            schema.citas,
            columnTransformer: {
              schema.citas.estado: const CustomExpression(
                "CASE estado WHEN 'no_asistio' THEN 'noAsistio' "
                "WHEN 'programada' THEN 'programada' "
                "WHEN 'completada' THEN 'completada' "
                "WHEN 'cancelada' THEN 'cancelada' "
                "ELSE 'programada' END",
              ),
            },
          ),
        );
        // Recrea HorariosBase con dia único y entre 1 y 7.
        await m.alterTable(TableMigration(schema.horariosBase));
      },
      from2To3: (m, schema) async {
        await m.addColumn(schema.bloqueos, schema.bloqueos.serieId);
        await m.addColumn(schema.bloqueos, schema.bloqueos.todoElDia);
      },
      from3To4: (m, schema) async {
        // Quita visitasFidelidad y agrega fidelidadDesde (null) sin perder clientes.
        await m.alterTable(
          TableMigration(
            schema.clientas,
            newColumns: [schema.clientas.fidelidadDesde],
          ),
        );
      },
      from4To5: (m, schema) async {
        await m.createTable(schema.promociones);
        await m.createTable(schema.premios);
        await m.addColumn(schema.clientas, schema.clientas.promocionId);
      },
      from5To6: (m, schema) async {
        await m.createTable(schema.ajustes);
      },
      from6To7: (m, schema) async {
        // Renombra clientas -> clientes y clienta_id -> cliente_id sin perder
        // datos (SQLite actualiza solo las relaciones que apuntan a ellos).
        await m.renameTable(schema.clientes, 'clientas');
        await m.renameColumn(
          schema.citas,
          'clienta_id',
          schema.citas.clienteId,
        );
        await m.renameColumn(
          schema.premios,
          'clienta_id',
          schema.premios.clienteId,
        );
      },
      from7To8: (m, schema) async {
        // Cada cita pasa de un servicio a una lista: crea cita_servicios,
        // copia el servicio de cada cita (orden 0, con la duración y el precio
        // del catálogo) y recrea citas sin servicio_id. Drift apaga las
        // relaciones durante la migración, así que premios sigue apuntando a
        // citas con los mismos ids.
        await m.createTable(schema.citaServicios);
        await m.create(schema.citaServiciosCita);
        await m.database.customStatement(
          'INSERT INTO cita_servicios '
          '(cita_id, servicio_id, orden, duracion_minutos, precio) '
          'SELECT c.id, c.servicio_id, 0, s.duracion_minutos, s.precio '
          'FROM citas c JOIN servicios s ON s.id = c.servicio_id',
        );
        await m.alterTable(TableMigration(schema.citas));
      },
      from8To9: (m, schema) async {
        await m.createTable(schema.citaAdjuntos);
        await m.create(schema.citaAdjuntosCita);
      },
      from9To10: (m, schema) async {
        // Citas de invitado: cliente_id pasa a aceptar nulos y se agrega
        // invitado_nombre. Se recrea la tabla conservando ids y filas (Drift
        // apaga las relaciones durante la migración, así que las tablas hijas
        // siguen apuntando a los mismos ids).
        await m.alterTable(
          TableMigration(
            schema.citas,
            newColumns: [schema.citas.invitadoNombre],
          ),
        );
      },
    ),
    beforeOpen: (details) async {
      // Hace que SQLite revise las relaciones entre tablas (cliente, servicio).
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

// Abre la base de datos guardada en el dispositivo (un archivo dentro de la app).
Future<BaseDeDatos> abrirBaseDeDatos() async =>
    BaseDeDatos(await abrirConexion());
