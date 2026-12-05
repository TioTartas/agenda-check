import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nails_check/datos/ajustes_repo.dart';
import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  testWidgets(
    'el engrane abre Ajustes y cambiar el nombre actualiza el inicio',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1152, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bd = (await tester.runAsync(
        () async => BaseDeDatos(NativeDatabase.memory()),
      ))!;

      await tester.pumpWidget(NailsCheckApp(bd: bd));
      await _esperar(tester);
      expect(find.text('nailsCheck'), findsWidgets);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.text('Ajustes'), findsOneWidget);
      expect(find.text('Nombre del negocio'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Salón Luna');
      await tester.tap(find.text('Guardar'));
      await _esperar(tester);
      expect(find.text('Nombre guardado.'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.text('Salón Luna'), findsOneWidget);

      await _cerrar(tester, bd);
    },
  );

  testWidgets('elegir un color en el diálogo lo guarda', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(NailsCheckApp(bd: bd));
    await _esperar(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    await tester.tap(find.text('Color principal'));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.widgetWithText(TextField, 'Código'), '1565c0');
    await tester.pump();
    await tester.tap(find.text('Aplicar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    final a = (await tester.runAsync(() => leerAjustesNegocio(bd)))!;
    expect(a.colorPrincipal, 0xFF1565C0);
    expect(find.text('#1565C0'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('muestra los tres colores y avisa si el contraste es bajo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(NailsCheckApp(bd: bd));
    await _esperar(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(find.text('Color de fondo'), findsOneWidget);
    expect(find.text('Color principal'), findsOneWidget);
    expect(find.text('Color del texto'), findsOneWidget);
    expect(find.text('Vista previa'), findsOneWidget);
    expect(
      find.text('El texto podría leerse mal con este fondo'),
      findsNothing,
    );

    await tester.runAsync(
      () => guardarColores(bd, fondo: 0xFFFFFFFF, texto: 0xFFEEEEEE),
    );
    await _esperar(tester);
    expect(
      find.text('El texto podría leerse mal con este fondo'),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });
}
