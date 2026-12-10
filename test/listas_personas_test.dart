import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/pantallas/agenda_pagina.dart';
import 'package:nails_check/pantallas/clienta_detalle_pagina.dart';
import 'package:nails_check/pantallas/clientas_pagina.dart';
import 'package:nails_check/widgets/avatar_iniciales.dart';

Widget _app(Widget hijo) => MaterialApp(
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('es')],
  locale: const Locale('es'),
  home: hijo,
);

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
  testWidgets('Clientas muestra el avatar con iniciales', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(
      () => bd
          .into(bd.clientas)
          .insert(ClientasCompanion.insert(nombre: 'Ana Pérez')),
    );
    await tester.pumpWidget(_app(ClientasPagina(bd: bd)));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.byType(AvatarIniciales), findsOneWidget);
    expect(find.text('AP'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Clientas vacía ofrece agregar la primera', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(_app(ClientasPagina(bd: bd)));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Aún no tienes clientas'), findsOneWidget);
    await tester.tap(find.text('Agregar la primera'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ClientaDetallePagina), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Agenda vacía muestra Nueva cita en el estado vacío', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(_app(AgendaPagina(bd: bd)));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('No hay citas este día.'), findsOneWidget);
    // Botón del estado vacío y botón flotante.
    expect(find.text('Nueva cita'), findsNWidgets(2));

    await _cerrar(tester, bd);
  });
}
