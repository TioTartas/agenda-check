import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_nube.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/cache_imagenes.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/widgets/imagen_adjunta.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _json(Object? cuerpo, {int estado = 200, int? total}) =>
    http.Response(
      jsonEncode(cuerpo),
      estado,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        if (total != null) 'content-range': '*/$total',
      },
    );

void main() {
  late Directory tmp;
  late List<http.Request> peticiones;
  late BaseDeDatos bd;
  late SupabaseClient cliente;
  late DatosNube datos;
  // Comportamiento del servidor simulado.
  late int existentes;
  late http.Response Function() alSubir;
  late http.Response Function() alInsertar;
  late http.Response Function() alBorrarArchivo;

  final adjunto = CitaAdjunto(
    id: 9,
    citaId: 7,
    archivo: 'a.jpg',
    creadoEl: DateTime(2030),
  );

  bool esArchivo(http.Request r) => r.url.path.startsWith('/storage/v1/object');
  Iterable<http.Request> subidas() =>
      peticiones.where((r) => esArchivo(r) && r.method == 'POST');
  Iterable<http.Request> borradosDeArchivo() =>
      peticiones.where((r) => esArchivo(r) && r.method == 'DELETE');
  Iterable<http.Request> inserciones() => peticiones.where(
    (r) => r.url.path.endsWith('/cita_adjuntos') && r.method == 'POST',
  );

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adjuntos_nube_test');
    peticiones = [];
    existentes = 0;
    alSubir = () => _json({'Key': 'x', 'Id': 'y'});
    alInsertar = () => http.Response('', 201);
    alBorrarArchivo = () => _json([]);
    final mock = MockClient((r) async {
      peticiones.add(r);
      http.Response responder() {
        if (esArchivo(r)) {
          return switch (r.method) {
            'POST' => alSubir(),
            'DELETE' => alBorrarArchivo(),
            _ => http.Response.bytes([1, 2, 3], 200),
          };
        }
        if (r.url.path.endsWith('/rpc/crear_cita')) return _json(42);
        final fila = {
          'id': 9,
          'negocio_id': 5,
          'cita_id': 7,
          'archivo': 'a.jpg',
          'creado_el': '2030-01-01T00:00:00+00:00',
        };
        return switch (r.method) {
          'HEAD' => _json(null, total: existentes),
          'POST' => alInsertar(),
          _ => _json([fila]),
        };
      }

      final x = responder();
      return http.Response.bytes(
        x.bodyBytes,
        x.statusCode,
        request: r,
        headers: x.headers,
      );
    });
    cliente = SupabaseClient(
      'http://localhost:54321',
      'llave',
      httpClient: mock,
      postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
    );
    bd = BaseDeDatos(NativeDatabase.memory());
    datos = DatosNube(
      cliente: cliente,
      negocio: const NegocioActivo(
        id: 5,
        nombre: 'N',
        zonaHoraria: 'UTC',
        rol: 'dueno',
      ),
      baseLocal: bd,
      carpetaCache: tmp,
      escucharServidor: false,
    );
  });

  tearDown(() async {
    datos.cerrar();
    await CacheImagenes(tmp).cerrar();
    await cliente.dispose();
    await bd.close();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  Future<String> origen(String nombre, [List<int> bytes = const [7]]) async {
    final f = File(p.join(tmp.path, nombre));
    await f.writeAsBytes(bytes);
    return f.path;
  }

  List<File> enCache() => CacheImagenes(tmp).carpeta.existsSync()
      ? CacheImagenes(tmp).carpeta
            .listSync(recursive: true)
            .whereType<File>()
            .toList()
      : [];

  test('sube el archivo, guarda la fila y deja copia en la caché', () async {
    await datos.adjuntos.agregarAdjuntos(7, [await origen('f.jpg')]);
    final ruta = subidas().single.url.path;
    expect(
      ruta,
      matches(r'^/storage/v1/object/adjuntos/5/7/[A-Za-z0-9_-]+\.jpg$'),
    );
    final fila = jsonDecode(inserciones().single.body) as Map;
    expect(fila, {
      'negocio_id': 5,
      'cita_id': 7,
      'archivo': p.url.basename(ruta),
    });
    expect(p.basename(enCache().single.path), p.url.basename(ruta));
  });

  test('una imagen PNG se sube como .png', () async {
    final png = await origen('f.jpg', [0x89, 0x50, 0x4E, 0x47, 0]);
    await datos.adjuntos.agregarAdjuntos(7, [png]);
    expect(subidas().single.url.path, endsWith('.png'));
  });

  test('pasar de 5 imágenes no sube nada', () async {
    existentes = 4;
    await expectLater(
      datos.adjuntos.agregarAdjuntos(7, [
        await origen('a.jpg'),
        await origen('b.jpg'),
      ]),
      throwsA(isA<ErrorDatos>()),
    );
    expect(subidas(), isEmpty);
  });

  test('si una falla, dice cuántas se subieron', () async {
    var n = 0;
    alSubir = () => ++n == 1
        ? _json({'Key': 'x', 'Id': 'y'})
        : _json({'message': 'grande', 'statusCode': '413'}, estado: 413);
    await expectLater(
      datos.adjuntos.agregarAdjuntos(7, [
        await origen('a.jpg'),
        await origen('b.jpg'),
      ]),
      throwsA(
        isA<ErrorDatos>().having(
          (e) => e.message,
          'message',
          'Se subieron 1 de 2 imágenes. La imagen es demasiado grande.',
        ),
      ),
    );
    expect(inserciones(), hasLength(1));
  });

  test('si el servidor rechaza la fila se borra el archivo subido', () async {
    alInsertar = () => _json({'code': '42501', 'message': 'x'}, estado: 403);
    await expectLater(
      datos.adjuntos.agregarAdjuntos(7, [await origen('a.jpg')]),
      throwsA(isA<ErrorDatos>()),
    );
    expect(borradosDeArchivo(), hasLength(1));
    expect(enCache(), isEmpty);
  });

  test('con un fallo de red en la fila el archivo no se borra', () async {
    alInsertar = () => throw http.ClientException('cortado');
    await expectLater(
      datos.adjuntos.agregarAdjuntos(7, [await origen('a.jpg')]),
      throwsA(
        isA<ErrorDatos>().having((e) => e.esProblemaDeRed, 'red', isTrue),
      ),
    );
    expect(borradosDeArchivo(), isEmpty);
  });

  test('un fallo de red al subir se reconoce como tal', () async {
    alSubir = () => throw http.ClientException('cortado');
    await expectLater(
      datos.adjuntos.agregarAdjuntos(7, [await origen('a.jpg')]),
      throwsA(
        isA<ErrorDatos>().having((e) => e.esProblemaDeRed, 'red', isTrue),
      ),
    );
    expect(inserciones(), isEmpty);
  });

  test('descargar baja una sola vez y usa la ruta del negocio', () async {
    await Future.wait([
      datos.adjuntos.descargar(adjunto),
      datos.adjuntos.descargar(adjunto),
    ]);
    await datos.adjuntos.descargar(adjunto);
    expect(peticiones.single.url.path, endsWith('/adjuntos/5/7/a.jpg'));
    expect(await datos.adjuntos.archivo(adjunto).readAsBytes(), [1, 2, 3]);
  });

  test('quitar borra la fila, el archivo y la copia, aunque falle el '
      'borrado del archivo', () async {
    await datos.adjuntos.descargar(adjunto);
    alBorrarArchivo = () => _json({'message': 'x'}, estado: 500);
    await datos.adjuntos.quitarAdjunto(9);
    expect(jsonDecode(borradosDeArchivo().single.body), {
      'prefixes': ['5/7/a.jpg'],
    });
    expect(enCache(), isEmpty);
  });

  test('crear cita con imágenes: primero la cita y luego las sube', () async {
    final id = await datos.citas.crearCita(
      clienteId: 3,
      servicioIds: [1],
      inicio: DateTime(2030),
      imagenes: [await origen('a.jpg')],
    );
    expect(id, 42);
    expect(peticiones.first.url.path, endsWith('/rpc/crear_cita'));
    expect(subidas().single.url.path, contains('/adjuntos/5/42/'));
  });

  test('crear cita avisa si la cita quedó sin sus imágenes', () async {
    alSubir = () => _json({'message': 'x', 'statusCode': '500'}, estado: 500);
    await expectLater(
      datos.citas.crearCita(
        clienteId: 3,
        servicioIds: [1],
        inicio: DateTime(2030),
        imagenes: [await origen('a.jpg')],
      ),
      throwsA(
        isA<ErrorImagenesCita>().having(
          (e) => e.message,
          'message',
          startsWith('La cita se guardó, pero faltaron imágenes.'),
        ),
      ),
    );
  });

  test('cerrar borra la caché y ya no escribe en ella', () async {
    await datos.adjuntos.descargar(adjunto);
    expect(enCache(), hasLength(1));
    datos.cerrar();
    // La caché se borra sin que nadie la espere.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(enCache(), isEmpty);
    await datos.adjuntos.descargar(adjunto);
    expect(enCache(), isEmpty);
  });

  test('limpiarCache solo quita lo de hace más de 30 días', () async {
    await datos.adjuntos.descargar(adjunto);
    await CacheImagenes.limpiar(tmp);
    expect(enCache(), hasLength(1));
    await CacheImagenes.limpiar(
      tmp,
      ahora: DateTime.now().add(const Duration(days: 31)),
    );
    expect(enCache(), isEmpty);
  });

  testWidgets('ImagenAdjunta: si falla la descarga, tocar reintenta', (
    tester,
  ) async {
    final archivo = File(p.join(tmp.path, 'no_esta.png'));
    var intentos = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ImagenAdjunta(
          archivo: archivo,
          fit: BoxFit.cover,
          alFallar: const Text('rota'),
          descargar: (f) async {
            if (++intentos == 1) throw ErrorDatos('x');
            f.writeAsBytesSync(Uint8List(1));
          },
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    await tester.tap(find.text('rota'));
    await tester.pump();
    await tester.pump();
    expect(intentos, 2);
    expect(find.byType(Image), findsOneWidget);
  });
}
