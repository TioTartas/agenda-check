import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/agenda_pagina.dart';
import 'package:agenda_check/pantallas/cliente_detalle_pagina.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/widgets/avatar_iniciales.dart';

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
  testWidgets('Clientes muestra el avatar con iniciales', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(
      () => bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana Pérez')),
    );
    await tester.pumpWidget(_app(ClientesPagina(datos: DatosLocales(bd))));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.byType(AvatarIniciales), findsOneWidget);
    expect(find.text('AP'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Clientes vacío ofrece agregar el primero', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(_app(ClientesPagina(datos: DatosLocales(bd))));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('Aún no tienes clientes'), findsOneWidget);
    await tester.tap(find.text('Agregar el primero'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ClienteDetallePagina), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('Agenda vacía muestra Nueva cita en el estado vacío', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.pumpWidget(_app(AgendaPagina(datos: DatosLocales(bd))));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('No hay citas este día.'), findsOneWidget);
    // Botón del estado vacío y botón flotante.
    expect(find.text('Nueva cita'), findsNWidgets(2));

    await _cerrar(tester, bd);
  });
}
