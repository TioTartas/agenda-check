import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/cache_imagenes.dart';
import 'package:agenda_check/datos/datos_nube.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/widgets/logo_negocio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _json(Object? cuerpo, {int estado = 200}) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late Directory tmp;
  late List<http.Request> peticiones;
  late BaseDeDatos bd;
  late SupabaseClient cliente;
  late DatosNube datos;
  // Servidor simulado.
  String? version;
  late List<int> archivo;
  late bool sinRed;
  late bool sinArchivo;

  Iterable<http.Request> archivos(String metodo) => peticiones.where(
    (r) => r.url.path.startsWith('/storage/') && r.method == metodo,
  );

  DatosNube crear() => DatosNube(
    cliente: cliente,
    negocio: const NegocioActivo(
      id: 5,
      nombre: 'N',
      zonaHoraria: 'UTC',
      rol: 'dueno',
    ),
    baseLocal: bd,
    cache: CacheEnDisco(tmp),
    escucharServidor: false,
  );

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('logo_nube_test');
    peticiones = [];
    version = null;
    archivo = [1, 2, 3];
    sinRed = false;
    sinArchivo = false;
    final mock = MockClient((r) async {
      peticiones.add(r);
      if (sinRed) throw http.ClientException('cortado');
      http.Response responder() {
        if (r.url.path.startsWith('/storage/')) {
          if (r.method == 'GET') {
            return sinArchivo
                ? _json({
                    'statusCode': '404',
                    'error': 'not_found',
                    'message': 'Object not found',
                  }, estado: 400)
                : http.Response.bytes(archivo, 200);
          }
          return _json(r.method == 'DELETE' ? [] : {'Key': 'x', 'Id': 'y'});
        }
        switch (r.method) {
          case 'POST':
            version = (jsonDecode(r.body) as Map)['valor'] as String;
            return http.Response('', 201);
          case 'DELETE':
            version = null;
            return http.Response('', 204);
        }
        return _json([
          if (version != null) {'valor': version},
        ]);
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
    datos = crear();
  });

  tearDown(() async {
    datos.cerrar();
    await cliente.dispose();
    await bd.close();
    // La caché se borra sin esperar al cerrar: puede coincidir con esto.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('sin versión no hay logo y no se pide ningún archivo', () async {
    expect(await datos.logo.leerLogoNegocio(), isNull);
    expect(archivos('GET'), isEmpty);
  });

  test('baja el logo una vez por versión', () async {
    version = '10';
    expect(await datos.logo.leerLogoNegocio(), [1, 2, 3]);
    expect(await datos.logo.leerLogoNegocio(), [1, 2, 3]);
    expect(archivos('GET'), hasLength(1));
    expect(archivos('GET').single.url.path, endsWith('/logos/5/logo.png'));

    version = '11';
    archivo = [9];
    expect(await datos.logo.leerLogoNegocio(), [9]);
    expect(archivos('GET'), hasLength(2));
  });

  test('guardar reemplaza el archivo, cambia la versión y no lo vuelve a '
      'bajar', () async {
    await datos.logo.guardarLogoNegocio(Uint8List.fromList([7, 7]));
    final subida = archivos('POST').single;
    expect(subida.url.path, endsWith('/logos/5/logo.png'));
    expect(subida.headers['x-upsert'], 'true');
    expect(version, matches(r'^[0-9]{1,20}$'));
    expect(await datos.logo.leerLogoNegocio(), [7, 7]);
    expect(archivos('GET'), isEmpty);
  });

  test('si no se pudo subir, la versión no cambia', () async {
    version = '10';
    sinRed = true;
    await expectLater(
      datos.logo.guardarLogoNegocio(Uint8List.fromList([7])),
      throwsA(
        isA<ErrorDatos>().having((e) => e.esProblemaDeRed, 'red', isTrue),
      ),
    );
    expect(version, '10');
  });

  test('quitar borra la versión, el archivo y la copia', () async {
    await datos.logo.guardarLogoNegocio(Uint8List.fromList([7]));
    await datos.logo.quitarLogoNegocio();
    expect(version, isNull);
    expect(archivos('DELETE'), hasLength(1));
    expect(await datos.logo.leerLogoNegocio(), isNull);
    sinRed = true;
    final otra = crear();
    await expectLater(otra.logo.verLogoNegocio().first, throwsA(anything));
  });

  test('versión sin archivo en el servidor: sin logo', () async {
    version = '10';
    sinArchivo = true;
    expect(await datos.logo.leerLogoNegocio(), isNull);
  });

  test('ver entrega la copia del equipo aunque no haya red', () async {
    version = '10';
    await datos.logo.leerLogoNegocio();
    sinRed = true;
    // Como al volver a abrir la app.
    final emitidos = <Uint8List?>[];
    final sub = crear().logo.verLogoNegocio().listen(
      emitidos.add,
      onError: (Object _) {},
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await sub.cancel();
    expect(emitidos, [
      [1, 2, 3],
    ]);
  });

  test('el logo local precargado no se muestra en la nube', () async {
    final locales = DatosLocales(bd);
    await locales.logo.guardarLogoNegocio(Uint8List.fromList([4]));
    await precargarLogo(locales);
    expect(logoConocido(locales), [4]);
    expect(logoConocido(datos), isNull);
  });
}
