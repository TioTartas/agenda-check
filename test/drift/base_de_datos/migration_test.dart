// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;
import 'generated/schema_v10.dart' as v10;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = BaseDeDatos(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // Una cita creada en v1 debe sobrevivir a la migración (con no_asistio
  // convertido a noAsistio).
  test('migración de v1 a v2 conserva las citas', () async {
    final oldClientasData = [
      v1.ClientasData(
        id: 1,
        nombre: 'Ana',
        visitasFidelidad: 0,
        creadaEn: 1700000000,
      ),
    ];
    final expectedNewClientasData = [
      v2.ClientasData(
        id: 1,
        nombre: 'Ana',
        visitasFidelidad: 0,
        creadaEn: 1700000000,
      ),
    ];

    final oldServiciosData = [
      v1.ServiciosData(
        id: 1,
        nombre: 'Manicure',
        duracionMinutos: 45,
        activo: 1,
      ),
    ];
    final expectedNewServiciosData = [
      v2.ServiciosData(
        id: 1,
        nombre: 'Manicure',
        duracionMinutos: 45,
        activo: 1,
      ),
    ];

    final oldCitasData = [
      v1.CitasData(
        id: 1,
        clientaId: 1,
        servicioId: 1,
        inicio: 1800000000,
        fin: 1800002700,
        estado: 'programada',
      ),
      v1.CitasData(
        id: 2,
        clientaId: 1,
        servicioId: 1,
        inicio: 1800100000,
        fin: 1800102700,
        estado: 'no_asistio',
      ),
    ];
    final expectedNewCitasData = [
      v2.CitasData(
        id: 1,
        clientaId: 1,
        servicioId: 1,
        inicio: 1800000000,
        fin: 1800002700,
        estado: 'programada',
      ),
      v2.CitasData(
        id: 2,
        clientaId: 1,
        servicioId: 1,
        inicio: 1800100000,
        fin: 1800102700,
        estado: 'noAsistio',
      ),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clientas, oldClientasData);
        batch.insertAll(oldDb.servicios, oldServiciosData);
        batch.insertAll(oldDb.citas, oldCitasData);
      },
      validateItems: (newDb) async {
        expect(
          await newDb.select(newDb.clientas).get(),
          expectedNewClientasData,
        );
        expect(
          await newDb.select(newDb.servicios).get(),
          expectedNewServiciosData,
        );
        expect(await newDb.select(newDb.citas).get(), expectedNewCitasData);
      },
    );
  });

  // Un bloqueo de v2 sobrevive con serieId null y todoElDia false.
  test('migración de v2 a v3 conserva los bloqueos', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.bloqueos, [
          v2.BloqueosData(
            id: 1,
            inicio: 1800000000,
            fin: 1800003600,
            motivo: 'Comida',
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.bloqueos).get(), [
          v3.BloqueosData(
            id: 1,
            inicio: 1800000000,
            fin: 1800003600,
            motivo: 'Comida',
            serieId: null,
            todoElDia: 0,
          ),
        ]);
      },
    );
  });

  // Las clientas de v3 sobreviven; fidelidadDesde queda null.
  test('migración de v3 a v4 conserva las clientas', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clientas, [
          v3.ClientasData(
            id: 1,
            nombre: 'Ana',
            telefono: '5551234',
            notas: 'Gel',
            visitasFidelidad: 5,
            creadaEn: 1700000000,
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.clientas).get(), [
          v4.ClientasData(
            id: 1,
            nombre: 'Ana',
            telefono: '5551234',
            notas: 'Gel',
            fidelidadDesde: null,
            creadaEn: 1700000000,
          ),
        ]);
      },
    );
  });

  // Clientas y citas de v4 sobreviven; promocionId queda null.
  test('migración de v4 a v5 conserva clientas y citas', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 5,
      createOld: v4.DatabaseAtV4.new,
      createNew: v5.DatabaseAtV5.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clientas, [
          v4.ClientasData(id: 1, nombre: 'Ana', creadaEn: 1700000000),
        ]);
        batch.insertAll(oldDb.servicios, [
          v4.ServiciosData(
            id: 1,
            nombre: 'Manicure',
            duracionMinutos: 45,
            activo: 1,
          ),
        ]);
        batch.insertAll(oldDb.citas, [
          v4.CitasData(
            id: 1,
            clientaId: 1,
            servicioId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.clientas).get(), [
          v5.ClientasData(
            id: 1,
            nombre: 'Ana',
            fidelidadDesde: null,
            promocionId: null,
            creadaEn: 1700000000,
          ),
        ]);
        expect(await newDb.select(newDb.citas).get(), [
          v5.CitasData(
            id: 1,
            clientaId: 1,
            servicioId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
          ),
        ]);
      },
    );
  });

  // Clientes, citas y premios de v6 sobreviven al renombrar clientas -> clientes.
  test('migración de v6 a v7 conserva clientes, citas y premios', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.promociones, [
          v6.PromocionesData(
            id: 1,
            nombre: 'Cada 5',
            visitasNecesarias: 5,
            tipoPremio: 'servicioGratis',
            activa: 1,
            creadaEn: 1700000000,
          ),
        ]);
        batch.insertAll(oldDb.clientas, [
          v6.ClientasData(
            id: 1,
            nombre: 'Ana',
            telefono: '5551234',
            promocionId: 1,
            creadaEn: 1700000000,
          ),
        ]);
        batch.insertAll(oldDb.servicios, [
          v6.ServiciosData(
            id: 1,
            nombre: 'Manicure',
            duracionMinutos: 45,
            activo: 1,
          ),
        ]);
        batch.insertAll(oldDb.citas, [
          v6.CitasData(
            id: 1,
            clientaId: 1,
            servicioId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
          ),
        ]);
        batch.insertAll(oldDb.premios, [
          v6.PremiosData(
            id: 1,
            clientaId: 1,
            promocionId: 1,
            ganadoEl: 1800002700,
            citaGanadaId: 1,
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.clientes).get(), [
          v7.ClientesData(
            id: 1,
            nombre: 'Ana',
            telefono: '5551234',
            promocionId: 1,
            creadaEn: 1700000000,
          ),
        ]);
        expect(await newDb.select(newDb.citas).get(), [
          v7.CitasData(
            id: 1,
            clienteId: 1,
            servicioId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
          ),
        ]);
        expect(await newDb.select(newDb.premios).get(), [
          v7.PremiosData(
            id: 1,
            clienteId: 1,
            promocionId: 1,
            ganadoEl: 1800002700,
            citaGanadaId: 1,
          ),
        ]);
      },
    );
  });

  // Cada cita de v7 pasa a tener una fila en cita_servicios con el servicio,
  // la duración y el precio del catálogo; citas y premios no pierden nada.
  test('migración de v7 a v8 crea cita_servicios y conserva todo', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.promociones, [
          v7.PromocionesData(
            id: 1,
            nombre: 'Cada 5',
            visitasNecesarias: 5,
            tipoPremio: 'servicioGratis',
            activa: 1,
            creadaEn: 1700000000,
          ),
        ]);
        batch.insertAll(oldDb.clientes, [
          v7.ClientesData(
            id: 1,
            nombre: 'Ana',
            promocionId: 1,
            creadaEn: 1700000000,
          ),
          v7.ClientesData(id: 2, nombre: 'Bea', creadaEn: 1700000000),
        ]);
        batch.insertAll(oldDb.servicios, [
          v7.ServiciosData(
            id: 1,
            nombre: 'Manicure',
            duracionMinutos: 45,
            precio: 150.5,
            activo: 1,
          ),
          v7.ServiciosData(
            id: 2,
            nombre: 'Consulta',
            duracionMinutos: 30,
            activo: 1,
          ),
        ]);
        batch.insertAll(oldDb.citas, [
          v7.CitasData(
            id: 1,
            clienteId: 1,
            servicioId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
            notas: 'primera',
          ),
          v7.CitasData(
            id: 2,
            clienteId: 1,
            servicioId: 2,
            inicio: 1800010000,
            fin: 1800011800,
            estado: 'completada',
          ),
          v7.CitasData(
            id: 3,
            clienteId: 2,
            servicioId: 1,
            inicio: 1800020000,
            fin: 1800022700,
            estado: 'programada',
          ),
        ]);
        batch.insertAll(oldDb.premios, [
          v7.PremiosData(
            id: 1,
            clienteId: 1,
            promocionId: 1,
            ganadoEl: 1800002700,
            citaGanadaId: 1,
            reclamadoEl: 1800011800,
            citaReclamoId: 2,
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.citas).get(), [
          v8.CitasData(
            id: 1,
            clienteId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
            notas: 'primera',
          ),
          v8.CitasData(
            id: 2,
            clienteId: 1,
            inicio: 1800010000,
            fin: 1800011800,
            estado: 'completada',
          ),
          v8.CitasData(
            id: 3,
            clienteId: 2,
            inicio: 1800020000,
            fin: 1800022700,
            estado: 'programada',
          ),
        ]);
        final filas = await (newDb.select(
          newDb.citaServicios,
        )..orderBy([(t) => OrderingTerm(expression: t.citaId)])).get();
        expect(filas.map((f) => f.citaId), [1, 2, 3]);
        expect(filas.map((f) => f.servicioId), [1, 2, 1]);
        expect(filas.map((f) => f.orden), [0, 0, 0]);
        expect(filas.map((f) => f.duracionMinutos), [45, 30, 45]);
        expect(filas.map((f) => f.precio), [150.5, null, 150.5]);
        expect(await newDb.select(newDb.premios).get(), [
          v8.PremiosData(
            id: 1,
            clienteId: 1,
            promocionId: 1,
            ganadoEl: 1800002700,
            citaGanadaId: 1,
            reclamadoEl: 1800011800,
            citaReclamoId: 2,
          ),
        ]);
        // Las relaciones siguen apuntando a "citas" y no hay filas huérfanas.
        final sql = await newDb
            .customSelect(
              "SELECT sql FROM sqlite_master WHERE name IN ('premios', 'cita_servicios')",
            )
            .get();
        expect([
          for (final f in sql) f.read<String>('sql'),
        ], everyElement(contains('REFERENCES citas(id)')));
        expect(
          await newDb.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      },
    );
  });

  // La tabla cita_adjuntos aparece vacía; citas y cita_servicios no cambian.
  test('migración de v8 a v9 crea cita_adjuntos y conserva todo', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 8,
      newVersion: 9,
      createOld: v8.DatabaseAtV8.new,
      createNew: v9.DatabaseAtV9.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clientes, [
          v8.ClientesData(id: 1, nombre: 'Ana', creadaEn: 1700000000),
        ]);
        batch.insertAll(oldDb.servicios, [
          v8.ServiciosData(
            id: 1,
            nombre: 'Manicure',
            duracionMinutos: 45,
            precio: 150.5,
            activo: 1,
          ),
        ]);
        batch.insertAll(oldDb.citas, [
          v8.CitasData(
            id: 1,
            clienteId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'programada',
            notas: 'primera',
          ),
        ]);
        batch.insertAll(oldDb.citaServicios, [
          v8.CitaServiciosData(
            id: 1,
            citaId: 1,
            servicioId: 1,
            orden: 0,
            duracionMinutos: 45,
            precio: 150.5,
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.citas).get(), [
          v9.CitasData(
            id: 1,
            clienteId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'programada',
            notas: 'primera',
          ),
        ]);
        expect(await newDb.select(newDb.citaServicios).get(), [
          v9.CitaServiciosData(
            id: 1,
            citaId: 1,
            servicioId: 1,
            orden: 0,
            duracionMinutos: 45,
            precio: 150.5,
          ),
        ]);
        expect(await newDb.select(newDb.citaAdjuntos).get(), isEmpty);
        final indices = await newDb
            .customSelect(
              "SELECT name FROM sqlite_master WHERE name = 'cita_adjuntos_cita'",
            )
            .get();
        expect(indices, hasLength(1));
      },
    );
  });

  // Citas de invitado: las citas siguen igual (con la columna nueva en nulo),
  // sus servicios siguen apuntando a ellas y la base ya acepta invitados.
  test('migración de v9 a v10 conserva las citas y agrega invitado', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 9,
      newVersion: 10,
      createOld: v9.DatabaseAtV9.new,
      createNew: v10.DatabaseAtV10.new,
      openTestedDatabase: BaseDeDatos.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clientes, [
          v9.ClientesData(id: 1, nombre: 'Ana', creadaEn: 1700000000),
        ]);
        batch.insertAll(oldDb.servicios, [
          v9.ServiciosData(
            id: 1,
            nombre: 'Manicure',
            duracionMinutos: 45,
            precio: 150.5,
            activo: 1,
          ),
        ]);
        batch.insertAll(oldDb.citas, [
          v9.CitasData(
            id: 1,
            clienteId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
            notas: 'primera',
          ),
        ]);
        batch.insertAll(oldDb.citaServicios, [
          v9.CitaServiciosData(
            id: 1,
            citaId: 1,
            servicioId: 1,
            orden: 0,
            duracionMinutos: 45,
            precio: 150.5,
          ),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.citas).get(), [
          v10.CitasData(
            id: 1,
            clienteId: 1,
            inicio: 1800000000,
            fin: 1800002700,
            estado: 'completada',
            notas: 'primera',
            invitadoNombre: null,
          ),
        ]);
        expect(await newDb.select(newDb.citaServicios).get(), hasLength(1));
        final rotas = await newDb
            .customSelect('PRAGMA foreign_key_check')
            .get();
        expect(rotas, isEmpty);
        // Ya se puede guardar una cita sin cliente pero con nombre...
        await newDb.customStatement(
          "INSERT INTO citas (cliente_id, inicio, fin, estado, invitado_nombre) "
          "VALUES (NULL, 1800003000, 1800005700, 'programada', 'Juan')",
        );
        // ...y la base rechaza una sin cliente y sin nombre.
        await expectLater(
          newDb.customStatement(
            "INSERT INTO citas (cliente_id, inicio, fin, estado) "
            "VALUES (NULL, 1800006000, 1800008700, 'programada')",
          ),
          throwsA(anything),
        );
      },
    );
  });
}
