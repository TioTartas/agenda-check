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

  Iterable<http.Request> get lecturas =>
      peticiones.where((p) => p.method == 'GET');
}

Map<String, dynamic> _clienteJson() => {
  'id': 3,
  'negocio_id': 5,
  'nombre': 'Ana',
  'telefono': '555',
  'cumpleanos': null,
  'notas': null,
  'fidelidad_desde': null,
  'promocion_id': null,
  'creada_en': '2026-01-01T00:00:00+00:00',
};

Map<String, dynamic> _citaJson({
  int id = 7,
  String inicio = '2030-12-23T16:00:00+00:00',
  String fin = '2030-12-23T17:30:00+00:00',
  String estado = 'programada',
}) => {
  'id': id,
  'negocio_id': 5,
  'cliente_id': 3,
  'inicio': inicio,
  'fin': fin,
  'estado': estado,
  'notas': 'Llega tarde',
  'clientes': _clienteJson(),
  // Desordenados a propósito: el orden lo da la columna "orden".
  'cita_servicios': [
    {
      'servicio_id': 12,
      'orden': 1,
      'duracion_minutos': 30,
      'precio': null,
      'servicios': {'nombre': 'Barba'},
    },
    {
      'servicio_id': 11,
      'orden': 0,
      'duracion_minutos': 60,
      'precio': 150.5,
      'servicios': {'nombre': 'Corte'},
    },
  ],
};

Map<String, dynamic> _premioJson() => {
  'id': 4,
  'negocio_id': 5,
  'cliente_id': 3,
  'promocion_id': 2,
  'ganado_el': '2030-12-23T16:00:00+00:00',
  'cita_ganada_id': 7,
  'ciclo_desde_anterior': null,
  'reclamado_el': null,
  'cita_reclamo_id': null,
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

  group('lecturas', () {
    test('verCitasEntre: filtros, orden, select y mapeo', () async {
      servidor.responder = (_) => _Servidor.json([_citaJson()]);
      final desde = DateTime.utc(2030, 12, 23, 6);
      final hasta = DateTime.utc(2030, 12, 24, 6);
      final lista = await datos.citas.verCitasEntre(desde, hasta).first;

      final r = servidor.ultima;
      expect(r.method, 'GET');
      expect(r.url.path, '/rest/v1/citas');
      final q = r.url.queryParametersAll;
      expect(q['negocio_id'], ['eq.5']);
      expect(q['inicio'], [
        'gte.2030-12-23T06:00:00.000Z',
        'lt.2030-12-24T06:00:00.000Z',
      ]);
      expect(q['order'], ['inicio.asc.nullslast,id.asc.nullslast']);
      expect(q['estado'], isNull);
      expect(q['select']!.single, contains('clientes(*)'));
      expect(
        q['select']!.single,
        contains(
          'cita_servicios(servicio_id,orden,duracion_minutos,precio,'
          'servicios(nombre))',
        ),
      );

      final d = lista.single;
      expect(d.cita.id, 7);
      expect(d.cita.clienteId, 3);
      expect(d.cita.estado, EstadoCita.programada);
      expect(d.cita.notas, 'Llega tarde');
      expect(d.cita.inicio.isUtc, isFalse);
      expect(d.cita.inicio.toUtc(), DateTime.utc(2030, 12, 23, 16));
      expect(d.cita.fin.toUtc(), DateTime.utc(2030, 12, 23, 17, 30));
      expect(d.nombre, 'Ana');
      expect(d.nombresServicios, ['Corte', 'Barba']);
      expect([for (final s in d.servicios) s.servicioId], [11, 12]);
      expect(d.servicios.first.duracionMinutos, 60);
      expect(d.servicios.first.precio, 150.5);
      expect(d.servicios.last.precio, isNull);
    });

    test(
      'verCitasDeCliente: filtra por cliente y la más reciente primero',
      () async {
        servidor.responder = (_) =>
            _Servidor.json([_citaJson(estado: 'noAsistio')]);
        final lista = await datos.citas.verCitasDeCliente(3).first;
        expect(lista.single.cita.estado, EstadoCita.noAsistio);
        final q = servidor.ultima.url.queryParametersAll;
        expect(servidor.ultima.url.path, '/rest/v1/citas');
        expect(q['negocio_id'], ['eq.5']);
        expect(q['cliente_id'], ['eq.3']);
        expect(q['order'], ['inicio.desc.nullslast,id.asc.nullslast']);
        expect(q['select']!.single, contains('clientes(*)'));
      },
    );

    test('verCita: por id y null si no existe', () async {
      servidor.responder = (_) => _Servidor.json(_citaJson());
      final d = await datos.citas.verCita(7).first;
      expect(d!.cita.id, 7);
      final q = servidor.ultima.url.queryParameters;
      expect(q['negocio_id'], 'eq.5');
      expect(q['id'], 'eq.7');
      expect(q['select'], contains('cita_servicios('));

      servidor.responder = (_) => _Servidor.json([]);
      expect(await datos.citas.verCita(99).first, isNull);
      expect(servidor.ultima.url.queryParameters['id'], 'eq.99');
    });

    test('lee por páginas cuando hay más de 1000 citas', () async {
      servidor.responder = (r) {
        final desde = int.parse(r.url.queryParameters['offset'] ?? '0');
        final cuantas = desde == 0 ? 1000 : 3;
        return _Servidor.json([
          for (var i = 0; i < cuantas; i++) _citaJson(id: desde + i + 1),
        ]);
      };
      final lista = await datos.citas
          .verCitasEntre(DateTime(2030), DateTime(2031))
          .first;
      expect(lista, hasLength(1003));
      expect(servidor.peticiones, hasLength(2));
    });
  });

  group('escrituras', () {
    test('crearCita: parámetros exactos y devuelve el id', () async {
      servidor.responder = (_) => _Servidor.json(42);
      final inicio = DateTime(2030, 12, 23, 10);
      final id = await datos.citas.crearCita(
        clienteId: 3,
        servicioIds: [12, 11],
        inicio: inicio,
        notas: 'Hola',
      );
      expect(id, 42);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/crear_cita');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cliente_id': 3,
        'p_invitado_nombre': null,
        'p_servicio_ids': [12, 11],
        'p_inicio': inicio.toUtc().toIso8601String(),
        'p_notas': 'Hola',
      });
    });

    test('crearCita de invitado: manda el nombre y no el cliente', () async {
      servidor.responder = (_) => _Servidor.json(43);
      final inicio = DateTime(2030, 12, 23, 10);
      final id = await datos.citas.crearCita(
        invitadoNombre: 'Maria Perez',
        servicioIds: [11],
        inicio: inicio,
      );
      expect(id, 43);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/crear_cita');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cliente_id': null,
        'p_invitado_nombre': 'Maria Perez',
        'p_servicio_ids': [11],
        'p_inicio': inicio.toUtc().toIso8601String(),
        'p_notas': null,
      });
    });

    test('ligarCitaInvitado: llama la función y devuelve el premio', () async {
      servidor.responder = (_) => _Servidor.json(_premioJson());
      final premio = await datos.citas.ligarCitaInvitado(7, 3);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/ligar_cita_invitado');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cita_id': 7,
        'p_cliente_id': 3,
      });
      expect(premio!.id, 4);
      expect(premio.citaGanadaId, 7);

      servidor.responder = (_) => _Servidor.json(null);
      expect(await datos.citas.ligarCitaInvitado(8, 3), isNull);
    });

    test('ligarCitaInvitado: el error del servidor llega en español', () async {
      servidor.responder = (_) =>
          _Servidor.error('P0001', details: 'La cita ya tiene cliente.');
      await expectLater(
        datos.citas.ligarCitaInvitado(7, 3),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'La cita ya tiene cliente.',
          ),
        ),
      );
    });

    test('verCita: una cita de invitado llega sin cliente', () async {
      servidor.responder = (_) => _Servidor.json({
        ..._citaJson(),
        'cliente_id': null,
        'invitado_nombre': 'Maria Perez',
        'clientes': null,
      });
      final d = await datos.citas.verCita(7).first;
      expect(d!.esInvitado, isTrue);
      expect(d.cita.clienteId, isNull);
      expect(d.cliente, isNull);
      expect(d.nombre, 'Maria Perez');
    });

    test('reprogramar y cancelar', () async {
      servidor.responder = (_) => _Servidor.json(null);
      final nuevo = DateTime(2030, 12, 24, 11, 15);
      await datos.citas.reprogramarCita(7, nuevo);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/reprogramar_cita');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cita_id': 7,
        'p_nuevo_inicio': nuevo.toUtc().toIso8601String(),
      });

      await datos.citas.cancelarCita(7);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/cancelar_cita');
      expect(servidor.cuerpoUltima, {'p_negocio_id': 5, 'p_cita_id': 7});
    });

    test('marcarEstado: parámetros, premio ganado y null', () async {
      servidor.responder = (_) => _Servidor.json(_premioJson());
      final premio = await datos.citas.marcarEstado(
        7,
        EstadoCita.completada,
        usarPremio: true,
      );
      expect(servidor.ultima.url.path, '/rest/v1/rpc/marcar_estado');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cita_id': 7,
        'p_estado': 'completada',
        'p_usar_premio': true,
      });
      expect(premio!.id, 4);
      expect(premio.clienteId, 3);
      expect(premio.promocionId, 2);
      expect(premio.citaGanadaId, 7);
      expect(premio.ganadoEl.toUtc(), DateTime.utc(2030, 12, 23, 16));
      expect(premio.reclamadoEl, isNull);
      expect(premio.citaReclamoId, isNull);

      servidor.responder = (_) => _Servidor.json(null);
      expect(await datos.citas.marcarEstado(7, EstadoCita.noAsistio), isNull);
      expect(servidor.cuerpoUltima['p_estado'], 'noAsistio');
      expect(servidor.cuerpoUltima['p_usar_premio'], false);
    });

    test('P0001: hora no disponible llega como ErrorDatos', () async {
      servidor.responder = (_) =>
          _Servidor.error('P0001', details: 'Esa hora ya no está disponible.');
      await expectLater(
        datos.citas.crearCita(
          clienteId: 3,
          servicioIds: [1],
          inicio: DateTime(2030, 12, 23, 10),
        ),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'Esa hora ya no está disponible.',
          ),
        ),
      );
    });
  });

  group('consultas vivas', () {
    test('una escritura propia hace releer la lista de citas', () async {
      servidor.responder = (r) =>
          r.method == 'POST' ? _Servidor.json(null) : _Servidor.json([]);
      final recibidas = <int>[];
      final sub = datos.citas
          .verCitasEntre(DateTime(2030), DateTime(2031))
          .listen((l) => recibidas.add(l.length));
      await esperarAvisos();
      expect(servidor.lecturas, hasLength(1));

      await datos.citas.cancelarCita(7);
      await esperarAvisos();
      expect(servidor.lecturas, hasLength(2));
      expect(recibidas, [0, 0]);
      await sub.cancel();
    });

    test('marcarEstado también relee las consultas de clientes', () async {
      servidor.responder = (r) =>
          r.method == 'POST' ? _Servidor.json(null) : _Servidor.json([]);
      final sub = datos.clientes.verClientes().listen((_) {});
      await esperarAvisos();
      expect(servidor.lecturas, hasLength(1));

      await datos.citas.marcarEstado(7, EstadoCita.completada);
      await esperarAvisos();
      expect(
        servidor.lecturas.where((p) => p.url.path.endsWith('/clientes')),
        hasLength(2),
      );
      await sub.cancel();
    });
  });

  group('horasDisponibles', () {
    // Lunes 23 de diciembre de 2030 (siempre en el futuro); jornada 9:00-11:00.
    final lunes = DateTime(2030, 12, 23);

    http.Response Function(http.Request) servidorCon(
      List<Map<String, dynamic>> citas,
    ) => (r) {
      if (r.url.path.endsWith('/horarios_base')) {
        return _Servidor.json({
          'id': 1,
          'dia_semana': 1,
          'hora_inicio_minutos': 540,
          'hora_fin_minutos': 660,
          'abierto': true,
        });
      }
      if (r.url.path.endsWith('/citas')) return _Servidor.json(citas);
      return _Servidor.json([]);
    };

    test('descuenta las citas y consulta solo lo necesario', () async {
      servidor.responder = servidorCon([
        {
          'id': 9,
          'inicio': DateTime(2030, 12, 23, 9).toUtc().toIso8601String(),
          'fin': DateTime(2030, 12, 23, 10).toUtc().toIso8601String(),
        },
      ]);
      final horas = await datos.citas.horasDisponibles(
        fecha: lunes,
        duracionMinutos: 60,
      );
      expect(horas, [DateTime(2030, 12, 23, 10)]);

      final c = servidor.peticiones.firstWhere(
        (p) => p.url.path.endsWith('/citas'),
      );
      final q = c.url.queryParametersAll;
      expect(q['negocio_id'], ['eq.5']);
      expect(q['select'], ['id,inicio,fin']);
      expect(q['inicio'], [
        'lt.${DateTime(2030, 12, 24).toUtc().toIso8601String()}',
      ]);
      expect(q['fin'], [
        'gt.${DateTime(2030, 12, 23).toUtc().toIso8601String()}',
      ]);
      expect(q['estado'], ['in.("programada","completada")']);
      expect(q['id'], isNull);
    });

    test('sin citas quedan todas las horas y excluirCitaId se pide', () async {
      servidor.responder = servidorCon([]);
      final horas = await datos.citas.horasDisponibles(
        fecha: lunes,
        duracionMinutos: 60,
        excluirCitaId: 9,
      );
      expect(horas, contains(DateTime(2030, 12, 23, 9)));
      expect(horas, contains(DateTime(2030, 12, 23, 10)));
      final c = servidor.peticiones.firstWhere(
        (p) => p.url.path.endsWith('/citas'),
      );
      expect(c.url.queryParameters['id'], 'neq.9');
    });

    test('un fallo de lectura llega como ErrorDatos', () async {
      servidor.responder = (r) => r.url.path.endsWith('/citas')
          ? _Servidor.error('42501')
          : servidorCon([])(r);
      await expectLater(
        datos.citas.horasDisponibles(fecha: lunes, duracionMinutos: 60),
        throwsA(isA<ErrorDatos>()),
      );
    });
  });
}
