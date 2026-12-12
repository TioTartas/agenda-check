import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/widgets/texto_servicios.dart';

Widget _en(double ancho, List<String> nombres, {String sufijo = ''}) =>
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: ancho,
            child: TextoServicios(nombres, sufijo: sufijo),
          ),
        ),
      ),
    );

void main() {
  const nombres = ['Manicure en gel', 'Pedicure spa', 'Retiro de gel'];

  testWidgets('muestra todos los servicios cuando caben', (tester) async {
    await tester.pumpWidget(_en(700, nombres));
    expect(
      find.text('Manicure en gel + Pedicure spa + Retiro de gel'),
      findsOneWidget,
    );
  });

  testWidgets('usa la variante compacta cuando el ancho es chico', (
    tester,
  ) async {
    await tester.pumpWidget(_en(200, nombres));
    expect(find.text('Manicure en gel +2'), findsOneWidget);
  });

  testWidgets('el sufijo cuenta para saber si cabe', (tester) async {
    tester.view.physicalSize = const Size(1500, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_en(1300, nombres, sufijo: ' · Programada'));
    expect(find.textContaining('Programada'), findsOneWidget);
    expect(find.textContaining('+2'), findsNothing);
    await tester.pumpWidget(_en(450, nombres, sufijo: ' · Programada'));
    expect(find.text('Manicure en gel +2 · Programada'), findsOneWidget);
  });

  testWidgets('un solo servicio se muestra tal cual', (tester) async {
    await tester.pumpWidget(_en(50, ['Manicure']));
    expect(find.text('Manicure'), findsOneWidget);
  });
}
