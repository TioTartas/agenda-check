import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/datos/ajustes_respaldo.dart';
import 'package:agenda_check/logica/recordatorio.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // 2026-12-04 es viernes. Recordatorio: viernes 21:00.
  const dia = 5;
  const min = 21 * 60;
  final viernes = DateTime(2026, 12, 4, 21, 0);

  bool avisa(DateTime ahora, [DateTime? ultimo]) =>
      debeAvisar(dia: dia, minutos: min, ahora: ahora, ultimoRespaldo: ultimo);

  group('momentos', () {
    test('previo y siguiente', () {
      final ahora = DateTime(2026, 12, 2, 10);
      expect(
        momentoPrevio(dia: dia, minutos: min, ahora: ahora),
        DateTime(2026, 11, 27, 21),
      );
      expect(momentoSiguiente(dia: dia, minutos: min, ahora: ahora), viernes);
    });

    test('justo en R, R es el previo', () {
      expect(momentoPrevio(dia: dia, minutos: min, ahora: viernes), viernes);
      expect(
        momentoSiguiente(dia: dia, minutos: min, ahora: viernes),
        DateTime(2026, 12, 11, 21),
      );
    });
  });

  group('debeAvisar', () {
    final viejo = viernes.subtract(const Duration(days: 8));
    test('jueves no avisa si respaldó en el ciclo anterior', () {
      expect(avisa(DateTime(2026, 12, 3, 12), DateTime(2026, 11, 28)), isFalse);
    });
    test('viernes 20:59 no avisa (respaldo del ciclo anterior)', () {
      expect(
        avisa(DateTime(2026, 12, 4, 20, 59), DateTime(2026, 11, 28)),
        isFalse,
      );
    });
    test('viernes 21:00 avisa con respaldo de hace 8 días', () {
      expect(avisa(viernes, viejo), isTrue);
    });
    test('sin respaldo avisa', () {
      expect(avisa(viernes), isTrue);
    });
    test('no avisa si respaldó el miércoles', () {
      expect(avisa(viernes, DateTime(2026, 12, 2, 9)), isFalse);
    });
    test('sigue avisando el sábado si no respaldó', () {
      expect(avisa(DateTime(2026, 12, 5, 10), viejo), isTrue);
    });
    test('deja de avisar tras respaldar el sábado', () {
      expect(
        avisa(DateTime(2026, 12, 5, 11), DateTime(2026, 12, 5, 10)),
        isFalse,
      );
    });
  });

  group('proximosRecordatorios', () {
    test('lista los próximos viernes', () {
      final l = proximosRecordatorios(
        dia: dia,
        minutos: min,
        ahora: DateTime(2026, 12, 2),
        cuantos: 3,
      );
      expect(l, [
        DateTime(2026, 12, 4, 21),
        DateTime(2026, 12, 11, 21),
        DateTime(2026, 12, 18, 21),
      ]);
    });
    test('omite el próximo viernes si ya respaldó en su ciclo', () {
      final l = proximosRecordatorios(
        dia: dia,
        minutos: min,
        ahora: DateTime(2026, 12, 3),
        ultimoRespaldo: DateTime(2026, 12, 2),
        cuantos: 3,
      );
      expect(l.first, DateTime(2026, 12, 11, 21));
      expect(l.length, 3);
    });
    test('cambio de día a lunes', () {
      final l = proximosRecordatorios(
        dia: 1,
        minutos: 9 * 60,
        ahora: DateTime(2026, 12, 4),
        cuantos: 2,
      );
      expect(l, [DateTime(2026, 12, 7, 9), DateTime(2026, 12, 14, 9)]);
    });
    test('por defecto 8', () {
      expect(
        proximosRecordatorios(dia: dia, minutos: min, ahora: viernes).length,
        8,
      );
    });
  });

  group('AjustesRespaldo', () {
    test('valores por defecto y guardado', () async {
      SharedPreferences.setMockInitialValues({});
      var a = await AjustesRespaldo.cargar();
      expect(a.ultimoRespaldo, isNull);
      expect(a.diaRecordatorio, 5);
      expect(a.minutosRecordatorio, isNull);
      expect(a.destino, DestinoRespaldo.nube);

      final f = DateTime(2026, 12, 1, 8, 30);
      await a.guardarUltimoRespaldo(f);
      await a.guardarRecordatorio(1, 600);
      await a.guardarDestino(DestinoRespaldo.local);
      a = await AjustesRespaldo.cargar();
      expect(a.ultimoRespaldo, f);
      expect(a.diaRecordatorio, 1);
      expect(a.minutosRecordatorio, 600);
      expect(a.destino, DestinoRespaldo.local);
    });
  });
}
