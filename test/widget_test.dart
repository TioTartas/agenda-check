import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:agenda_check/main.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/pantallas/premios_pendientes_pagina.dart';

import 'ayuda_citas.dart';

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
  testWidgets('La pantalla de inicio muestra las tarjetas', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(bd)));
    await _esperar(tester);

    expect(find.textContaining('Agenda Check'), findsWidgets);
    expect(find.text('Citas'), findsOneWidget);
    expect(find.text('Servicios'), findsOneWidget);
    expect(find.text('Clientes'), findsOneWidget);
    expect(find.text('Fidelidad'), findsOneWidget);
    expect(find.text('Jornada laboral'), findsOneWidget);
    expect(find.text('Bloqueos'), findsOneWidget);
    expect(find.text('Disponibilidad'), findsOneWidget);
    expect(find.text('Respaldo'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('El aviso de respaldo aparece si toca avisar', (tester) async {
    // Nunca respaldado y el recordatorio (todos los días) ya pasó.
    final ahora = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'respaldo_dia': ahora.weekday,
      'respaldo_minutos': 0,
    });
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(
      MaterialApp(home: InicioPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);

    expect(find.text('Nunca · toca respaldar'), findsOneWidget);
    expect(
      find.byTooltip('No has hecho tu respaldo de esta semana.'),
      findsOneWidget,
    );
    expect(find.text('Respaldar ahora'), findsNothing);

    await _cerrar(tester, bd);
  });

  testWidgets('El aviso no aparece con un respaldo reciente', (tester) async {
    final ahora = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'respaldo_dia': ahora.weekday,
      'respaldo_minutos': 0,
      'respaldo_ultimo': ahora.millisecondsSinceEpoch,
    });
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;

    await tester.pumpWidget(
      MaterialApp(home: InicioPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);

    expect(find.textContaining('toca respaldar'), findsNothing);
    expect(find.text('Hoy'), findsWidgets);
    expect(
      find.byTooltip('No has hecho tu respaldo de esta semana.'),
      findsNothing,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('El inicio muestra datos vivos, siguiente cita y premios', (
    tester,
  ) async {
    final fijo = DateTime(2026, 12, 9, 10);
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.runAsync(() async {
      final cliente = await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Valeria Ruiz'));
      final servicio = await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 30),
          );
      final hoy = fijo;
      final inicio = DateTime(hoy.year, hoy.month, hoy.day, 12);
      await insertarCitaDirecta(
        bd,
        clienteId: cliente,
        servicioId: servicio,
        inicio: inicio,
        fin: inicio.add(const Duration(minutes: 30)),
      );
      final promo = await bd
          .into(bd.promociones)
          .insert(
            PromocionesCompanion.insert(
              nombre: 'P',
              visitasNecesarias: 3,
              tipoPremio: TipoPremio.servicioGratis,
            ),
          );
      for (var i = 0; i < 2; i++) {
        await bd
            .into(bd.premios)
            .insert(
              PremiosCompanion.insert(
                clienteId: cliente,
                promocionId: promo,
                ganadoEl: hoy,
              ),
            );
      }
    });

    await tester.pumpWidget(
      MaterialApp(
        home: InicioPagina(datos: DatosLocales(bd), reloj: () => fijo),
      ),
    );
    await _esperar(tester);

    expect(find.text('1 registrado'), findsOneWidget);
    expect(find.text('1 activo'), findsOneWidget);
    expect(find.textContaining('Buen'), findsOneWidget);
    expect(find.text('Siguiente: Valeria Ruiz'), findsOneWidget);
    expect(find.text('2 premios por entregar'), findsOneWidget);
    expect(find.text('2 premios pendientes'), findsOneWidget);

    // El encabezado va de lado a lado: Ajustes alineado con las tarjetas.
    final ajustes = tester.getRect(find.byTooltip('Ajustes'));
    final tarjeta = tester.getRect(find.text('Citas'));
    expect(ajustes.right, closeTo(1152 - 24, 0.5));
    expect(tarjeta.right, lessThan(ajustes.right));

    // La pastilla abre la lista de clientes con premios por entregar.
    await tester.tap(find.text('2 premios por entregar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PremiosPendientesPagina), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
