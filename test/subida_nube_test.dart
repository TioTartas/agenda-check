import 'dart:async';
import 'dart:convert';

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/contexto_nube.dart';
import 'package:agenda_check/datos/cache_imagenes.dart';
import 'package:agenda_check/datos/datos_nube.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/nube_subida.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/datos/subida_respaldo.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _negocio = NegocioActivo(
  id: 5,
  nombre: 'Mi negocio',
  zonaHoraria: 'America/Mexico_City',
  rol: 'dueno',
);

String _respaldo(List<Map<String, dynamic>> citas) => jsonEncode({
  'app': 'AgendaCheck',
  'formato': 1,
  'versionApp': '1.0',
  'versionBaseDeDatos': 8,
  'creadoEl': '2026-03-11T11:00:00.000',
  'tablas': {
    'ajustes': [
      {'clave': 'nombre_negocio', 'valor': 'Estudio Luna'},
    ],
    'clientes': [
      {
        'id': 1,
        'nombre': 'Ana',
        'telefono': null,
        'cumpleanos': null,
        'notas': null,
        'fidelidadDesde': null,
        'promocionId': null,
        'creadaEn': '2026-01-01T10:00:00.000',
      },
    ],
    'citas': citas,
  },
});

Map<String, dynamic> _cita(int id, String inicio, String fin) => {
  'id': id,
  'clienteId': 1,
  'inicio': inicio,
  'fin': fin,
  'estado': 'programada',
  'notas': null,
};

SubidaPreparada _preparada({bool encimadas = false}) => prepararSubida(
  _respaldo([
    _cita(1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
    _cita(
      2,
      encimadas ? '2026-03-11T10:30:00.000' : '2026-03-11T11:00:00.000',
      '2026-03-11T12:00:00.000',
    ),
  ]),
  versionBaseDeDatosActual: 8,
);

http.Response _json(Object? cuerpo, {int estado = 200}) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _conteosBuenos = {
  'servicios': 0,
  'horarios_base': 0,
  'bloqueos': 0,
  'promociones': 0,
  'clientes': 1,
  'citas': 2,
  'cita_servicios': 0,
  'premios': 0,
};

void main() {
  late List<http.Request> peticiones;
  late Future<http.Response> Function(http.Request) responder;
  late SupabaseClient cliente;
  late BaseDeDatos bd;
  late AvisosCambios avisos;
  late DatosNube datos;

  setUp(() {
    peticiones = [];
    responder = (_) async => _json(_conteosBuenos);
    cliente = SupabaseClient(
      'http://localhost:54321',
      'llave',
      httpClient: MockClient((r) async {
        peticiones.add(r);
        final respuesta = await responder(r);
        return http.Response.bytes(
          respuesta.bodyBytes,
          respuesta.statusCode,
          request: r,
          headers: respuesta.headers,
        );
      }),
      postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
    );
    bd = BaseDeDatos(NativeDatabase.memory());
    avisos = AvisosCambios(espera: const Duration(milliseconds: 10));
    datos = DatosNube(
      cliente: cliente,
      negocio: _negocio,
      baseLocal: bd,
      cache: CacheEnMemoria(),
      escucharServidor: false,
      avisos: avisos,
      tiempoSubida: const Duration(milliseconds: 200),
    );
  });

  tearDown(() async {
    datos.cerrar();
    await cliente.dispose();
    await bd.close();
  });

  test('DatosNube ofrece la subida', () {
    expect(datos.subida, isA<SubidaNube>());
    expect(SubidaNube.tiempoSubida, const Duration(seconds: 60));
  });

  test('llama a importar_respaldo con el negocio y los datos', () async {
    final s = _preparada();
    await datos.subida.subir(s);
    expect(peticiones, hasLength(1));
    final r = peticiones.single;
    expect(r.method, 'POST');
    expect(r.url.path, '/rest/v1/rpc/importar_respaldo');
    final cuerpo = jsonDecode(r.body) as Map<String, dynamic>;
    expect(cuerpo.keys.toSet(), {'p_negocio_id', 'p_datos'});
    expect(cuerpo['p_negocio_id'], 5);
    final d = cuerpo['p_datos'] as Map<String, dynamic>;
    expect(d['nombre'], 'Estudio Luna');
    expect((d['citas'] as List), hasLength(2));
    expect((d['citas'] as List).first['cliente_id'], 1);
    expect((d['clientes'] as List).single['nombre'], 'Ana');
    expect(d, jsonDecode(jsonEncode(s.datos)));
  });

  test('avisa de todas las tablas que cambian', () async {
    final lecturas = <String, int>{};
    final subs = <StreamSubscription<int>>[];
    for (final t in SubidaNube.tablasAfectadas) {
      subs.add(
        avisos
            .ver<int>('prueba_$t', {
              t,
            }, () async => lecturas[t] = (lecturas[t] ?? 0) + 1)
            .listen((_) {}),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(lecturas.values, everyElement(1));
    expect(SubidaNube.tablasAfectadas, {
      'negocios',
      'ajustes',
      'servicios',
      'horarios_base',
      'bloqueos',
      'promociones',
      'clientes',
      'citas',
      'cita_servicios',
      'premios',
    });

    await datos.subida.subir(_preparada());
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(lecturas.values, everyElement(2));
    for (final s in subs) {
      await s.cancel();
    }
  });

  test('un error P0001 muestra su detalle', () async {
    responder = (_) async => http.Response(
      jsonEncode({
        'code': 'P0001',
        'message': 'negocio_no_vacio',
        'details': 'Este negocio ya tiene datos. El respaldo solo se puede subir a un negocio vacío.',
        'hint': null,
      }),
      400,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(
        isA<ErrorDatos>().having(
          (e) => e.message,
          'message',
          'Este negocio ya tiene datos. El respaldo solo se puede subir a un negocio vacío.',
        ),
      ),
    );
  });

  test('sin red es un problema de red', () async {
    responder = (_) async => throw http.ClientException('sin red');
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(
        isA<ErrorDatos>().having((e) => e.esProblemaDeRed, 'red', isTrue),
      ),
    );
  });

  test('sin respuesta a tiempo: error de red y se avisa para releer', () async {
    responder = (_) => Completer<http.Response>().future;
    var lecturas = 0;
    final sub = avisos
        .ver<int>('prueba', {'clientes'}, () async => ++lecturas)
        .listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(lecturas, 1);
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(
        isA<ErrorDatos>()
            .having((e) => e.esProblemaDeRed, 'red', isTrue)
            .having(
              (e) => e.message,
              'message',
              ContextoNube.textoSinRespuesta,
            ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(lecturas, 2);
    await sub.cancel();
  });

  test('si los conteos devueltos no cuadran es un error claro', () async {
    responder = (_) async => _json({..._conteosBuenos, 'citas': 1});
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(
        isA<ErrorDatos>().having(
          (e) => e.message,
          'message',
          SubidaNube.textoConteosDistintos,
        ),
      ),
    );
    responder = (_) async => _json({'clientes': 1});
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(isA<ErrorDatos>()),
    );
    responder = (_) async => _json([1, 2]);
    await expectLater(
      datos.subida.subir(_preparada()),
      throwsA(isA<ErrorDatos>()),
    );
  });

  test('con citas encimadas no llama al servidor', () async {
    final s = _preparada(encimadas: true);
    expect(s.hayEncimadas, isTrue);
    await expectLater(
      datos.subida.subir(s),
      throwsA(
        isA<ErrorDatos>().having(
          (e) => e.message,
          'message',
          textoCitasEncimadasSubida,
        ),
      ),
    );
    expect(peticiones, isEmpty);
  });
}
