import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/main.dart';

void main() {
  testWidgets('La app usa textos en español y la semana empieza en lunes', (
    WidgetTester tester,
  ) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await tester.pump();

    final context = tester.element(find.text('Servicios'));
    final l10n = MaterialLocalizations.of(context);
    expect(l10n.cancelButtonLabel.toLowerCase(), 'cancelar');
    expect(l10n.okButtonLabel.toLowerCase(), 'aceptar');
    expect(l10n.firstDayOfWeekIndex, 1);
    expect(Localizations.localeOf(context).languageCode, 'es');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });

  testWidgets('showDatePicker se muestra en español', (
    WidgetTester tester,
  ) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await tester.pump();

    final context = tester.element(find.text('Servicios'));
    showDatePicker(
      context: context,
      initialDate: DateTime(2026, 3, 10),
      firstDate: DateTime(2026),
      lastDate: DateTime(2027),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('ACEPTAR'), findsOneWidget);
    expect(find.text('Seleccionar fecha'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
