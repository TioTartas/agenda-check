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
}
