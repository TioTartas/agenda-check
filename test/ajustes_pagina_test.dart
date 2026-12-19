import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/main.dart';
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

      await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
      await _esperar(tester);
      expect(find.textContaining('Agenda Check'), findsWidgets);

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
      expect(find.textContaining('Salón Luna'), findsOneWidget);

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

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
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

  testWidgets('muestra modo y colores y avisa si el contraste es bajo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await _esperar(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(find.text('Modo'), findsOneWidget);
    expect(find.text('Color principal'), findsOneWidget);
    expect(find.text('Color del texto'), findsOneWidget);
    expect(find.text('Vista previa'), findsOneWidget);
    expect(
      find.text('El texto podría leerse mal con este fondo'),
      findsNothing,
    );

    await tester.runAsync(() => guardarColores(bd, textoClaro: 0xFFEEEEEE));
    await _esperar(tester);
    expect(
      find.text('El texto podría leerse mal con este fondo'),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('cambiar a modo Oscuro cambia el tema al instante', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await _esperar(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(
      Theme.of(tester.element(find.text('Ajustes'))).brightness,
      Brightness.light,
    );

    await tester.tap(find.text('Oscuro'));
    await _esperar(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(
      Theme.of(tester.element(find.text('Ajustes'))).colorScheme.surface,
      const Color(0xFF121212),
    );
    expect((await tester.runAsync(() => leerAjustesNegocio(bd)))!.oscuro, true);

    await _cerrar(tester, bd);
  });

  testWidgets('los íconos de las tarjetas usan el color del texto', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(() async {
      final b = BaseDeDatos(NativeDatabase.memory());
      await guardarColores(b, textoClaro: 0xFF6A1B9A);
      return b;
    }))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await _esperar(tester);
    await tester.pump(const Duration(seconds: 1));

    for (final icono in [
      Icons.event_note,
      Icons.loyalty,
      Icons.design_services,
      Icons.people,
      Icons.event_available,
      Icons.schedule,
      Icons.block,
      Icons.backup,
    ]) {
      final color = IconTheme.of(tester.element(find.byIcon(icono))).color;
      expect(color, const Color(0xFF6A1B9A), reason: '$icono');
    }

    await _cerrar(tester, bd);
  });
}
