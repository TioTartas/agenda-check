import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/pantallas/cita_formulario_pagina.dart';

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
        .into(bd.clientas)
        .insert(ClientasCompanion.insert(nombre: 'Ana'));
    final inicio = DateTime(manana.year, manana.month, manana.day, 12);
    await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clientaId: c,
            servicioId: 1,
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 1)),
          ),
        );
    return bd;
  }))!;
}

Future<void> _elegirServicio(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<int>));
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Manicure · 60 min').last);
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
}

void main() {
  final n = DateTime.now();
  final manana = DateTime(n.year, n.month, n.day + 1);

  testWidgets('horaInicial se marca sola cuando el servicio cabe', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      MaterialApp(
        home: CitaFormularioPagina(
          bd: bd,
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 10),
        ),
      ),
    );
    await _esperar(tester);
    await _elegirServicio(tester);

    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '10:00'),
    );
    expect(chip.selected, isTrue);
    expect(find.textContaining('no cabe'), findsNothing);
    expect(find.text('Termina a las 11:00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => bd.close());
  });

  testWidgets('horaInicial que no cabe avisa y no marca nada', (tester) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      MaterialApp(
        home: CitaFormularioPagina(
          bd: bd,
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 12),
        ),
      ),
    );
    await _esperar(tester);
    await _elegirServicio(tester);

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

    // Al elegir otra hora a mano el aviso desaparece.
    await tester.tap(find.widgetWithText(ChoiceChip, '10:00'));
    await tester.pump();
    expect(find.textContaining('no cabe'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => bd.close());
  });
}
