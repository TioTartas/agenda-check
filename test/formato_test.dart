import 'package:flutter_test/flutter_test.dart';
import 'package:nails_check/logica/formato.dart';

void main() {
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
