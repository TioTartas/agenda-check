import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<BaseDeDatos> _crearBd(WidgetTester tester, DateTime manana) async {
  return (await tester.runAsync(() async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    for (var d = 1; d <= 7; d++) {
      await bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: d,
              horaInicioMinutos: 9 * 60,
              horaFinMinutos: 19 * 60,
            ),
          );
    }
    await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
    // Una cita mañana a las 12:00 para que esa hora no esté libre.
    final c = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    final inicio = DateTime(manana.year, manana.month, manana.day, 12);
    await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: c,
            servicioId: 1,
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 1)),
          ),
        );
    return bd;
  }))!;
}

Widget _app(Widget hijo) => MaterialApp(home: hijo);

Future<void> _elegirCliente(WidgetTester tester) async {
  await tester.tap(find.text('Ana'));
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
}

Future<void> _elegirServicio(WidgetTester tester) async {
  await tester.tap(find.text('Manicure'));
  await tester.pump(const Duration(seconds: 1));
}

// Con día ya puesto: cliente -> servicio -> (día) -> paso 4.
Future<void> _hastaHora(WidgetTester tester) async {
  await _elegirCliente(tester);
  await _elegirServicio(tester);
  await tester.tap(find.text('Siguiente'));
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  final n = DateTime.now();
  final manana = DateTime(n.year, n.month, n.day + 1);

  testWidgets('el flujo avanza solo de cliente a servicio y a día', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(bd: bd, fechaInicial: manana)),
    );
    await _esperar(tester);
    expect(find.text('Paso 1 de 4 · Cliente'), findsOneWidget);
    expect(find.text('Atrás'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await _elegirCliente(tester);
    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);
    expect(find.text('60 min · Sin precio'), findsOneWidget);

    await _elegirServicio(tester);
    expect(find.text('Paso 3 de 4 · Día'), findsOneWidget);
    // El día ya viene puesto: Siguiente habilitado.
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('Paso 4 de 4 · Hora'), findsOneWidget);
    expect(find.text('Guardar cita'), findsOneWidget);
    expect(find.text('Notas (opcional)', skipOffstage: false), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('horaInicial se marca sola cuando el servicio cabe', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(
        CitaFormularioPagina(
          bd: bd,
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 10),
        ),
      ),
    );
    await _esperar(tester);
    await _elegirCliente(tester);
    await _elegirServicio(tester);
    await _esperar(tester);
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '10:00'),
    );
    expect(chip.selected, isTrue);
    expect(find.textContaining('no cabe'), findsNothing);
    expect(find.text('Termina a las 11:00'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('horaInicial que no cabe avisa y elegir otra lo quita', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(
        CitaFormularioPagina(
          bd: bd,
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 12),
        ),
      ),
    );
    await _esperar(tester);
    await _hastaHora(tester);

    expect(
      find.text('A las 12:00 no cabe este servicio. Elige otra hora.'),
      findsOneWidget,
    );
    expect(
      tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((c) => c.selected),
      isEmpty,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pump();
    expect(find.textContaining('no cabe'), findsNothing);

    await _cerrar(tester, bd);
  });

  testWidgets('Atrás regresa y conserva lo elegido', (tester) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(bd: bd, fechaInicial: manana)),
    );
    await _esperar(tester);
    await _hastaHora(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pump();

    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Paso 3 de 4 · Día'), findsOneWidget);
    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);
    // Resumen con lo ya elegido.
    expect(find.widgetWithText(ActionChip, 'Ana'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '10:00'), findsOneWidget);

    // Tocar la pastilla de hora salta de nuevo al paso 4.
    await tester.tap(find.widgetWithText(ActionChip, '10:00'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('Paso 4 de 4 · Hora'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '10:00'),
    );
    expect(chip.selected, isTrue);

    await _cerrar(tester, bd);
  });

  testWidgets('guardar crea la cita y cierra con true', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _crearBd(tester, manana);
    bool? resultado;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              resultado = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CitaFormularioPagina(bd: bd, fechaInicial: manana),
                ),
              );
            },
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _hastaHora(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, '15:00'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Sin esmalte');
    await tester.tap(find.text('Guardar cita'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(resultado, isTrue);
    final citas = (await tester.runAsync(() => bd.select(bd.citas).get()))!;
    expect(citas, hasLength(2));
    final nueva = citas.firstWhere((c) => c.id != 1);
    expect(nueva.inicio, DateTime(manana.year, manana.month, manana.day, 15));
    expect(nueva.notas, 'Sin esmalte');

    await _cerrar(tester, bd);
  });

  testWidgets('reprogramar tiene 2 pasos y guarda la nueva hora', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    final detalle = (await tester.runAsync(() => leerCita(bd, 1)))!;
    await tester.pumpWidget(
      _app(CitaFormularioPagina(bd: bd, reprogramar: detalle)),
    );
    await _esperar(tester);

    expect(find.text('Paso 1 de 2 · Día'), findsOneWidget);
    expect(find.text('Reprogramar cita'), findsOneWidget);
    expect(find.textContaining('Ahora:'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(find.text('Paso 2 de 2 · Hora'), findsOneWidget);
    expect(find.text('Notas (opcional)', skipOffstage: false), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '15:00'));
    await tester.pump();
    await tester.tap(find.text('Guardar cambio'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );

    final c = (await tester.runAsync(() => leerCita(bd, 1)))!;
    expect(c.cita.inicio, DateTime(manana.year, manana.month, manana.day, 15));

    await _cerrar(tester, bd);
  });

  testWidgets('clienteInicial empieza en el paso 2 con el cliente', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    final ana = (await tester.runAsync(
      () => bd.select(bd.clientes).getSingle(),
    ))!;
    await tester.pumpWidget(
      _app(CitaFormularioPagina(bd: bd, clienteInicial: ana)),
    );
    await _esperar(tester);

    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Ana'), findsOneWidget);
    await _elegirServicio(tester);
    expect(find.text('Paso 3 de 4 · Día'), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
