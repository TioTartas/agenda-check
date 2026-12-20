import 'dart:async';
import 'dart:convert';

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/cache_imagenes.dart';
import 'package:agenda_check/datos/datos_nube.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/datos/tablas.dart';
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

// Servidor simulado: guarda cada petición y responde con [responder].
class _Servidor {
  final peticiones = <http.Request>[];
  http.Response Function(http.Request) responder = (_) => json([]);

  late final MockClient clienteHttp = MockClient((r) async {
    peticiones.add(r);
    final respuesta = responder(r);
    return http.Response.bytes(
      respuesta.bodyBytes,
      respuesta.statusCode,
      request: r,
      headers: respuesta.headers,
    );
  });

  static http.Response json(Object? cuerpo, {int estado = 200}) =>
      http.Response(
        jsonEncode(cuerpo),
        estado,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  static http.Response error(String codigo, {String? details}) => json({
    'code': codigo,
    'message': 'x',
    'details': details,
    'hint': null,
  }, estado: 400);

  http.Request get ultima => peticiones.last;

  Map<String, dynamic> get cuerpoUltima =>
      jsonDecode(ultima.body) as Map<String, dynamic>;

  int llamadas(String ruta) =>
      peticiones.where((p) => p.url.path.endsWith(ruta)).length;
}

Map<String, dynamic> _promocionJson({
  int id = 7,
  String tipo = 'servicioGratis',
  int? descuento,
}) => {
  'id': id,
  'negocio_id': 5,
  'nombre': 'Lealtad $id',
  'visitas_necesarias': 10,
  'tipo_premio': tipo,
  'descuento_porcentaje': descuento,
  'activa': true,
  'creada_en': '2026-01-01T00:00:00+00:00',
};

Map<String, dynamic> _clienteJson(int id) => {
  'id': id,
  'negocio_id': 5,
  'nombre': 'Cliente $id',
  'telefono': null,
  'cumpleanos': null,
  'notas': null,
  'fidelidad_desde': null,
  'promocion_id': null,
  'creada_en': '2026-01-01T00:00:00+00:00',
};

Map<String, dynamic> _premioJson(
  int id, {
  int cliente = 3,
  int promocion = 7,
  required String ganado,
  String? reclamado,
  int? citaGanada,
  int? citaReclamo,
}) => {
  'id': id,
  'negocio_id': 5,
  'cliente_id': cliente,
  'promocion_id': promocion,
  'ganado_el': ganado,
  'cita_ganada_id': citaGanada,
  'ciclo_desde_anterior': null,
  'reclamado_el': reclamado,
  'cita_reclamo_id': citaReclamo,
};

Map<String, dynamic> _citaJson(int id) => {
  'id': id,
  'negocio_id': 5,
  'cliente_id': 3,
  'inicio': '2030-12-23T16:00:00+00:00',
  'fin': '2030-12-23T17:00:00+00:00',
  'estado': 'completada',
  'notas': null,
};

Map<String, dynamic> _resumenJson({int visitas = 2, bool promocion = true}) => {
  'visitas': visitas,
  'ultima_visita': '2030-12-23T16:00:00+00:00',
  'contando_desde': '2030-12-01T06:00:00+00:00',
  'favoritos': [
    {
      'servicio': {
        'id': 1,
        'negocio_id': 5,
        'nombre': 'Corte',
        'duracion_minutos': 30,
        'precio': 150,
        'activo': true,
      },
      'veces': 3,
    },
    {
      'servicio': {
        'id': 2,
        'negocio_id': 5,
        'nombre': 'Barba',
        'duracion_minutos': 15,
        'precio': null,
        'activo': false,
      },
      'veces': 1,
    },
  ],
  'promocion': promocion ? _promocionJson() : null,
  'premios_pendientes': 1,
};

void main() {
  late _Servidor servidor;
  late SupabaseClient cliente;
  late BaseDeDatos bd;
  late DatosNube datos;

  setUp(() {
    servidor = _Servidor();
    cliente = SupabaseClient(
      'http://localhost:54321',
      'llave',
      httpClient: servidor.clienteHttp,
      postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
    );
    bd = BaseDeDatos(NativeDatabase.memory());
    datos = DatosNube(
      cliente: cliente,
      negocio: _negocio,
      baseLocal: bd,
      cache: CacheEnMemoria(),
      escucharServidor: false,
      avisos: AvisosCambios(espera: const Duration(milliseconds: 10)),
    );
  });

  tearDown(() async {
    datos.cerrar();
    await cliente.dispose();
    await bd.close();
  });

  Future<void> esperarAvisos() =>
      Future<void>.delayed(const Duration(milliseconds: 80));

  group('resumen y visitas', () {
    test('verFidelidad: rpc y mapeo con promoción y favoritos', () async {
      servidor.responder = (_) => _Servidor.json(_resumenJson());
      final r = await datos.fidelidad.verFidelidad(3).first;
      expect(servidor.ultima.url.path, '/rest/v1/rpc/resumen_fidelidad');
      expect(servidor.cuerpoUltima, {'p_negocio_id': 5, 'p_cliente_id': 3});
      expect(r.visitas, 2);
      expect(r.meta, 10);
      expect(r.faltan, 8);
      expect(r.premiosPendientes, 1);
      expect(r.promocion!.nombre, 'Lealtad 7');
      expect(r.ultimaVisita!.toUtc(), DateTime.utc(2030, 12, 23, 16));
      expect(r.contandoDesde!.toUtc(), DateTime.utc(2030, 12, 1, 6));
      expect(
        [for (final f in r.favoritos) f.servicio.nombre],
        ['Corte', 'Barba'],
      );
      expect([for (final f in r.favoritos) f.veces], [3, 1]);
      expect(r.favoritos.first.servicio.precio, 150.0);
      expect(r.favoritos.last.servicio.precio, isNull);
    });

    test('verFidelidad: sin promoción ni historial', () async {
      servidor.responder = (_) => _Servidor.json({
        'visitas': 0,
        'ultima_visita': null,
        'contando_desde': null,
        'favoritos': [],
        'promocion': null,
        'premios_pendientes': 0,
      });
      final r = await datos.fidelidad.verFidelidad(3).first;
      expect(r.visitas, 0);
      expect(r.promocion, isNull);
      expect(r.meta, isNull);
      expect(r.faltan, isNull);
      expect(r.ultimaVisita, isNull);
      expect(r.contandoDesde, isNull);
      expect(r.favoritos, isEmpty);
    });

    test('verVisitasPorCliente: rpc y meta nula', () async {
      servidor.responder = (_) => _Servidor.json([
        {'cliente_id': 3, 'visitas': 4, 'meta': 10},
        {'cliente_id': 8, 'visitas': 1, 'meta': null},
      ]);
      final mapa = await datos.fidelidad.verVisitasPorCliente().first;
      expect(servidor.ultima.url.path, '/rest/v1/rpc/visitas_por_cliente');
      expect(servidor.cuerpoUltima, {'p_negocio_id': 5});
      expect(mapa, {3: (visitas: 4, meta: 10), 8: (visitas: 1, meta: null)});
    });

    test('un error del servidor llega como ErrorDatos', () async {
      servidor.responder = (_) =>
          _Servidor.error('P0001', details: 'No tienes acceso a este negocio.');
      await expectLater(
        datos.fidelidad.leerFidelidad(3),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'No tienes acceso a este negocio.',
          ),
        ),
      );
    });
  });

  group('premios', () {
    test('verPremios: filtros y orden (pendientes, fecha e id desc)', () async {
      servidor.responder = (_) => _Servidor.json([
        _premioJson(
          1,
          ganado: '2030-12-01T10:00:00+00:00',
          reclamado: '2030-12-05T10:00:00+00:00',
          citaReclamo: 20,
        ),
        _premioJson(2, ganado: '2030-12-01T10:00:00+00:00'),
        _premioJson(3, ganado: '2030-12-02T10:00:00+00:00'),
        _premioJson(
          4,
          ganado: '2030-12-03T10:00:00+00:00',
          reclamado: '2030-12-06T10:00:00+00:00',
          citaReclamo: 21,
        ),
        _premioJson(5, ganado: '2030-12-01T10:00:00+00:00'),
      ]);
      final lista = await datos.fidelidad.verPremios(3).first;
      expect([for (final p in lista) p.id], [3, 5, 2, 4, 1]);
      expect(lista.last.citaReclamoId, 20);
      expect(lista.last.reclamadoEl!.toUtc(), DateTime.utc(2030, 12, 5, 10));
      final r = servidor.ultima;
      expect(r.url.path, '/rest/v1/premios');
      expect(r.url.queryParameters['negocio_id'], 'eq.5');
      expect(r.url.queryParameters['cliente_id'], 'eq.3');
      expect(r.url.queryParameters['order'], 'id.asc.nullslast');
    });

    test('leerPremios lee directo al servidor', () async {
      servidor.responder = (_) =>
          _Servidor.json([_premioJson(2, ganado: '2030-12-01T10:00:00+00:00')]);
      expect((await datos.fidelidad.leerPremios(3)).single.id, 2);
      expect(servidor.ultima.url.path, '/rest/v1/premios');
    });

    test('verPremiosPendientes: filtros, orden y agrupación', () async {
      servidor.responder = (_) => _Servidor.json([
        {
          ..._premioJson(1, ganado: '2030-12-01T10:00:00+00:00'),
          'clientes': _clienteJson(3),
          'promociones': _promocionJson(id: 7),
        },
        {
          ..._premioJson(
            2,
            cliente: 4,
            promocion: 8,
            ganado: '2030-12-02T10:00:00+00:00',
          ),
          'clientes': _clienteJson(4),
          'promociones': _promocionJson(
            id: 8,
            tipo: 'descuento',
            descuento: 20,
          ),
        },
        {
          ..._premioJson(3, promocion: 8, ganado: '2030-12-03T10:00:00+00:00'),
          'clientes': _clienteJson(3),
          'promociones': _promocionJson(
            id: 8,
            tipo: 'descuento',
            descuento: 20,
          ),
        },
        {
          ..._premioJson(4, ganado: '2030-12-04T10:00:00+00:00'),
          'clientes': _clienteJson(3),
          'promociones': _promocionJson(id: 7),
        },
      ]);
      final lista = await datos.fidelidad.verPremiosPendientes().first;
      expect(lista, hasLength(2));
      expect(lista.first.cliente.id, 3);
      expect(lista.first.pendientes, 3);
      expect(lista.first.descripcion, '1 servicio gratis · 20% de descuento');
      expect(lista.first.ganadoDesde.toUtc(), DateTime.utc(2030, 12, 1, 10));
      expect(lista.last.cliente.id, 4);
      expect(lista.last.pendientes, 1);
      expect(lista.last.descripcion, '20% de descuento');

      final r = servidor.ultima;
      expect(r.url.path, '/rest/v1/premios');
      final q = r.url.queryParameters;
      expect(q['negocio_id'], 'eq.5');
      expect(q['reclamado_el'], 'is.null');
      expect(q['order'], 'ganado_el.asc.nullslast,id.asc.nullslast');
      expect(q['select'], contains('clientes(*)'));
      expect(q['select'], contains('promociones(*)'));
    });

    test('citasParaReclamar: quita las que ganaron o reclamaron', () async {
      servidor.responder = (r) {
        if (r.url.path.endsWith('/citas')) {
          return _Servidor.json([_citaJson(10), _citaJson(11), _citaJson(12)]);
        }
        return _Servidor.json([
          {'id': 1, 'cita_ganada_id': 10, 'cita_reclamo_id': null},
          {'id': 2, 'cita_ganada_id': null, 'cita_reclamo_id': 11},
        ]);
      };
      final lista = await datos.fidelidad.citasParaReclamar(3);
      expect([for (final c in lista) c.id], [12]);
      final citas = servidor.peticiones.firstWhere(
        (p) => p.url.path.endsWith('/citas'),
      );
      final q = citas.url.queryParameters;
      expect(q['negocio_id'], 'eq.5');
      expect(q['cliente_id'], 'eq.3');
      expect(q['estado'], 'eq.completada');
      expect(q['order'], 'inicio.desc.nullslast,id.asc.nullslast');
      final premios = servidor.peticiones.firstWhere(
        (p) => p.url.path.endsWith('/premios'),
      );
      expect(premios.url.queryParameters['negocio_id'], 'eq.5');
      expect(premios.url.queryParameters['cliente_id'], 'eq.3');
    });

    test('reclamarPremio: parámetros y errores del servidor', () async {
      servidor.responder = (_) => _Servidor.json(null);
      await datos.fidelidad.reclamarPremio(4, 12);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/reclamar_premio');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_premio_id': 4,
        'p_cita_id': 12,
      });

      servidor.responder = (_) =>
          _Servidor.error('P0001', details: 'El premio ya fue reclamado.');
      await expectLater(
        datos.fidelidad.reclamarPremio(4, 12),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'El premio ya fue reclamado.',
          ),
        ),
      );
    });
  });

  group('qué se relee', () {
    // Responde cada ruta con algo válido y vacío.
    void servidorVacio() {
      servidor.responder = (r) {
        final ruta = r.url.path;
        if (ruta.endsWith('/resumen_fidelidad')) {
          return _Servidor.json(_resumenJson());
        }
        if (ruta.contains('/rpc/') && !ruta.endsWith('/visitas_por_cliente')) {
          return _Servidor.json(null);
        }
        return _Servidor.json([]);
      };
    }

    Future<List<StreamSubscription<Object?>>> escuchar() async {
      final subs = <StreamSubscription<Object?>>[
        datos.fidelidad.verFidelidad(3).listen((_) {}),
        datos.fidelidad.verVisitasPorCliente().listen((_) {}),
        datos.fidelidad.verPremios(3).listen((_) {}),
      ];
      await esperarAvisos();
      expect(servidor.llamadas('/resumen_fidelidad'), 1);
      expect(servidor.llamadas('/visitas_por_cliente'), 1);
      expect(servidor.llamadas('/premios'), 1);
      return subs;
    }

    test('marcarEstado relee resumen, visitas y premios', () async {
      servidorVacio();
      final subs = await escuchar();
      await datos.citas.marcarEstado(7, EstadoCita.completada);
      await esperarAvisos();
      expect(servidor.llamadas('/resumen_fidelidad'), 2);
      expect(servidor.llamadas('/visitas_por_cliente'), 2);
      expect(servidor.llamadas('/premios'), 2);
      for (final s in subs) {
        await s.cancel();
      }
    });

    test('reclamarPremio relee premios y visitas', () async {
      servidorVacio();
      final subs = await escuchar();
      await datos.fidelidad.reclamarPremio(4, 12);
      await esperarAvisos();
      expect(servidor.llamadas('/visitas_por_cliente'), 2);
      expect(servidor.llamadas('/premios'), 2);
      for (final s in subs) {
        await s.cancel();
      }
    });

    test('editarPromocion relee las visitas (metas y premios)', () async {
      servidorVacio();
      final subs = await escuchar();
      await datos.promociones.editarPromocion(
        7,
        nombre: 'Nueva',
        visitasNecesarias: 2,
        tipoPremio: TipoPremio.servicioGratis,
      );
      await esperarAvisos();
      expect(servidor.llamadas('/visitas_por_cliente'), 2);
      expect(servidor.llamadas('/premios'), 2);
      for (final s in subs) {
        await s.cancel();
      }
    });

    test('suscribir relee visitas y premios; reiniciar, visitas', () async {
      servidorVacio();
      final subs = await escuchar();
      await datos.fidelidad.reiniciarContador(3);
      await esperarAvisos();
      expect(servidor.llamadas('/visitas_por_cliente'), 2);
      expect(servidor.llamadas('/premios'), 1);
      await datos.fidelidad.suscribir(3, 7, conservarVisitas: true);
      await esperarAvisos();
      expect(servidor.llamadas('/visitas_por_cliente'), 3);
      expect(servidor.llamadas('/premios'), 2);
      for (final s in subs) {
        await s.cancel();
      }
    });

    test('leerFidelidad justo después de marcarEstado trae lo nuevo', () async {
      var visitas = 0;
      servidor.responder = (r) {
        if (r.url.path.endsWith('/resumen_fidelidad')) {
          visitas++;
          return _Servidor.json(_resumenJson(visitas: visitas));
        }
        return _Servidor.json(null);
      };
      final sub = datos.fidelidad.verFidelidad(3).listen((_) {});
      await esperarAvisos();
      await datos.citas.marcarEstado(7, EstadoCita.completada);
      // El valor guardado de la consulta viva todavía es el viejo...
      expect((await datos.fidelidad.verFidelidad(3).first).visitas, 1);
      // ...y la lectura fresca va al servidor.
      expect((await datos.fidelidad.leerFidelidad(3)).visitas, 2);
      await sub.cancel();
    });
  });
}
