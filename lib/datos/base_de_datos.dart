import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'base_de_datos.steps.dart';
import 'tablas.dart';

part 'base_de_datos.g.dart';

@DriftDatabase(
  tables: [
    Clientas,
    Servicios,
    Citas,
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
  int get schemaVersion => 6;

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
            // Quita visitasFidelidad y agrega fidelidadDesde (null) sin perder clientas.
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
        ),
        beforeOpen: (details) async {
          // Hace que SQLite revise las relaciones entre tablas (clienta, servicio).
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

// Abre la base de datos guardada en el dispositivo (un archivo dentro de la app).
Future<BaseDeDatos> abrirBaseDeDatos() async {
  final carpeta = await getApplicationDocumentsDirectory();
  final archivo = File(p.join(carpeta.path, 'nailscheck.sqlite'));
  return BaseDeDatos(NativeDatabase.createInBackground(archivo));
}
