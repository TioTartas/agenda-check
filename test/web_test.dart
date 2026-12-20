import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/abrir_base_web.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/main.dart';
import 'package:agenda_check/widgets/escala_web.dart';

void main() {
  test('En web, usar la base local lanza un error', () async {
    final bd = BaseDeDatos(await abrirConexion());
    await expectLater(
      bd.select(bd.clientes).get(),
      throwsA(isA<UnsupportedError>()),
    );
  });

  testWidgets('Falta de configuración muestra el detalle recibido', (
    tester,
  ) async {
    await tester.pumpWidget(const FaltaConfiguracionApp(detalle: 'Solo nube'));
    expect(find.text('Solo nube'), findsOneWidget);
  });

  // Tamaño que ve la app dentro de una ventana de [ventana].
  Future<Size> medir(WidgetTester tester, Size ventana) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = ventana;
    addTearDown(tester.view.reset);
    late Size visto;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => EscalaWeb(child: child!),
        home: Builder(
          builder: (context) {
            visto = MediaQuery.sizeOf(context);
            return const SizedBox.expand();
          },
        ),
      ),
    );
    return visto;
  }

  testWidgets('EscalaWeb no cambia nada hasta 1280 x 800', (tester) async {
    for (final v in const [Size(390, 844), Size(820, 1180), Size(1280, 800)]) {
      expect(await medir(tester, v), v);
    }
  });

  testWidgets('EscalaWeb agranda en proporción y tiene tope', (tester) async {
    expect(await medir(tester, const Size(1920, 1200)), const Size(1280, 800));
    expect(await medir(tester, const Size(5120, 3200)), const Size(2560, 1600));
  });
}
