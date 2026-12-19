import 'dart:async';
import 'dart:convert';

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/contexto_nube.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _json(Object? cuerpo) => http.Response(
  jsonEncode(cuerpo),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

String _base64Url(Object o) =>
    base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');

// JWT sin firma real: el cliente solo lee el contenido.
String _jwt() {
  final exp = DateTime.now().add(const Duration(hours: 1));
  return '${_base64Url({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${_base64Url({'sub': 'u1', 'exp': exp.millisecondsSinceEpoch ~/ 1000})}.'
      'firma';
}

void main() {
  group('tiempo límite de ContextoNube', () {
    late SupabaseClient cliente;
    late AvisosCambios avisos;
    late ContextoNube contexto;

    setUp(() {
      cliente = SupabaseClient(
        'http://localhost:54321',
        'llave',
        httpClient: MockClient((r) async => _json([])),
      );
      avisos = AvisosCambios(espera: const Duration(milliseconds: 10));
      contexto = ContextoNube(
        cliente: cliente,
        negocioId: 5,
        avisos: avisos,
        tiempoLectura: const Duration(milliseconds: 40),
        tiempoEscritura: const Duration(milliseconds: 40),
      );
    });

    tearDown(() async {
      avisos.cerrar();
      await cliente.dispose();
    });

    test('una lectura sin respuesta da el error de red habitual', () async {
      final nunca = Completer<int>();
      await expectLater(
        contexto.proteger(() => nunca.future),
        throwsA(
          isA<ErrorDatos>()
              .having((e) => e.esProblemaDeRed, 'esProblemaDeRed', isTrue)
              .having((e) => e.message, 'message', contains('Sin conexión')),
        ),
      );
    });

    test('una lectura que responde a tiempo no falla', () async {
      expect(await contexto.proteger(() async => 3), 3);
    });

    test(
      'una escritura sin respuesta avisa a las tablas para releer',
      () async {
        var lecturas = 0;
        final sub = avisos
            .ver('clientes', {'clientes'}, () async => ++lecturas)
            .listen((_) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(lecturas, 1);

        final nunca = Completer<void>();
        await expectLater(
          contexto.escribir({'clientes'}, () => nunca.future),
          throwsA(
            isA<ErrorDatos>()
                .having((e) => e.esProblemaDeRed, 'esProblemaDeRed', isTrue)
                .having(
                  (e) => e.message,
                  'message',
                  'No hubo respuesta del servidor. Revisa si el cambio se '
                      'guardó antes de repetirlo.',
                ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(lecturas, 2);
        await sub.cancel();
      },
    );

    test('una escritura que falla sin timeout no avisa', () async {
      var lecturas = 0;
      final sub = avisos
          .ver('clientes', {'clientes'}, () async => ++lecturas)
          .listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await expectLater(
        contexto.escribir({'clientes'}, () async => throw ErrorDatos('x')),
        throwsA(isA<ErrorDatos>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(lecturas, 1);
      await sub.cancel();
    });
  });

  test(
    'misNegocios pide los negocios en orden ascendente por nombre',
    () async {
      final peticiones = <http.Request>[];
      final clienteHttp = MockClient((r) async {
        peticiones.add(r);
        final respuesta = switch (r.url.path) {
          '/auth/v1/token' => _json({
            'access_token': _jwt(),
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': {
              'id': 'u1',
              'aud': 'authenticated',
              'email': 'ana@ejemplo.com',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
              'created_at': '2026-01-01T00:00:00Z',
            },
          }),
          '/rest/v1/miembros' => _json([
            {'negocio_id': 1, 'rol': 'dueno'},
          ]),
          '/rest/v1/negocios' => _json([
            {'id': 1, 'nombre': 'Ana', 'zona_horaria': 'UTC'},
          ]),
          _ => _json([]),
        };
        return http.Response.bytes(
          respuesta.bodyBytes,
          respuesta.statusCode,
          request: r,
          headers: respuesta.headers,
        );
      });
      final cliente = SupabaseClient(
        'http://localhost:54321',
        'llave',
        httpClient: clienteHttp,
        postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
      );
      addTearDown(cliente.dispose);
      final sesion = SesionSupabase(cliente);
      await sesion.entrar('ana@ejemplo.com', 'secreta123');

      final negocios = await sesion.misNegocios();
      expect(negocios.single.nombre, 'Ana');
      final consulta = peticiones.lastWhere(
        (r) => r.url.path == '/rest/v1/negocios',
      );
      expect(consulta.url.queryParameters['order'], startsWith('nombre.asc'));
    },
  );
}
