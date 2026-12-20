import 'dart:io';
import 'dart:convert';

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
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
    // PostgREST necesita saber a qué petición responde.
    return http.Response.bytes(
      respuesta.bodyBytes,
      respuesta.statusCode,
      request: r,
      headers: respuesta.headers,
    );
  });

  static http.Response json(
    Object? cuerpo, {
    int estado = 200,
    Map<String, String> cabeceras = const {},
  }) => http.Response(
    jsonEncode(cuerpo),
    estado,
    headers: {'content-type': 'application/json; charset=utf-8', ...cabeceras},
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

  Object? get jsonUltima => jsonDecode(ultima.body);
}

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
      carpetaCache: Directory('sin_usar'),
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
    test('clientes: filtra por negocio_id, ordena y mapea', () async {
      servidor.responder = (_) => _Servidor.json([
        {
          'id': 1,
          'negocio_id': 5,
          'nombre': 'Ana',
          'telefono': null,
          'cumpleanos': '1990-02-28',
          'notas': null,
          'fidelidad_desde': null,
          'promocion_id': null,
          'creada_en': '2026-01-01T00:00:00+00:00',
        },
      ]);
      final lista = await datos.clientes.leerClientes();
      expect(lista.single.nombre, 'Ana');
      expect(lista.single.cumpleanos, DateTime(1990, 2, 28));
      final r = servidor.ultima;
      expect(r.method, 'GET');
      expect(r.url.path, '/rest/v1/clientes');
      expect(r.url.queryParameters['negocio_id'], 'eq.5');
      expect(r.url.queryParameters['order'], startsWith('nombre.asc'));
      expect(r.url.queryParameters['order'], contains('id.asc'));
    });

    test('lee por páginas cuando hay más de 1000 filas', () async {
      Map<String, dynamic> fila(int i) => {
        'id': i,
        'nombre': 'C$i',
        'telefono': null,
        'cumpleanos': null,
        'notas': null,
        'fidelidad_desde': null,
        'promocion_id': null,
        'creada_en': '2026-01-01T00:00:00+00:00',
      };
      servidor.responder = (r) {
        final desde = int.parse(r.url.queryParameters['offset'] ?? '0');
        final cuantas = desde == 0 ? 1000 : 5;
        return _Servidor.json([
          for (var i = 0; i < cuantas; i++) fila(desde + i),
        ]);
      };
      final lista = await datos.clientes.leerClientes();
      expect(lista, hasLength(1005));
      expect(servidor.peticiones, hasLength(2));
      for (final p in servidor.peticiones) {
        expect(p.url.queryParameters['negocio_id'], 'eq.5');
      }
    });

    test('servicios activos y bloqueos filtran por negocio', () async {
      await datos.servicios.leerServiciosActivos();
      var q = servidor.ultima.url.queryParameters;
      expect(servidor.ultima.url.path, '/rest/v1/servicios');
      expect(q['negocio_id'], 'eq.5');
      expect(q['activo'], 'eq.true');

      final desde = DateTime.utc(2026, 12, 19, 6);
      final hasta = DateTime.utc(2026, 12, 20, 6);
      await datos.bloqueos.verBloqueosEntre(desde, hasta).first;
      q = servidor.ultima.url.queryParameters;
      expect(servidor.ultima.url.path, '/rest/v1/bloqueos');
      expect(q['negocio_id'], 'eq.5');
      expect(q['inicio'], 'lt.2026-12-20T06:00:00.000Z');
      expect(q['fin'], 'gt.2026-12-19T06:00:00.000Z');
      expect(q['order'], startsWith('inicio.asc'));
    });

    test('un cliente que no existe es null', () async {
      expect(await datos.clientes.leerCliente(99), isNull);
      final q = servidor.ultima.url.queryParameters;
      expect(q['negocio_id'], 'eq.5');
      expect(q['id'], 'eq.99');
    });

    test('promociones: solo activas o todas', () async {
      await datos.promociones.verPromociones().first;
      expect(servidor.ultima.url.queryParameters['activa'], 'eq.true');
      await datos.promociones.verPromociones(soloActivas: false).first;
      expect(
        servidor.ultima.url.queryParameters.containsKey('activa'),
        isFalse,
      );
      expect(servidor.ultima.url.queryParameters['negocio_id'], 'eq.5');
    });

    test('ajustes: nombre del negocio, modo y colores', () async {
      servidor.responder = (r) {
        if (r.url.path.endsWith('/negocios')) {
          return _Servidor.json({'nombre': 'Estética Luna'});
        }
        return _Servidor.json([
          {'clave': 'modo', 'valor': 'oscuro'},
          {'clave': 'color_principal', 'valor': '#112233'},
        ]);
      };
      final a = await datos.ajustes.leerAjustesNegocio();
      expect(a.nombre, 'Estética Luna');
      expect(a.oscuro, isTrue);
      expect(a.colorPrincipal, 0xFF112233);
      final porRuta = {for (final p in servidor.peticiones) p.url.path: p.url};
      expect(porRuta['/rest/v1/negocios']!.queryParameters['id'], 'eq.5');
      expect(
        porRuta['/rest/v1/ajustes']!.queryParameters['negocio_id'],
        'eq.5',
      );
    });
  });

  group('escrituras', () {
    test('crear cliente manda negocio_id y la fecha sin hora', () async {
      servidor.responder = (_) => _Servidor.json({'id': 9});
      final id = await datos.clientes.crearCliente(
        nombre: 'Ana',
        cumpleanos: DateTime(2026, 3, 1, 23, 30),
      );
      expect(id, 9);
      expect(servidor.ultima.method, 'POST');
      expect(servidor.cuerpoUltima, {
        'negocio_id': 5,
        'nombre': 'Ana',
        'telefono': null,
        'cumpleanos': '2026-03-01',
        'notas': null,
      });
    });

    test(
      'editar cliente: update con negocio_id e id; 0 filas es error',
      () async {
        servidor.responder = (_) => _Servidor.json([
          {'id': 3},
        ]);
        await datos.clientes.editarCliente(3, nombre: 'Ana', telefono: '555');
        final r = servidor.ultima;
        expect(r.method, 'PATCH');
        expect(r.url.queryParameters['negocio_id'], 'eq.5');
        expect(r.url.queryParameters['id'], 'eq.3');
        expect(servidor.cuerpoUltima, {
          'nombre': 'Ana',
          'telefono': '555',
          'cumpleanos': null,
          'notas': null,
        });

        servidor.responder = (_) => _Servidor.json([]);
        await expectLater(
          datos.clientes.editarCliente(3, nombre: 'Ana'),
          throwsA(
            isA<ErrorDatos>().having(
              (e) => e.message,
              'message',
              'El cliente no existe.',
            ),
          ),
        );
      },
    );

    test('servicios: crear, editar y desactivar', () async {
      servidor.responder = (_) => _Servidor.json({'id': 4});
      await datos.servicios.crearServicio(
        nombre: 'Corte',
        duracionMinutos: 30,
        precio: 150,
      );
      expect(servidor.cuerpoUltima, {
        'negocio_id': 5,
        'nombre': 'Corte',
        'duracion_minutos': 30,
        'precio': 150.0,
      });

      servidor.responder = (_) => _Servidor.json([]);
      await expectLater(
        datos.servicios.desactivarServicio(4),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'El servicio no existe.',
          ),
        ),
      );
      expect(servidor.cuerpoUltima, {'activo': false});
      expect(servidor.ultima.url.queryParameters['negocio_id'], 'eq.5');
    });

    test(
      'horario: valida y hace upsert por (negocio_id, dia_semana)',
      () async {
        await expectLater(
          datos.horarios.guardarHorarioDia(
            diaSemana: 1,
            abierto: true,
            inicioMinutos: 600,
            finMinutos: 600,
          ),
          throwsArgumentError,
        );
        expect(servidor.peticiones, isEmpty);

        await datos.horarios.guardarHorarioDia(
          diaSemana: 1,
          abierto: true,
          inicioMinutos: 540,
          finMinutos: 1080,
        );
        final r = servidor.ultima;
        expect(r.method, 'POST');
        expect(r.url.queryParameters['on_conflict'], 'negocio_id,dia_semana');
        expect(servidor.cuerpoUltima, {
          'negocio_id': 5,
          'dia_semana': 1,
          'hora_inicio_minutos': 540,
          'hora_fin_minutos': 1080,
          'abierto': true,
        });
      },
    );

    test(
      'aplicar a todos los días llama guardar_horarios con 7 días',
      () async {
        servidor.responder = (_) => _Servidor.json(null, estado: 200);
        await datos.horarios.aplicarATodosLosDias(
          inicioMinutos: 540,
          finMinutos: 1080,
        );
        expect(servidor.ultima.url.path, '/rest/v1/rpc/guardar_horarios');
        final cuerpo = servidor.cuerpoUltima;
        expect(cuerpo['p_negocio_id'], 5);
        final dias = cuerpo['p_horarios'] as List;
        expect(dias, hasLength(7));
        expect(dias.first, {
          'dia_semana': 1,
          'hora_inicio_minutos': 540,
          'hora_fin_minutos': 1080,
          'abierto': true,
        });
        expect(
          [for (final d in dias) (d as Map)['dia_semana']],
          [
            1, 2, 3, 4, 5, 6, 7, //
          ],
        );
      },
    );

    test('bloqueos: crear, serie y borrados', () async {
      servidor.responder = (_) => _Servidor.json(12);
      final inicio = DateTime(2026, 12, 24, 10);
      final id = await datos.bloqueos.crearBloqueo(
        inicio: inicio,
        fin: DateTime(2026, 12, 24, 12),
        motivo: 'Comida',
      );
      expect(id, 12);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/crear_bloqueo');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_inicio': inicio.toUtc().toIso8601String(),
        'p_fin': DateTime(2026, 12, 24, 12).toUtc().toIso8601String(),
        'p_todo_el_dia': false,
        'p_motivo': 'Comida',
      });

      await expectLater(
        datos.bloqueos.crearBloqueo(inicio: inicio, fin: inicio),
        throwsArgumentError,
      );

      servidor.responder = (_) => _Servidor.json(3);
      final total = await datos.bloqueos.crearSerieBloqueos(
        desde: DateTime(2026, 12, 21, 18),
        hasta: DateTime(2026, 12, 31),
        diasSemana: {5, 1},
        inicioMinutos: 600,
        finMinutos: 660,
      );
      expect(total, 3);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/crear_bloqueos_serie');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_desde': '2026-12-21',
        'p_hasta': '2026-12-31',
        'p_dias_semana': [1, 5],
        'p_inicio_minutos': 600,
        'p_fin_minutos': 660,
        'p_motivo': null,
      });

      servidor.responder = (_) => _Servidor.json([]);
      await datos.bloqueos.borrarBloqueo(8);
      expect(servidor.ultima.method, 'DELETE');
      expect(servidor.ultima.url.queryParameters['negocio_id'], 'eq.5');
      expect(servidor.ultima.url.queryParameters['id'], 'eq.8');

      servidor.responder = (_) => _Servidor.json([
        {'id': 1},
        {'id': 2},
      ]);
      final borrados = await datos.bloqueos.borrarSerieDesde(
        'serie1',
        DateTime.utc(2026, 12, 25),
      );
      expect(borrados, 2);
      final q = servidor.ultima.url.queryParameters;
      expect(q['negocio_id'], 'eq.5');
      expect(q['serie_id'], 'eq.serie1');
      expect(q['inicio'], 'gte.2026-12-25T00:00:00.000Z');
    });

    test('bloqueo de todo el día manda el mediodía de cada día', () async {
      servidor.responder = (_) => _Servidor.json(1);
      await datos.bloqueos.crearBloqueo(
        inicio: DateTime(2026, 12, 24, 3),
        fin: DateTime(2026, 12, 26, 23),
        todoElDia: true,
      );
      final c = servidor.cuerpoUltima;
      expect(c['p_todo_el_dia'], true);
      expect(
        c['p_inicio'],
        DateTime(2026, 12, 24, 12).toUtc().toIso8601String(),
      );
      expect(c['p_fin'], DateTime(2026, 12, 26, 12).toUtc().toIso8601String());
    });

    test('promociones: crear, editar y quitar', () async {
      servidor.responder = (_) => _Servidor.json(7);
      final id = await datos.promociones.crearPromocion(
        nombre: 'Lealtad',
        visitasNecesarias: 10,
        tipoPremio: TipoPremio.descuento,
        descuentoPorcentaje: 20,
      );
      expect(id, 7);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/crear_promocion');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_nombre': 'Lealtad',
        'p_visitas_necesarias': 10,
        'p_tipo_premio': 'descuento',
        'p_descuento_porcentaje': 20,
      });

      await datos.promociones.editarPromocion(
        7,
        nombre: 'Gratis',
        visitasNecesarias: 5,
        tipoPremio: TipoPremio.servicioGratis,
      );
      expect(servidor.ultima.url.path, '/rest/v1/rpc/editar_promocion');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_promocion_id': 7,
        'p_nombre': 'Gratis',
        'p_visitas_necesarias': 5,
        'p_tipo_premio': 'servicioGratis',
        'p_descuento_porcentaje': null,
      });

      servidor.responder = (_) => _Servidor.json([
        {'id': 7},
      ]);
      await datos.promociones.quitarPromocion(7);
      expect(servidor.ultima.method, 'PATCH');
      expect(servidor.cuerpoUltima, {'activa': false});
      expect(servidor.ultima.url.queryParameters['negocio_id'], 'eq.5');
      expect(servidor.ultima.url.queryParameters['id'], 'eq.7');
    });

    test('ajustes: nombre, modo, colores y restablecer', () async {
      servidor.responder = (_) => _Servidor.json([
        {'id': 5},
      ]);
      await datos.ajustes.guardarNombreNegocio('  Luna  ');
      expect(servidor.ultima.url.path, '/rest/v1/negocios');
      expect(servidor.ultima.url.queryParameters['id'], 'eq.5');
      expect(servidor.cuerpoUltima, {'nombre': 'Luna'});

      await expectLater(
        datos.ajustes.guardarNombreNegocio('   '),
        throwsArgumentError,
      );

      servidor.responder = (_) => _Servidor.json([]);
      await expectLater(
        datos.ajustes.guardarNombreNegocio('Otro'),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'No tienes permiso para hacer este cambio.',
          ),
        ),
      );

      servidor.peticiones.clear();
      await datos.ajustes.guardarModoOscuro(true);
      expect(servidor.ultima.url.path, '/rest/v1/ajustes');
      expect(
        servidor.ultima.url.queryParameters['on_conflict'],
        'negocio_id,clave',
      );
      expect(servidor.jsonUltima, [
        {'negocio_id': 5, 'clave': 'modo', 'valor': 'oscuro'},
      ]);

      servidor.peticiones.clear();
      await datos.ajustes.guardarColores(
        principal: 0xFF112233,
        textoOscuro: 0xFFAABBCC,
      );
      expect(servidor.peticiones, hasLength(1));
      expect(servidor.jsonUltima, [
        {'negocio_id': 5, 'clave': 'color_principal', 'valor': '#112233'},
        {'negocio_id': 5, 'clave': 'color_texto_oscuro', 'valor': '#AABBCC'},
      ]);

      servidor.peticiones.clear();
      await datos.ajustes.restablecerApariencia();
      final r = servidor.ultima;
      expect(r.method, 'DELETE');
      expect(r.url.queryParameters['negocio_id'], 'eq.5');
      expect(
        r.url.queryParameters['clave'],
        'in.("modo","color_principal","color_texto_claro","color_texto_oscuro")',
      );
    });
  });

  group('errores', () {
    test('P0001 muestra el texto de details', () async {
      servidor.responder = (_) =>
          _Servidor.error('P0001', details: 'La promoción ya no está activa.');
      await expectLater(
        datos.fidelidad.suscribir(1, 2, conservarVisitas: true),
        throwsA(
          isA<ErrorDatos>().having(
            (e) => e.message,
            'message',
            'La promoción ya no está activa.',
          ),
        ),
      );
    });

    test('sin red: ErrorDatos con esProblemaDeRed', () async {
      servidor.responder = (_) => throw http.ClientException('sin red');
      await expectLater(
        datos.clientes.leerClientes(),
        throwsA(
          isA<ErrorDatos>().having((e) => e.esProblemaDeRed, 'red', isTrue),
        ),
      );
    });

    test('los errores llegan al stream como ErrorDatos', () async {
      servidor.responder = (_) => _Servidor.error('42501');
      await expectLater(
        datos.clientes.verClientes(),
        emitsError(isA<ErrorDatos>()),
      );
    });
  });

  group('consultas vivas', () {
    test('misma instancia y una escritura propia relee', () async {
      servidor.responder = (r) {
        if (r.method == 'POST') return _Servidor.json({'id': 1});
        return _Servidor.json([]);
      };
      expect(
        identical(datos.clientes.verClientes(), datos.clientes.verClientes()),
        isTrue,
      );
      final recibidas = <int>[];
      final sub = datos.clientes.verClientes().listen(
        (l) => recibidas.add(l.length),
      );
      await esperarAvisos();
      expect(recibidas, [0]);
      final lecturasAntes = servidor.peticiones.length;

      // Un oyente nuevo no vuelve a consultar.
      final otra = datos.clientes.verClientes().listen((_) {});
      await esperarAvisos();
      expect(servidor.peticiones.length, lecturasAntes);

      await datos.clientes.crearCliente(nombre: 'Ana');
      await esperarAvisos();
      final gets = servidor.peticiones.where((p) => p.method == 'GET');
      expect(gets, hasLength(2));
      expect(recibidas, [0, 0]);
      await sub.cancel();
      await otra.cancel();
    });
  });

  group('fidelidad', () {
    test('suscribir, desuscribir y reiniciar', () async {
      await datos.fidelidad.suscribir(3, 7, conservarVisitas: false);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/suscribir_cliente');
      expect(servidor.cuerpoUltima, {
        'p_negocio_id': 5,
        'p_cliente_id': 3,
        'p_promocion_id': 7,
        'p_conservar_visitas': false,
      });
      await datos.fidelidad.reiniciarContador(3);
      expect(servidor.ultima.url.path, '/rest/v1/rpc/reiniciar_fidelidad');
      expect(servidor.cuerpoUltima, {'p_negocio_id': 5, 'p_cliente_id': 3});

      servidor.responder = (_) => _Servidor.json([
        {'id': 3},
      ]);
      await datos.fidelidad.desuscribir(3);
      expect(servidor.ultima.method, 'PATCH');
      expect(servidor.cuerpoUltima, {'promocion_id': null});
      expect(servidor.ultima.url.queryParameters['negocio_id'], 'eq.5');
      expect(servidor.ultima.url.queryParameters['id'], 'eq.3');
    });
  });

  group('tablero y disponibilidad', () {
    // Miércoles 25 de diciembre de 2030, 10:00. La semana va del lunes 23
    // al lunes 30 (sin incluir).
    final ahora = DateTime(2030, 12, 25, 10);

    String utc(int d, int h, [int m = 0]) =>
        DateTime(2030, 12, d, h, m).toUtc().toIso8601String();

    Map<String, dynamic> cita(
      int id,
      String estado,
      int dia,
      int h, [
      int m = 0,
      int minutos = 30,
    ]) => {
      'id': id,
      'negocio_id': 5,
      'cliente_id': 3,
      'inicio': utc(dia, h, m),
      'fin': DateTime(2030, 12, dia, h, m + minutos).toUtc().toIso8601String(),
      'estado': estado,
      'notas': null,
      'clientes': {
        'id': 3,
        'negocio_id': 5,
        'nombre': 'Ana',
        'telefono': null,
        'cumpleanos': null,
        'notas': null,
        'fidelidad_desde': null,
        'promocion_id': null,
        'creada_en': '2026-01-01T00:00:00+00:00',
      },
      'cita_servicios': [
        {
          'servicio_id': 1,
          'orden': 0,
          'duracion_minutos': minutos,
          'precio': null,
          'servicios': {'nombre': 'Corte'},
        },
      ],
    };

    // Responde cada ruta del tablero con lo dado.
    void servidorTablero({
      required List<Map<String, dynamic>> citas,
      List<Map<String, dynamic>> bloqueos = const [],
      int premios = 0,
    }) {
      servidor.responder = (r) {
        final ruta = r.url.path;
        if (r.method == 'HEAD') {
          final total = ruta.endsWith('/servicios')
              ? 4
              : ruta.endsWith('/premios')
              ? premios
              : 9;
          return http.Response('', 200, headers: {'content-range': '*/$total'});
        }
        if (ruta.endsWith('/citas')) return _Servidor.json(citas);
        if (ruta.endsWith('/bloqueos')) return _Servidor.json(bloqueos);
        if (ruta.endsWith('/horarios_base')) {
          return _Servidor.json({
            'id': 1,
            'dia_semana': 3,
            'hora_inicio_minutos': 540,
            'hora_fin_minutos': 1080,
            'abierto': true,
          });
        }
        if (ruta.endsWith('/servicios')) {
          return _Servidor.json({'duracion_minutos': 60});
        }
        return _Servidor.json([]);
      };
    }

    final bloqueoTarde = {
      'id': 77,
      'inicio': utc(25, 16),
      'fin': utc(25, 17),
      'motivo': null,
      'serie_id': null,
      'todo_el_dia': false,
    };

    test('tablero: conteos, siguiente cita, huecos y premios', () async {
      servidorTablero(
        premios: 3,
        bloqueos: [bloqueoTarde],
        citas: [
          cita(1, 'completada', 23, 9), // semana, no hoy
          cita(2, 'programada', 25, 0), // borde: hoy a medianoche, ya terminó
          cita(3, 'programada', 25, 9, 30, 60), // en curso: es la siguiente
          cita(4, 'programada', 25, 11),
          cita(5, 'completada', 25, 12, 0, 60),
          cita(6, 'noAsistio', 25, 14), // cuenta, pero no ocupa tiempo
          cita(7, 'cancelada', 25, 15), // no cuenta
          cita(
            8,
            'programada',
            29,
            23,
            30,
          ), // borde: último momento de la semana
        ],
      );
      final t = await datos.tablero.leerTablero(ahora);
      expect(t.citasHoy, 5);
      expect(t.completadasHoy, 1);
      expect(t.citasSemana, 7);
      expect(t.siguienteCita!.cita.id, 3);
      expect(t.siguienteCita!.nombresServicios, ['Corte']);
      expect(t.premiosPendientes, 3);
      expect(t.serviciosActivos, 4);
      expect(t.clientes, 9);
      expect(t.jornadaHoy!.diaSemana, 3);
      expect(t.proximoBloqueo!.id, 77);
      // Jornada 9:00-18:00, mínimo 60 min, desde las 10:00: libres 13:00-16:00
      // y 17:00-18:00. La cita que no asistió no ocupa (con ella serían 3).
      expect(t.huecosHoy, 2);
    });

    test('tablero: filtros y orden de las consultas', () async {
      servidorTablero(citas: []);
      await datos.tablero.leerTablero(ahora);
      for (final p in servidor.peticiones) {
        expect(p.url.queryParameters['negocio_id'], 'eq.5');
      }
      final citas = servidor.peticiones.singleWhere(
        (p) => p.url.path.endsWith('/citas'),
      );
      expect(citas.method, 'GET');
      expect(citas.url.queryParametersAll['inicio'], [
        'gte.${DateTime(2030, 12, 23).toUtc().toIso8601String()}',
        'lt.${DateTime(2030, 12, 30).toUtc().toIso8601String()}',
      ]);
      expect(
        citas.url.queryParameters['order'],
        'inicio.asc.nullslast,id.asc.nullslast',
      );
      expect(citas.url.queryParameters['select'], contains('clientes(*)'));
      final premios = servidor.peticiones.singleWhere(
        (p) => p.url.path.endsWith('/premios'),
      );
      expect(premios.method, 'HEAD');
      expect(premios.url.queryParameters['reclamado_el'], 'is.null');
    });

    test(
      'tablero: la siguiente cita no es una terminada ni completada',
      () async {
        servidorTablero(
          citas: [
            cita(1, 'programada', 25, 8), // terminó a las 8:30
            cita(2, 'completada', 25, 11),
            cita(3, 'noAsistio', 25, 12),
          ],
        );
        final t = await datos.tablero.leerTablero(ahora);
        expect(t.siguienteCita, isNull);
        expect(t.citasHoy, 3);
        expect(t.completadasHoy, 1);
      },
    );

    test('tablero: avisar citas o premios hace releer verTablero', () async {
      servidorTablero(citas: []);
      final sub = datos.tablero.verTablero().listen((_) {});
      await esperarAvisos();
      int lecturas(String ruta) =>
          servidor.peticiones.where((p) => p.url.path.endsWith(ruta)).length;
      expect(lecturas('/citas'), 1);
      expect(lecturas('/premios'), 1);

      datos.avisos.avisar({'citas'});
      await esperarAvisos();
      expect(lecturas('/citas'), 2);

      datos.avisos.avisar({'premios'});
      await esperarAvisos();
      expect(lecturas('/premios'), 3);
      await sub.cancel();
    });

    test('horas disponibles con la jornada y los bloqueos de la nube', () async {
      // Lunes 23 de diciembre de 2030 (siempre en el futuro).
      final lunes = DateTime(2030, 12, 23);
      servidor.responder = (r) {
        if (r.url.path.endsWith('/horarios_base')) {
          return _Servidor.json({
            'id': 1,
            'dia_semana': 1,
            'hora_inicio_minutos': 540,
            'hora_fin_minutos': 660,
            'abierto': true,
          });
        }
        return _Servidor.json([
          {
            'id': 1,
            'inicio': DateTime(2030, 12, 23, 10).toUtc().toIso8601String(),
            'fin': DateTime(2030, 12, 23, 10, 30).toUtc().toIso8601String(),
            'motivo': null,
            'serie_id': null,
            'todo_el_dia': false,
          },
        ]);
      };
      final horas = await datos.citas.horasDisponibles(
        fecha: lunes,
        duracionMinutos: 30,
      );
      // Jornada 9:00-11:00 con un bloqueo de 10:00 a 10:30 (y la fecha ya pasó
      // respecto a "ahora", así que solo puede haber horas si todavía no pasa).
      final esperadas = [
        DateTime(2030, 12, 23, 9),
        DateTime(2030, 12, 23, 9, 15),
        DateTime(2030, 12, 23, 9, 30),
        DateTime(2030, 12, 23, 10, 30),
      ];
      expect(horas.every(esperadas.contains), isTrue);
      expect(horas, isNot(contains(DateTime(2030, 12, 23, 10))));
      final horario = servidor.peticiones.firstWhere(
        (p) => p.url.path.endsWith('/horarios_base'),
      );
      expect(horario.url.queryParameters['negocio_id'], 'eq.5');
      expect(horario.url.queryParameters['dia_semana'], 'eq.1');
    });
  });

  test('el logo sigue en la base local', () async {
    expect(await datos.logo.leerLogoNegocio(), isNull);
    expect(identical(datos.baseLocal, bd), isTrue);
    expect(servidor.peticiones, isEmpty);
  });
}
