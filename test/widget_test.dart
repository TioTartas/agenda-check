import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/main.dart';

void main() {
  testWidgets('La pantalla de inicio muestra Servicios y Clientas', (WidgetTester tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    addTearDown(() => bd.close());

    await tester.pumpWidget(NailsCheckApp(bd: bd));

    expect(find.text('nailsCheck'), findsWidgets);
    expect(find.text('Agenda'), findsOneWidget);
    expect(find.text('Servicios'), findsOneWidget);
    expect(find.text('Clientas'), findsOneWidget);
    expect(find.text('Promociones'), findsOneWidget);
    expect(find.text('Jornada laboral'), findsOneWidget);
    expect(find.text('Bloqueos'), findsOneWidget);
    expect(find.text('Disponibilidad'), findsOneWidget);
  });
}
