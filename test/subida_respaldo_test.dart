import 'dart:convert';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_ejemplo.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:agenda_check/datos/subida_respaldo.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

String _texto(
  Map<String, dynamic> tablas, {
  String app = 'AgendaCheck',
  int version = 8,
}) => jsonEncode({
  'app': app,
  'formato': 1,
  'versionApp': '1.0',
  'versionBaseDeDatos': version,
  'creadoEl': '2026-03-11T11:00:00.000',
  'tablas': tablas,
});

SubidaPreparada _preparar(Map<String, dynamic> tablas, {int version = 8}) =>
    prepararSubida(
      _texto(tablas, version: version),
      versionBaseDeDatosActual: 99,
    );

Map<String, dynamic> _cliente(int id, String nombre, {Object? cumple}) => {
  'id': id,
  'nombre': nombre,
  'telefono': null,
  'cumpleanos': cumple,
  'notas': null,
  'fidelidadDesde': null,
  'promocionId': null,
  'creadaEn': '2026-01-01T10:00:00.000',
};

Map<String, dynamic> _cita(
  int id,
  int cliente,
  String inicio,
  String fin, {
  String estado = 'programada',
}) => {
  'id': id,
  'clienteId': cliente,
  'inicio': inicio,
  'fin': fin,
  'estado': estado,
  'notas': null,
};

List<Map<String, dynamic>> _lista(SubidaPreparada s, String tabla) =>
    (s.datos[tabla] as List).cast<Map<String, dynamic>>();

void main() {
  group('conversión', () {
    test('un respaldo nailsCheck antiguo se normaliza', () {
      final s = prepararSubida(
        _texto(
          {
            'servicios': [
              {
                'id': 1,
                'nombre': 'Manicure',
                'duracionMinutos': 60,
                'precio': 200.0,
                'activo': true,
              },
            ],
            'clientas': [_cliente(7, 'Ana')],
            'citas': [
              {
                'id': 3,
                'clientaId': 7,
                'servicioId': 1,
                'inicio': '2026-03-11T11:00:00.000',
                'fin': '2026-03-11T12:00:00.000',
                'estado': 'programada',
                'notas': null,
              },
            ],
            'premios': [
              {
                'id': 1,
                'clientaId': 7,
                'promocionId': 2,
                'ganadoEl': '2026-03-11T12:00:00.000',
                'citaGanadaId': 3,
                'cicloDesdeAnterior': null,
                'reclamadoEl': null,
                'citaReclamoId': null,
              },
            ],
          },
          app: 'nailsCheck',
          version: 6,
        ),
        versionBaseDeDatosActual: 99,
      );
      expect(_lista(s, 'clientes').single['id'], 7);
      final cita = _lista(s, 'citas').single;
      expect(cita['cliente_id'], 7);
      expect(cita.containsKey('servicioId'), isFalse);
      expect(_lista(s, 'cita_servicios').single, {
        'cita_id': 3,
        'servicio_id': 1,
        'orden': 0,
        'duracion_minutos': 60,
        'precio': 200.0,
      });
      expect(_lista(s, 'premios').single['cliente_id'], 7);
      expect(s.conteos, {
        'servicios': 1,
        'horarios_base': 0,
        'bloqueos': 0,
        'promociones': 0,
        'clientes': 1,
        'citas': 1,
        'cita_servicios': 1,
        'premios': 1,
      });
      expect(s.resumen.clientes, 1);
      // Todo es JSON válido.
      expect(() => jsonEncode(s.datos), returnsNormally);
    });

    test('las fechas con hora salen en UTC y las de día, solo con día', () {
      final s = _preparar({
        'clientes': [_cliente(1, 'Ana', cumple: '1990-05-03T00:00:00.000')],
        'citas': [
          _cita(1, 1, '2026-03-11T11:00:00.000', '2026-03-11T12:00:00.000'),
          // Ya traen zona: se respeta.
          _cita(
            2,
            1,
            '2026-03-12T11:00:00.000Z',
            '2026-03-12T12:00:00.000-06:00',
          ),
        ],
        'bloqueos': [
          {
            'id': 1,
            'inicio': '2026-12-24T00:00:00.000',
            'fin': '2026-12-25T00:00:00.000',
            'motivo': null,
            'serieId': null,
            'todoElDia': true,
          },
        ],
      });
      final citas = _lista(s, 'citas');
      expect(
        citas[0]['inicio'],
        DateTime(2026, 3, 11, 11).toUtc().toIso8601String(),
      );
      expect(citas[0]['inicio'], endsWith('Z'));
      expect(citas[1]['inicio'], '2026-03-12T11:00:00.000Z');
      expect(citas[1]['fin'], '2026-03-12T18:00:00.000Z');
      expect(
        _lista(s, 'bloqueos').single['inicio'],
        DateTime(2026, 12, 24).toUtc().toIso8601String(),
      );
      final cliente = _lista(s, 'clientes').single;
      expect(cliente['cumpleanos'], '1990-05-03');
      expect(cliente['creada_en'], endsWith('Z'));
      expect(cliente['fidelidad_desde'], isNull);
    });

    test('los textos de enum coinciden con los del servidor', () {
      expect(TipoPremio.values.map((e) => e.name), [
        'servicioGratis',
        'descuento',
      ]);
      expect(EstadoCita.values.map((e) => e.name), [
        'programada',
        'completada',
        'cancelada',
        'noAsistio',
      ]);
    });

    test('nombre, modo y colores salen de los ajustes locales', () {
      final s = _preparar({
        'ajustes': [
          {'clave': 'nombre_negocio', 'valor': '  Estudio Luna '},
          {'clave': 'modo', 'valor': 'oscuro'},
          {'clave': 'color_principal', 'valor': '#aabbcc'},
          {'clave': 'color_texto_claro', 'valor': 'no es color'},
          {'clave': 'color_texto_oscuro', 'valor': '#112233'},
          {'clave': 'logo_negocio', 'valor': 'AAAA'},
          {'clave': 'color_primario', 'valor': '#000000'},
        ],
      });
      expect(s.nombreNegocio, 'Estudio Luna');
      expect(s.datos['nombre'], 'Estudio Luna');
      expect(s.datos['ajustes'], [
        {'clave': 'modo', 'valor': 'oscuro'},
        {'clave': 'color_principal', 'valor': '#AABBCC'},
        {'clave': 'color_texto_oscuro', 'valor': '#112233'},
      ]);
    });

    test('sin nombre o con nombre en blanco no se manda', () {
      expect(_preparar({}).datos.containsKey('nombre'), isFalse);
      expect(_preparar({}).nombreNegocio, isNull);
      final s = _preparar({
        'ajustes': [
          {'clave': 'nombre_negocio', 'valor': '   '},
        ],
      });
      expect(s.datos.containsKey('nombre'), isFalse);
      expect(s.nombreNegocio, isNull);
      expect(s.datos['ajustes'], isEmpty);
    });
    test('el nombre por defecto no se manda', () {
      final s = _preparar({
        'ajustes': [
          {'clave': 'nombre_negocio', 'valor': ' Agenda Check '},
        ],
      });
      expect(s.nombreNegocio, isNull);
      expect(s.datos.containsKey('nombre'), isFalse);
    });

    test('las tablas que faltan cuentan como vacías', () {
      final s = _preparar({});
      expect(s.conteos.values.every((n) => n == 0), isTrue);
      expect(s.hayEncimadas, isFalse);
    });
  });

  group('citas de invitado', () {
    Map<String, dynamic> invitada(int id, String inicio, String fin) => {
      ..._cita(id, 1, inicio, fin),
      'clienteId': null,
      'invitadoNombre': 'Luz',
    };

    test('suben con cliente_id nulo e invitado_nombre', () {
      final s = _preparar({
        'clientes': [_cliente(1, 'Ana')],
        'citas': [
          invitada(1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
          _cita(2, 1, '2026-03-11T12:00:00.000', '2026-03-11T13:00:00.000'),
        ],
      });
      final citas = _lista(s, 'citas');
      expect(citas[0]['cliente_id'], isNull);
      expect(citas[0]['invitado_nombre'], 'Luz');
      expect(citas[1]['cliente_id'], 1);
      expect(citas[1]['invitado_nombre'], isNull);
      expect(() => jsonEncode(s.datos), returnsNormally);
    });

    test('una cita encimada de invitado usa su nombre', () {
      final s = _preparar({
        'clientes': [_cliente(1, 'Ana')],
        'citas': [
          _cita(1, 1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
          invitada(2, '2026-03-11T10:30:00.000', '2026-03-11T11:30:00.000'),
        ],
      });
      expect(s.totalEncimadas, 1);
      expect(s.encimadas.single.primera.cliente, 'Ana');
      expect(s.encimadas.single.segunda.cliente, 'Luz');
    });
  });

  group('citas encimadas', () {
    final clientes = [_cliente(1, 'Ana'), _cliente(2, 'Bea')];

    SubidaPreparada con(List<Map<String, dynamic>> citas) =>
        _preparar({'clientes': clientes, 'citas': citas});

    test('citas seguidas o que se tocan en el borde no se encriman', () {
      final s = con([
        _cita(1, 1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
        _cita(2, 2, '2026-03-11T11:00:00.000', '2026-03-11T12:00:00.000'),
        _cita(3, 1, '2026-03-11T12:00:00.000', '2026-03-11T13:00:00.000'),
      ]);
      expect(s.hayEncimadas, isFalse);
      expect(s.encimadas, isEmpty);
    });

    test('dos citas que se cruzan salen como un par con cliente y hora', () {
      final s = con([
        _cita(
          2,
          2,
          '2026-03-11T10:30:00.000',
          '2026-03-11T11:30:00.000',
          estado: 'completada',
        ),
        _cita(1, 1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
      ]);
      expect(s.totalEncimadas, 1);
      final par = s.encimadas.single;
      // La primera es la que empieza antes, aunque venga después en el archivo.
      expect(par.primera.cliente, 'Ana');
      expect(par.primera.inicio, DateTime(2026, 3, 11, 10));
      expect(par.primera.fin, DateTime(2026, 3, 11, 11));
      expect(par.segunda.cliente, 'Bea');
      expect(par.segunda.inicio, DateTime(2026, 3, 11, 10, 30));
    });

    test('una cita larga que cubre varias se cruza con todas', () {
      final s = con([
        _cita(1, 1, '2026-03-11T08:00:00.000', '2026-03-11T20:00:00.000'),
        _cita(2, 2, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
        _cita(3, 2, '2026-03-11T12:00:00.000', '2026-03-11T13:00:00.000'),
        _cita(4, 2, '2026-03-11T21:00:00.000', '2026-03-11T22:00:00.000'),
      ]);
      // Las dos chicas no se cruzan entre sí, solo con la larga.
      expect(s.totalEncimadas, 2);
      expect(s.encimadas.map((p) => p.primera.cliente), ['Ana', 'Ana']);
      expect(s.encimadas.map((p) => p.segunda.inicio.hour), [10, 12]);
    });

    test('las canceladas y las que no asistieron no cuentan', () {
      final s = con([
        _cita(1, 1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
        _cita(
          2,
          2,
          '2026-03-11T10:00:00.000',
          '2026-03-11T11:00:00.000',
          estado: 'cancelada',
        ),
        _cita(
          3,
          2,
          '2026-03-11T10:30:00.000',
          '2026-03-11T11:30:00.000',
          estado: 'noAsistio',
        ),
      ]);
      expect(s.hayEncimadas, isFalse);
    });

    test('con zonas distintas se comparan los instantes', () {
      final s = con([
        _cita(1, 1, '2026-03-11T16:00:00.000Z', '2026-03-11T17:00:00.000Z'),
        // 10:30 a 11:30 en -06:00 son las 16:30 a 17:30 UTC.
        _cita(
          2,
          2,
          '2026-03-11T10:30:00.000-06:00',
          '2026-03-11T11:30:00.000-06:00',
        ),
      ]);
      expect(s.totalEncimadas, 1);
    });

    test('guarda un máximo de pares pero cuenta todos', () {
      final s = con([
        for (var i = 1; i <= 30; i++)
          _cita(i, 1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
      ]);
      expect(s.totalEncimadas, 30 * 29 ~/ 2);
      expect(s.encimadas, hasLength(maximoParesEncimados));
    });
  });

  group('datos dañados', () {
    void esDanado(Map<String, dynamic> tablas) {
      expect(
        () => _preparar(tablas),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            textoRespaldoDanadoSubida,
          ),
        ),
      );
    }

    test('el texto avisa que no se subió nada, en español', () {
      expect(textoRespaldoDanadoSubida, contains('dañados'));
      expect(textoRespaldoDanadoSubida, contains('No se subió nada.'));
    });

    test('filas que no son objetos', () {
      esDanado({
        'clientes': [5],
      });
      esDanado({
        'citas': ['x'],
      });
    });

    test('campos con el tipo equivocado', () {
      esDanado({
        'clientes': [
          {..._cliente(1, 'Ana'), 'nombre': 5},
        ],
      });
      esDanado({
        'clientes': [
          {..._cliente(1, 'Ana'), 'id': '1'},
        ],
      });
      esDanado({
        'servicios': [
          {
            'id': 1,
            'nombre': 'A',
            'duracionMinutos': 'sesenta',
            'precio': null,
            'activo': true,
          },
        ],
      });
    });

    test('fechas que no se pueden leer', () {
      esDanado({
        'clientes': [_cliente(1, 'Ana')],
        'citas': [_cita(1, 1, 'ayer', '2026-03-11T12:00:00.000')],
      });
      esDanado({
        'clientes': [_cliente(1, 'Ana', cumple: 'no')],
      });
    });

    test('una cita sin cliente', () {
      esDanado({
        'clientes': [_cliente(1, 'Ana')],
        'citas': [
          {..._cita(1, 1, '2026-03-11T11:00:00.000', '2026-03-11T12:00:00.000')}
            ..remove('clienteId'),
        ],
      });
    });

    test('una cita de invitado con nombre vacío', () {
      esDanado({
        'citas': [
          {
            ..._cita(
              1,
              1,
              '2026-03-11T11:00:00.000',
              '2026-03-11T12:00:00.000',
            ),
            'clienteId': null,
            'invitadoNombre': '  ',
          },
        ],
      });
    });

    test('lo que no es un respaldo conserva su mensaje', () {
      expect(
        () => prepararSubida('no es json', versionBaseDeDatosActual: 8),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'El archivo no es un respaldo de Agenda Check.',
          ),
        ),
      );
      expect(
        () => prepararSubida(
          _texto({}, version: 50),
          versionBaseDeDatosActual: 8,
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('versión más nueva'),
          ),
        ),
      );
    });
  });

  test('viaje completo: datos de ejemplo, respaldo y subida', () async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    addTearDown(bd.close);
    await cargarDatosDeEjemplo(bd, ahora: DateTime(2026, 3, 11, 11, 7));
    final texto = respaldoATexto(await exportarRespaldo(bd, versionApp: '1.0'));
    final s = prepararSubida(texto, versionBaseDeDatosActual: bd.schemaVersion);

    expect(s.hayEncimadas, isFalse, reason: '${s.encimadas.length} pares');
    expect(s.conteos, {
      'servicios': (await bd.select(bd.servicios).get()).length,
      'horarios_base': (await bd.select(bd.horariosBase).get()).length,
      'bloqueos': (await bd.select(bd.bloqueos).get()).length,
      'promociones': (await bd.select(bd.promociones).get()).length,
      'clientes': (await bd.select(bd.clientes).get()).length,
      'citas': (await bd.select(bd.citas).get()).length,
      'cita_servicios': (await bd.select(bd.citaServicios).get()).length,
      'premios': (await bd.select(bd.premios).get()).length,
    });
    expect(s.conteos['citas'], greaterThan(0));
    expect(s.conteos['cita_servicios'], greaterThan(0));
    // Cada lista del servidor trae tantas filas como dice el conteo.
    for (final e in s.conteos.entries) {
      expect(_lista(s, e.key), hasLength(e.value), reason: e.key);
    }
    // Estados y tipos de premio válidos para el servidor.
    const estados = {'programada', 'completada', 'cancelada', 'noAsistio'};
    expect(
      _lista(s, 'citas').every((c) => estados.contains(c['estado'])),
      isTrue,
    );
    expect(
      _lista(s, 'promociones').every(
        (p) => {'servicioGratis', 'descuento'}.contains(p['tipo_premio']),
      ),
      isTrue,
    );
    // Todas las fechas con hora van en UTC.
    expect(
      _lista(s, 'citas').every((c) => '${c['inicio']}'.endsWith('Z')),
      isTrue,
    );
    expect(() => jsonEncode(s.datos), returnsNormally);
  });
}
