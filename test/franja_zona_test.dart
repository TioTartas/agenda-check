import 'package:agenda_check/widgets/franja_zona.dart';
import 'package:agenda_check/widgets/sesion_scope.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'sesion_falsa.dart';

// Reloj de pared que va [horas] adelante del equipo desde el instante [desde].
HoraEnZona _adelantada(int horas, {DateTime? desde}) => (zona, instante) {
  final l = instante.toLocal();
  final igual = DateTime.utc(l.year, l.month, l.day, l.hour, l.minute);
  return desde != null && instante.isBefore(desde)
      ? igual
      : igual.add(Duration(hours: horas));
};

void main() {
  final ahora = DateTime(2026, 12, 20, 10, 30, 45);

  test('zonaDistinta compara horas, ahora y en el próximo año', () {
    bool distinta(HoraEnZona h) => zonaDistinta('X', ahora, horaEnZona: h);
    expect(distinta(_adelantada(0)), isFalse);
    expect(distinta(_adelantada(1)), isTrue);
    expect(distinta(_adelantada(-7)), isTrue);
    // Solo se separan en el horario de verano.
    expect(distinta(_adelantada(1, desde: DateTime(2027, 4))), isTrue);
    // Zona desconocida: sin aviso.
    expect(distinta((_, _) => null), isFalse);
  });

  testWidgets('la franja sale solo con negocio activo y otra zona', (
    tester,
  ) async {
    final control = ControlSesion(SesionFalsa());
    Future<void> montar(int horas) => tester.pumpWidget(
      MaterialApp(
        home: ConFranjaZona(
          control: control,
          horaEnZona: _adelantada(horas),
          child: const Text('app'),
        ),
      ),
    );
    await montar(3);
    expect(find.text(textoFranjaZona), findsNothing);
    control.fijarNegocio(negocioA);
    await tester.pump();
    expect(find.text(textoFranjaZona), findsOneWidget);
    await montar(0);
    expect(find.text(textoFranjaZona), findsNothing);
    expect(find.text('app'), findsOneWidget);
  });
}
