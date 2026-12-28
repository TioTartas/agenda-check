import 'package:agenda_check/datos/mapeos.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fechas', () {
    test('date a día local a medianoche, sin correr el día', () {
      final f = fechaDeJson('2026-03-01');
      expect(f, DateTime(2026, 3, 1));
      expect(f.isUtc, isFalse);
      // Ida y vuelta.
      expect(fechaAJson(DateTime(2026, 3, 1, 23, 59)), '2026-03-01');
      expect(fechaAJson(DateTime(2026, 12, 9)), '2026-12-09');
      expect(fechaAJson(fechaDeJson('1999-01-31')), '1999-01-31');
    });

    test('fecha con hora: solo cuenta el día', () {
      expect(fechaDeJson('2026-03-01T00:00:00'), DateTime(2026, 3, 1));
    });

    test('timestamptz a hora local y de vuelta en UTC', () {
      final t = instanteDeJson('2026-12-19T10:30:00+00:00');
      expect(t.isUtc, isFalse);
      expect(t.toUtc(), DateTime.utc(2026, 12, 19, 10, 30));
      expect(instanteAJson(t), '2026-12-19T10:30:00.000Z');
      final micro = instanteDeJson('2026-12-19T10:30:00.123456+00:00');
      expect(micro.toUtc().microsecond, 456);
    });

    test('nulos', () {
      expect(fechaONulaDeJson(null), isNull);
      expect(instanteONuloDeJson(null), isNull);
    });
  });

  group('filas', () {
    test('cita de invitado: sin cliente y con nombre', () {
      final d = citaDetalleDeJson({
        'id': 9,
        'negocio_id': 1,
        'cliente_id': null,
        'invitado_nombre': 'Maria Perez',
        'inicio': '2030-12-23T16:00:00+00:00',
        'fin': '2030-12-23T17:00:00+00:00',
        'estado': 'completada',
        'notas': null,
        'clientes': null,
        'cita_servicios': <Object?>[],
      });
      expect(d.cita.clienteId, isNull);
      expect(d.cita.invitadoNombre, 'Maria Perez');
      expect(d.cliente, isNull);
      expect(d.esInvitado, isTrue);
      expect(d.nombre, 'Maria Perez');
    });

    test('cliente con todo y con nulos', () {
      final c = clienteDeJson({
        'id': 7,
        'negocio_id': 1,
        'nombre': 'Ana',
        'telefono': '555',
        'cumpleanos': '1990-02-28',
        'notas': 'nota',
        'fidelidad_desde': '2026-01-01T06:00:00+00:00',
        'promocion_id': 3,
        'creada_en': '2026-01-01T00:00:00+00:00',
      });
      expect(c.id, 7);
      expect(c.cumpleanos, DateTime(1990, 2, 28));
      expect(c.fidelidadDesde!.toUtc(), DateTime.utc(2026, 1, 1, 6));
      expect(c.promocionId, 3);

      final vacio = clienteDeJson({
        'id': 8,
        'nombre': 'Beto',
        'telefono': null,
        'cumpleanos': null,
        'notas': null,
        'fidelidad_desde': null,
        'promocion_id': null,
        'creada_en': '2026-01-01T00:00:00+00:00',
      });
      expect(vacio.telefono, isNull);
      expect(vacio.cumpleanos, isNull);
      expect(vacio.fidelidadDesde, isNull);
      expect(vacio.promocionId, isNull);
    });

    test('servicio: el precio entero llega como double', () {
      final s = servicioDeJson({
        'id': 1,
        'nombre': 'Corte',
        'duracion_minutos': 30,
        'precio': 150,
        'activo': true,
      });
      expect(s.precio, 150.0);
      expect(s.precio, isA<double>());
      final c = servicioDeJson({
        'id': 2,
        'nombre': 'Tinte',
        'duracion_minutos': 60.0,
        'precio': 99.5,
        'activo': false,
      });
      expect(c.precio, 99.5);
      expect(c.duracionMinutos, 60);
      expect(c.activo, isFalse);
      final sin = servicioDeJson({
        'id': 3,
        'nombre': 'X',
        'duracion_minutos': 5,
        'precio': null,
        'activo': true,
      });
      expect(sin.precio, isNull);
    });

    test('horario y bloqueo', () {
      final h = horarioDiaDeJson({
        'id': 1,
        'dia_semana': 2,
        'hora_inicio_minutos': 540,
        'hora_fin_minutos': 1080,
        'abierto': true,
      });
      expect(
        [h.diaSemana, h.horaInicioMinutos, h.horaFinMinutos],
        [2, 540, 1080],
      );
      final b = bloqueoDeJson({
        'id': 4,
        'inicio': '2026-12-19T06:00:00+00:00',
        'fin': '2026-12-20T06:00:00+00:00',
        'motivo': null,
        'serie_id': 'abc',
        'todo_el_dia': true,
      });
      expect(b.motivo, isNull);
      expect(b.serieId, 'abc');
      expect(b.todoElDia, isTrue);
      expect(b.fin.toUtc(), DateTime.utc(2026, 12, 20, 6));
    });

    test('promoción: el tipo de premio por nombre', () {
      final p = promocionDeJson({
        'id': 1,
        'nombre': 'Lealtad',
        'visitas_necesarias': 10,
        'tipo_premio': 'descuento',
        'descuento_porcentaje': 20,
        'activa': true,
        'creada_en': '2026-01-01T00:00:00+00:00',
      });
      expect(p.tipoPremio, TipoPremio.descuento);
      expect(p.descuentoPorcentaje, 20);
      final g = promocionDeJson({
        'id': 2,
        'nombre': 'Gratis',
        'visitas_necesarias': 5,
        'tipo_premio': 'servicioGratis',
        'descuento_porcentaje': null,
        'activa': false,
        'creada_en': '2026-01-01T00:00:00+00:00',
      });
      expect(g.tipoPremio, TipoPremio.servicioGratis);
      expect(g.descuentoPorcentaje, isNull);
      expect(g.activa, isFalse);
    });
  });

  group('ajustes', () {
    test('nombre del negocio, modo y colores', () {
      final a = ajustesDeJson(
        nombreNegocio: 'Mi negocio',
        filas: [
          {'clave': 'modo', 'valor': 'oscuro'},
          {'clave': 'color_principal', 'valor': '#112233'},
          {'clave': 'color_texto_claro', 'valor': '#445566'},
          {'clave': 'color_texto_oscuro', 'valor': '#778899'},
        ],
      );
      expect(a.nombre, 'Mi negocio');
      expect(a.oscuro, isTrue);
      expect(a.colorPrincipal, 0xFF112233);
      expect(a.colorTextoClaro, 0xFF445566);
      expect(a.colorTextoOscuro, 0xFF778899);
    });

    test('sin filas, los valores por defecto', () {
      final a = ajustesDeJson(nombreNegocio: null, filas: const []);
      expect(a.nombre, 'Agenda Check');
      expect(a.oscuro, isFalse);
    });

    test('filas a escribir', () {
      expect(ajustesAFilas(oscuro: false, principal: 0xFF112233), {
        'modo': 'claro',
        'color_principal': '#112233',
      });
      expect(ajustesAFilas(), isEmpty);
    });
  });
}
