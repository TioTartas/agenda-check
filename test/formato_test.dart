import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/logica/formato.dart';

void main() {
  pruebasTablero();
  final d = DateTime(2026, 12, 7, 9, 5); // lunes

  test('fechaCorta', () => expect(fechaCorta(d), '07/12/2026'));
  test('diaMes', () => expect(diaMes(d), '07/12'));
  test('hora', () {
    expect(hora(d), '09:05');
    expect(hora(DateTime(2026, 1, 1, 21, 30)), '21:30');
  });
  test('horaMinutos', () {
    expect(horaMinutos(9 * 60 + 5), '09:05');
    expect(horaMinutos(0), '00:00');
    expect(horaMinutos(21 * 60), '21:00');
  });
  test('diaSemanaCorto', () {
    expect(diaSemanaCorto(1), 'lun');
    expect(diaSemanaCorto(3), 'mié');
    expect(diaSemanaCorto(6), 'sáb');
    expect(diaSemanaCorto(7), 'dom');
  });
  test('diaSemanaNombre', () {
    expect(diaSemanaNombre(1), 'lunes');
    expect(diaSemanaNombre(3), 'miércoles');
    expect(diaSemanaNombre(7), 'domingo');
  });
  test('fechaConDia', () => expect(fechaConDia(d), 'lun 07/12/2026'));
  test('fechaLarga', () {
    expect(fechaLarga(d), 'lunes 7 de diciembre de 2026');
    expect(fechaLarga(DateTime(2026, 3, 1)), 'domingo 1 de marzo de 2026');
  });
}

void pruebasTablero() {
  final ahora = DateTime(2026, 12, 9, 12); // miércoles
  test('haceDias', () {
    expect(haceDias(null, ahora), 'Nunca');
    expect(haceDias(DateTime(2026, 12, 9, 1), ahora), 'Hoy');
    expect(haceDias(DateTime(2026, 12, 8, 23), ahora), 'Ayer');
    expect(haceDias(DateTime(2026, 12, 4), ahora), 'Hace 5 días');
  });
  test('fechaSinAnio', () {
    expect(
      fechaSinAnio(DateTime(2026, 12, 7), DateTime(2026)),
      'lunes 7 de diciembre',
    );
    expect(
      fechaSinAnio(DateTime(2026, 12, 7), DateTime(2027)),
      'lunes 7 de diciembre de 2026',
    );
  });
  test('rangoSemana', () {
    final ahora = DateTime(2026, 12, 20);
    expect(rangoSemana(DateTime(2026, 12, 14), ahora), '14 – 20 dic');
    expect(rangoSemana(DateTime(2026, 11, 30), ahora), '30 nov – 6 dic');
    expect(rangoSemana(DateTime(2026, 12, 28), ahora), '28 dic – 3 ene 2027');
  });
  test('diaRelativo', () {
    expect(diaRelativo(DateTime(2026, 12, 9, 18), ahora), 'hoy');
    expect(diaRelativo(DateTime(2026, 12, 10), ahora), 'mañana');
    expect(diaRelativo(DateTime(2026, 12, 11), ahora), 'viernes');
    expect(diaRelativo(DateTime(2026, 12, 15), ahora), 'martes');
    expect(diaRelativo(DateTime(2026, 12, 16), ahora), '16/12');
  });
  test('saludo', () {
    expect(saludo(DateTime(2026, 1, 1, 4, 59)), 'Buenas noches');
    expect(saludo(DateTime(2026, 1, 1, 5)), 'Buenos días');
    expect(saludo(DateTime(2026, 1, 1, 11, 59)), 'Buenos días');
    expect(saludo(DateTime(2026, 1, 1, 12)), 'Buenas tardes');
    expect(saludo(DateTime(2026, 1, 1, 18, 59)), 'Buenas tardes');
    expect(saludo(DateTime(2026, 1, 1, 19)), 'Buenas noches');
  });
  test('soloFecha y lunesDe', () {
    expect(soloFecha(ahora), DateTime(2026, 12, 9));
    expect(lunesDe(ahora), DateTime(2026, 12, 7));
    expect(lunesDe(DateTime(2026, 12, 13, 8)), DateTime(2026, 12, 7));
  });
}
