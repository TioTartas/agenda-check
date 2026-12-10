import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/logica/disponibilidad.dart';

void main() {
  pruebasHuecos();
  final fecha = DateTime(2030, 5, 10);
  final antes = DateTime(2030, 5, 1);
  const jornada = JornadaDia(
    abierto: true,
    inicioMinutos: 540,
    finMinutos: 720,
  );

  DateTime h(int hh, int mm, [int dia = 10]) => DateTime(2030, 5, dia, hh, mm);

  List<DateTime> calc({
    JornadaDia? j = jornada,
    int dur = 45,
    List<Intervalo> ocupados = const [],
    DateTime? ahora,
    int? gracia,
  }) => calcularHorasDisponibles(
    fecha: fecha,
    duracionMinutos: dur,
    jornada: j,
    ocupados: ocupados,
    ahora: ahora ?? antes,
    graciaMinutos: gracia ?? minutosDeGracia,
  );

  test('día cerrado devuelve vacío', () {
    expect(
      calc(
        j: const JornadaDia(
          abierto: false,
          inicioMinutos: 540,
          finMinutos: 720,
        ),
      ),
      isEmpty,
    );
  });

  test('jornada null devuelve vacío', () {
    expect(calc(j: null), isEmpty);
  });

  test('jornada 9-12 con 45 min: primera 9:00, última 11:15, paso 15', () {
    final r = calc();
    expect(r.first, h(9, 0));
    expect(r.last, h(11, 15));
    expect(r.length, 10);
    expect(r[1], h(9, 15));
  });

  test('un bloqueo 10-11 quita las que se cruzan y deja 9:15 y 11:00', () {
    final r = calc(
      ocupados: [Intervalo(inicio: h(10, 0), fin: h(11, 0))],
    );
    expect(r, contains(h(9, 15)));
    expect(r, contains(h(11, 0)));
    expect(r, isNot(contains(h(9, 30))));
    expect(r, isNot(contains(h(10, 0))));
    expect(r, isNot(contains(h(10, 45))));
  });

  test('ocupado de varios días deja todo vacío', () {
    final r = calc(
      ocupados: [Intervalo(inicio: h(0, 0, 9), fin: h(0, 0, 12))],
    );
    expect(r, isEmpty);
  });

  test('servicio más largo que la jornada devuelve vacío', () {
    expect(calc(dur: 200), isEmpty);
  });

  test('ahora a media mañana quita las horas pasadas', () {
    final r = calc(ahora: h(10, 0), gracia: 0);
    expect(r.first, h(10, 0));
    expect(r, isNot(contains(h(9, 45))));
  });

  test('gracia: a las 9:05 sigue disponible 9:00', () {
    expect(calc(ahora: h(9, 5)), contains(h(9, 0)));
  });

  test('gracia: a las 9:15 sigue disponible 9:00 (límite incluido)', () {
    expect(calc(ahora: h(9, 15)), contains(h(9, 0)));
  });

  test('gracia: a las 9:16 ya no está 9:00 pero sí 9:15', () {
    final r = calc(ahora: h(9, 16));
    expect(r, isNot(contains(h(9, 0))));
    expect(r, contains(h(9, 15)));
  });

  test('graciaMinutos 0 se comporta como antes', () {
    final r = calc(ahora: h(9, 5), gracia: 0);
    expect(r, isNot(contains(h(9, 0))));
    expect(r.first, h(9, 15));
    expect(calc(ahora: h(9, 0), gracia: 0), contains(h(9, 0)));
  });

  test('graciaMinutos negativo lanza ArgumentError', () {
    expect(() => calc(gracia: -1), throwsArgumentError);
  });

  test('ahora en un día anterior no quita nada', () {
    expect(calc(ahora: h(23, 0, 9)).length, 10);
  });

  test('duración de 75 minutos funciona', () {
    final r = calc(dur: 75);
    expect(r.first, h(9, 0));
    expect(r.last, h(10, 45));
  });

  test('duración o paso no positivos lanzan ArgumentError', () {
    expect(() => calc(dur: 0), throwsArgumentError);
    expect(
      () => calcularHorasDisponibles(
        fecha: fecha,
        duracionMinutos: 30,
        jornada: jornada,
        ocupados: const [],
        ahora: antes,
        pasoMinutos: 0,
      ),
      throwsArgumentError,
    );
  });
}

void pruebasHuecos() {
  final dia = DateTime(2026, 12, 9);
  Intervalo oc(int h1, int h2) => Intervalo(
    inicio: DateTime(2026, 12, 9, h1),
    fin: DateTime(2026, 12, 9, h2),
  );
  const jornada = JornadaDia(
    abierto: true,
    inicioMinutos: 540,
    finMinutos: 1080,
  );
  int huecos(
    List<Intervalo> o, {
    int desde = 540,
    int minimo = 60,
    JornadaDia? j = jornada,
  }) => contarHuecos(
    fecha: dia,
    jornada: j,
    ocupados: o,
    desdeMinutos: desde,
    minimoMinutos: minimo,
  );

  test('contarHuecos', () {
    expect(huecos([]), 1);
    expect(huecos([oc(12, 13)]), 2);
    expect(huecos([oc(9, 17), oc(10, 12)], minimo: 60), 1); // solapados
    expect(huecos([oc(9, 17), oc(16, 20)]), 0); // se sale de la jornada
    expect(huecos([oc(9, 17)], minimo: 90), 0); // tramo corto
    expect(huecos([oc(9, 17)], minimo: 60), 1);
    expect(huecos([], desde: 1100), 0); // ya pasó
    expect(
      huecos(
        [],
        j: const JornadaDia(abierto: false, inicioMinutos: 0, finMinutos: 0),
      ),
      0,
    );
    expect(huecos([], j: null), 0);
    expect(huecos([oc(12, 13)], desde: 12 * 60), 1);
  });
}
