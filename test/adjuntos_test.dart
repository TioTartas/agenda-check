import 'dart:convert';
import 'dart:io';

import 'package:agenda_check/datos/adjuntos_almacen.dart';
import 'package:agenda_check/datos/adjuntos_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'ayuda_citas.dart';

void main() {
  late Directory tmp;
  late Directory origenes;
  late AdjuntosAlmacen almacen;
  late BaseDeDatos bd;
  late int clienteId;
  late int servicioId;
  late int citaId;

  Future<List<String>> origen(int n) async {
    final rutas = <String>[];
    for (var i = 0; i < n; i++) {
      final f = File(p.join(origenes.path, 'foto_${rutas.length}_$i.jpg'));
      await f.writeAsBytes([1, 2, 3, i]);
      rutas.add(f.path);
    }
    return rutas;
  }

  List<String> enCarpeta() => almacen.carpeta.existsSync()
      ? [for (final f in almacen.carpeta.listSync()) p.basename(f.path)]
      : [];

  Future<int> filas() async => (await bd.select(bd.citaAdjuntos).get()).length;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adjuntos_test');
    origenes = await Directory(p.join(tmp.path, 'origen')).create();
    almacen = AdjuntosAlmacen(Directory(p.join(tmp.path, 'base')));
    bd = BaseDeDatos(NativeDatabase.memory());
    clienteId = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    servicioId = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
    citaId = await insertarCitaDirecta(
      bd,
      clienteId: clienteId,
      servicioId: servicioId,
      inicio: DateTime(2030, 1, 7, 10),
      fin: DateTime(2030, 1, 7, 11),
    );
    for (var d = 1; d <= 7; d++) {
      await bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: d,
              horaInicioMinutos: 540,
              horaFinMinutos: 1080,
            ),
          );
    }
    // Reemplaza la instancia global para las funciones sin almacén explícito.
    almacenAdjuntos = almacen;
  });

  tearDown(() async {
    await bd.close();
    await tmp.delete(recursive: true);
  });

  group('AdjuntosAlmacen', () {
    test(
      'guardar copia el archivo con nombre único dentro de adjuntos/',
      () async {
        final rutas = await origen(2);
        final a = await almacen.guardar(rutas[0]);
        final b = await almacen.guardar(rutas[0]);
        expect(a, isNot(b));
        expect(a, startsWith('adj_'));
        expect(a, endsWith('.jpg'));
        expect(almacen.archivo(a).parent.path, almacen.carpeta.path);
        expect(p.basename(almacen.carpeta.path), 'adjuntos');
        expect(await almacen.archivo(a).readAsBytes(), [1, 2, 3, 0]);
        expect(enCarpeta().toSet(), {a, b});
      },
    );

    test('borrar quita el archivo y no falla si no existe', () async {
      final a = await almacen.guardar((await origen(1)).first);
      await almacen.borrar(a);
      expect(almacen.archivo(a).existsSync(), isFalse);
      await almacen.borrar(a);
      await almacen.borrar('no_existe.jpg');
    });

    test('vaciar borra todo y no falla sin carpeta', () async {
      await almacen.vaciar();
      await almacen.guardar((await origen(1)).first);
      await almacen.vaciar();
      expect(enCarpeta(), isEmpty);
    });
  });

  group('agregarAdjuntos y quitarAdjunto', () {
    test('agrega filas y archivos, ordenados', () async {
      await agregarAdjuntos(bd, almacen, citaId, await origen(2));
      final lista = await verAdjuntos(bd, citaId).first;
      expect(lista, hasLength(2));
      expect(lista.first.id, lessThan(lista.last.id));
      expect(enCarpeta().toSet(), lista.map((f) => f.archivo).toSet());
    });

    test('el límite de 5 cuenta los existentes y no deja archivos', () async {
      await agregarAdjuntos(bd, almacen, citaId, await origen(3));
      await expectLater(
        agregarAdjuntos(bd, almacen, citaId, await origen(3)),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'Máximo 5 imágenes por cita.',
          ),
        ),
      );
      expect(await filas(), 3);
      expect(enCarpeta(), hasLength(3));
      await agregarAdjuntos(bd, almacen, citaId, await origen(2));
      expect(await filas(), 5);
    });

    test('cita inexistente falla y limpia archivos', () async {
      await expectLater(
        agregarAdjuntos(bd, almacen, 999, await origen(2)),
        throwsArgumentError,
      );
      expect(await filas(), 0);
      expect(enCarpeta(), isEmpty);
    });

    test('si falla la copia no queda ninguno', () async {
      final rutas = [...await origen(1), p.join(origenes.path, 'falta.jpg')];
      await expectLater(
        agregarAdjuntos(bd, almacen, citaId, rutas),
        throwsA(isA<FileSystemException>()),
      );
      expect(await filas(), 0);
      expect(enCarpeta(), isEmpty);
    });

    test('quitarAdjunto borra fila y archivo', () async {
      await agregarAdjuntos(bd, almacen, citaId, await origen(2));
      final lista = await verAdjuntos(bd, citaId).first;
      await quitarAdjunto(bd, almacen, lista.first.id);
      expect(await filas(), 1);
      expect(enCarpeta(), [lista.last.archivo]);
      await quitarAdjunto(bd, almacen, lista.first.id);
    });
  });

  group('crearCita con adjuntos', () {
    Future<List<String>> copiados(int n) async => [
      for (final r in await origen(n)) await almacen.guardar(r),
    ];

    test('guarda las filas junto con la cita', () async {
      final nombres = await copiados(2);
      final id = await crearCita(
        bd,
        clienteId: clienteId,
        servicioIds: [servicioId],
        inicio: DateTime(2030, 1, 8, 10),
        ahora: DateTime(2030, 1, 1),
        adjuntos: nombres,
      );
      final lista = await verAdjuntos(bd, id).first;
      expect(lista.map((f) => f.archivo), nombres);
    });

    test('si la hora no está libre no queda ninguna fila', () async {
      final nombres = await copiados(2);
      await expectLater(
        crearCita(
          bd,
          clienteId: clienteId,
          servicioIds: [servicioId],
          inicio: DateTime(2030, 1, 8, 3),
          ahora: DateTime(2030, 1, 1),
          adjuntos: nombres,
        ),
        throwsArgumentError,
      );
      expect(await filas(), 0);
      await borrarArchivos(almacen, nombres);
      expect(enCarpeta(), isEmpty);
    });

    test('más de 5 se rechaza', () async {
      await expectLater(
        crearCita(
          bd,
          clienteId: clienteId,
          servicioIds: [servicioId],
          inicio: DateTime(2030, 1, 8, 10),
          adjuntos: List.generate(6, (i) => 'a$i.jpg'),
        ),
        throwsArgumentError,
      );
    });
  });

  group('limpieza', () {
    Future<void> conAdjuntos() async {
      await agregarAdjuntos(bd, almacen, citaId, await origen(2));
      expect(enCarpeta(), hasLength(2));
    }

    test('borrarTodosLosDatos vacía filas y archivos', () async {
      await conAdjuntos();
      await borrarTodosLosDatos(bd);
      expect(await filas(), 0);
      expect(enCarpeta(), isEmpty);
    });

    test('cargarDatosDeEjemplo vacía filas y archivos', () async {
      await conAdjuntos();
      await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 3, 11, 11, 7));
      expect(await filas(), 0);
      expect(enCarpeta(), isEmpty);
    });

    test('importarRespaldo vacía filas y archivos', () async {
      final otra = BaseDeDatos(NativeDatabase.memory());
      addTearDown(otra.close);
      final texto = respaldoATexto(
        await exportarRespaldo(otra, versionApp: '1'),
      );
      await conAdjuntos();
      await importarRespaldo(bd, texto);
      expect(await filas(), 0);
      expect(enCarpeta(), isEmpty);
    });

    test('si la importación falla los archivos siguen ahí', () async {
      await conAdjuntos();
      final bueno = await exportarRespaldo(bd, versionApp: '1');
      // Texto inválido.
      await expectLater(
        importarRespaldo(bd, 'no es json'),
        throwsArgumentError,
      );
      // Una cita que apunta a un cliente inexistente rompe la transacción.
      final citas = [
        for (final c in bueno['tablas']['citas'] as List)
          {...(c as Map<String, dynamic>), 'clienteId': 999},
      ];
      final malo = {
        ...bueno,
        'tablas': {...bueno['tablas'] as Map<String, dynamic>, 'citas': citas},
      };
      await expectLater(
        importarRespaldo(bd, jsonEncode(malo)),
        throwsArgumentError,
      );
      expect(await filas(), 2);
      expect(enCarpeta(), hasLength(2));
    });
  });
}
