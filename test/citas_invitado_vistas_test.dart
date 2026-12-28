import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/logica/tema.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/pantallas/agenda_pagina.dart';
import 'package:agenda_check/pantallas/calendario_inicio.dart';
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/avatar_iniciales.dart';
import 'package:agenda_check/widgets/invitado.dart';

import 'ayuda_citas.dart';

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

// Una cita de invitado (Mariana) y una de cliente (Ana) hoy. Devuelve la base.
Future<BaseDeDatos> _bd(
  WidgetTester tester, {
  int horaInvitado = 10,
  int minutosInvitado = 60,
  int horaCliente = 15,
}) async {
  final bd = BaseDeDatos(NativeDatabase.memory());
  await tester.runAsync(() async {
    final cliente = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    final servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 30),
        );
    final n = DateTime.now();
    final ini = DateTime(n.year, n.month, n.day, horaInvitado);
    await insertarCitaDirecta(
      bd,
      invitadoNombre: 'Mariana',
      servicioId: servicio,
      inicio: ini,
      fin: ini.add(Duration(minutes: minutosInvitado)),
    );
    final ini2 = DateTime(n.year, n.month, n.day, horaCliente);
    await insertarCitaDirecta(
      bd,
      clienteId: cliente,
      servicioId: servicio,
      inicio: ini2,
      fin: ini2.add(const Duration(hours: 1)),
    );
  });
  return bd;
}

void main() {
  // Con la fuente real: la de las pruebas es más ancha y marcaría desbordes
  // que no existen.
  setUpAll(() async {
    final fuente = FontLoader('Nunito');
    for (final peso in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
      final bytes = File('assets/fonts/Nunito-$peso.ttf').readAsBytesSync();
      fuente.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await fuente.load();
  });

  testWidgets('Agenda: la cita de invitado lleva avatar y etiqueta', (
    tester,
  ) async {
    final bd = await _bd(tester);
    await tester.pumpWidget(_app(AgendaPagina(datos: DatosLocales(bd))));
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsOneWidget);
    expect(find.byType(EtiquetaInvitado), findsOneWidget);
    // La cita normal conserva sus iniciales.
    expect(find.byType(AvatarIniciales), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Detalle: avatar, etiqueta y fila Cliente del invitado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _bd(tester);
    final id = (await tester.runAsync(
      () => (bd.select(bd.citas)..limit(1)).getSingle().then((c) => c.id),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: id),
      ),
    );
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsOneWidget);
    expect(find.byType(EtiquetaInvitado), findsOneWidget);
    expect(find.text('Mariana'), findsOneWidget);
    expect(find.text('Invitado · sin registrar'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('Calendario: avatar, etiqueta si cabe, sin overflow y Primera '
      'visita en la siguiente', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Mariana 13:00-15:00 (siguiente, alta); otro invitado corto no existe:
    // el bloque corto se prueba abajo con otra base.
    final bd = await _bd(tester, horaInvitado: 13, minutosInvitado: 120);
    final n = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarioInicio(
            datos: DatosLocales(bd),
            reloj: () => DateTime(n.year, n.month, n.day, 12),
          ),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsOneWidget);
    expect(find.byType(EtiquetaInvitado), findsOneWidget);
    expect(find.text('Primera visita · sin registrar'), findsOneWidget);
    expect(find.textContaining('Lleva'), findsNothing);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Calendario: bloque compacto ancho muestra avatar y etiqueta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // 30 minutos: bloque compacto. No es la siguiente (la cita de Ana es antes).
    final bd = await _bd(
      tester,
      horaInvitado: 13,
      minutosInvitado: 30,
      horaCliente: 15,
    );
    final n = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarioInicio(
            datos: DatosLocales(bd),
            reloj: () => DateTime(n.year, n.month, n.day, 12),
          ),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsOneWidget);
    expect(find.byType(EtiquetaInvitado), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Calendario: bloque compacto angosto, sin etiqueta ni overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _bd(
      tester,
      horaInvitado: 13,
      minutosInvitado: 30,
      horaCliente: 15,
    );
    final n = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 500,
              child: CalendarioInicio(
                datos: DatosLocales(bd),
                reloj: () => DateTime(n.year, n.month, n.day, 12),
              ),
            ),
          ),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsOneWidget);
    expect(find.byType(EtiquetaInvitado), findsNothing);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Inicio en celular angosto no desborda con invitado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final bd = await _bd(tester, horaInvitado: 13, minutosInvitado: 120);
    final n = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        theme: temaDe(const AjustesNegocio()),
        home: InicioPagina(
          datos: DatosLocales(bd),
          reloj: () => DateTime(n.year, n.month, n.day, 12),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.byType(AvatarInvitado), findsWidgets);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Inicio: "Siguiente" marca al invitado', (tester) async {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final bd = await _bd(tester, horaInvitado: 13, minutosInvitado: 30);
    final n = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: InicioPagina(
          datos: DatosLocales(bd),
          reloj: () => DateTime(n.year, n.month, n.day, 12),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Siguiente: Mariana · Invitado'), findsOneWidget);
    await _cerrar(tester, bd);
  });
}
