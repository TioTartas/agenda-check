import 'dart:convert';
import 'dart:io';

import 'package:agenda_check/datos/adjuntos_almacen.dart';
import 'package:agenda_check/datos/adjuntos_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'ayuda_citas.dart';

void main() {
  late Directory tmp;
  late AdjuntosAlmacen almacen;
  late BaseDeDatos bd;
  late int clienteId;
  late int servicioId;
  final ahora = DateTime(2030, 6, 20, 12);

  List<String> enCarpeta() => almacen.carpeta.existsSync()
      ? [for (final f in almacen.carpeta.listSync()) p.basename(f.path)]
      : [];

  Future<void> archivo(AdjuntosAlmacen a, String nombre) async {
    await a.carpeta.create(recursive: true);
    await File(p.join(a.carpeta.path, nombre)).writeAsBytes([1, 2, 3]);
  }

  // Cita que terminó hace [dias] días con una imagen [nombre].
  Future<int> citaConImagen(
    String nombre,
    EstadoCita estado,
    int dias, {
    bool crearArchivo = true,
  }) async {
    final fin = ahora.subtract(Duration(days: dias));
    final id = await insertarCitaDirecta(
      bd,
      clienteId: clienteId,
      servicioId: servicioId,
      inicio: fin.subtract(const Duration(hours: 1)),
      fin: fin,
      estado: Value(estado),
    );
    await insertarAdjuntos(bd, id, [nombre], ahora: ahora);
    if (crearArchivo) await archivo(almacen, nombre);
    return id;
  }

  Future<List<String>> filas() async => [
    for (final f in await bd.select(bd.citaAdjuntos).get()) f.archivo,
  ];

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('limpieza_test');
    almacen = AdjuntosAlmacen(Directory(p.join(tmp.path, 'base')));
    almacenAdjuntos = almacen;
    bd = BaseDeDatos(NativeDatabase.memory());
    clienteId = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    servicioId = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
  });

  tearDown(() async {
    await bd.close();
    await tmp.delete(recursive: true);
  });

  test('fechaBorradoImagenes suma 7 días al fin', () {
    expect(
      fechaBorradoImagenes(DateTime(2030, 1, 7, 11)),
      DateTime(2030, 1, 14, 11),
    );
  });

  group('limpieza automática', () {
    test(
      'borra filas y archivos de citas vencidas de cualquier estado',
      () async {
        await citaConImagen('a.jpg', EstadoCita.completada, 8);
        await citaConImagen('b.jpg', EstadoCita.cancelada, 8);
        await citaConImagen('c.jpg', EstadoCita.noAsistio, 8);
        await limpiarAdjuntos(bd, almacen, ahora: ahora);
        expect(await filas(), isEmpty);
        expect(enCarpeta(), isEmpty);
      },
    );

    test('conserva las que aún no cumplen el plazo', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 6);
      await citaConImagen('b.jpg', EstadoCita.cancelada, 6);
      await citaConImagen('c.jpg', EstadoCita.noAsistio, 6);
      await limpiarAdjuntos(bd, almacen, ahora: ahora);
      expect(await filas(), hasLength(3));
      expect(enCarpeta(), hasLength(3));
    });

    test('nunca limpia citas programadas', () async {
      await citaConImagen('a.jpg', EstadoCita.programada, 30);
      await limpiarAdjuntos(bd, almacen, ahora: ahora);
      expect(await filas(), ['a.jpg']);
      expect(enCarpeta(), ['a.jpg']);
    });

    test('borra archivos sueltos y conserva los referenciados', () async {
      await citaConImagen('ok.jpg', EstadoCita.completada, 1);
      await archivo(almacen, 'suelto.jpg');
      await limpiarAdjuntos(bd, almacen, ahora: ahora);
      expect(enCarpeta(), ['ok.jpg']);
      expect(await filas(), ['ok.jpg']);
    });

    test('un error de archivos no lanza', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 8);
      await limpiarAdjuntos(bd, _AlmacenQueFalla(almacen.base), ahora: ahora);
      expect(await filas(), isEmpty);
    });
  });

  group('respaldo con imágenes', () {
    Future<Map<String, dynamic>> exportar() =>
        exportarRespaldo(bd, versionApp: 't');

    test('exportar incluye citaAdjuntos', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 1);
      final r = await exportar();
      final lista = (r['tablas'] as Map)['citaAdjuntos'] as List;
      expect(lista, hasLength(1));
      expect((lista.first as Map)['archivo'], 'a.jpg');
    });

    test('misma tablet: conserva filas y archivos', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 1);
      await archivo(almacen, 'huerfano.jpg');
      final texto = respaldoATexto(await exportar());
      await importarRespaldo(bd, texto, almacen: almacen);
      expect(await filas(), ['a.jpg']);
      expect(enCarpeta(), ['a.jpg']);
    });

    test('tablet nueva: descarta filas', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 1);
      final texto = respaldoATexto(await exportar());
      final nueva = AdjuntosAlmacen(Directory(p.join(tmp.path, 'nueva')));
      await importarRespaldo(bd, texto, almacen: nueva);
      expect(await filas(), isEmpty);
      expect((await bd.select(bd.citas).get()), hasLength(1));
    });

    test('respaldo inválido no toca archivos', () async {
      await citaConImagen('a.jpg', EstadoCita.completada, 1);
      await archivo(almacen, 'otro.jpg');
      await expectLater(
        importarRespaldo(bd, 'no es json', almacen: almacen),
        throwsArgumentError,
      );
      final roto = jsonDecode(respaldoATexto(await exportar())) as Map;
      ((roto['tablas'] as Map)['clientes'] as List).add({'id': 99});
      await expectLater(
        importarRespaldo(bd, jsonEncode(roto), almacen: almacen),
        throwsArgumentError,
      );
      expect(enCarpeta()..sort(), ['a.jpg', 'otro.jpg']);
      expect(await filas(), ['a.jpg']);
    });

    test(
      'respaldo viejo sin citaAdjuntos se importa y borra archivos',
      () async {
        await citaConImagen('a.jpg', EstadoCita.completada, 1);
        final r = await exportar();
        (r['tablas'] as Map).remove('citaAdjuntos');
        await importarRespaldo(bd, respaldoATexto(r), almacen: almacen);
        expect(await filas(), isEmpty);
        expect(enCarpeta(), isEmpty);
        expect(await bd.select(bd.citas).get(), hasLength(1));
      },
    );
  });
}

class _AlmacenQueFalla extends AdjuntosAlmacen {
  _AlmacenQueFalla(super.base);

  @override
  Future<void> borrar(String nombre) =>
      throw const FileSystemException('bloqueado');

  @override
  Future<List<String>> nombres() =>
      throw const FileSystemException('bloqueado');
}
