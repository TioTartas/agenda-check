import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/calendario_inicio.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<BaseDeDatos> _bd(WidgetTester tester) async {
  return (await tester.runAsync(() async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    for (var d = 1; d <= 7; d++) {
      await bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: d,
              horaInicioMinutos: 9 * 60,
              horaFinMinutos: 21 * 60,
            ),
          );
    }
    return bd;
  }))!;
}

Future<void> _montar(WidgetTester tester, BaseDeDatos bd, int hora) async {
  tester.view.physicalSize = const Size(1000, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final n = DateTime.now();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CalendarioInicio(
          datos: DatosLocales(bd),
          reloj: () => DateTime(n.year, n.month, n.day, hora),
        ),
      ),
    ),
  );
  await _esperar(tester);
}

ScrollPosition _pos(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
    .controller!
    .position;

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  testWidgets('A las 20:00 el scroll deja visible la hora actual', (
    tester,
  ) async {
    final bd = await _bd(tester);
    await _montar(tester, bd, 20);
    expect(_pos(tester).pixels, greaterThan(0));
    final area = tester.getRect(find.byType(SingleChildScrollView));
    final y19 = tester.getCenter(find.text('19:00')).dy;
    expect(y19, inInclusiveRange(area.top, area.bottom));
    await _cerrar(tester, bd);
  });

  testWidgets('Antes de abrir el scroll queda arriba', (tester) async {
    final bd = await _bd(tester);
    await _montar(tester, bd, 8);
    expect(_pos(tester).pixels, 0);
    await _cerrar(tester, bd);
  });

  testWidgets('Otro día queda arriba y Hoy vuelve a la hora actual', (
    tester,
  ) async {
    final bd = await _bd(tester);
    await _montar(tester, bd, 20);
    final enHoy = _pos(tester).pixels;
    expect(enHoy, greaterThan(0));

    await tester.tap(find.byTooltip('Día siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(_pos(tester).pixels, 0);

    await tester.tap(find.text('Hoy'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(_pos(tester).pixels, closeTo(enHoy, 0.5));

    // Estando ya en hoy y con scroll movido, "Hoy" lo reposiciona.
    _pos(tester).jumpTo(0);
    await tester.pump();
    await tester.tap(find.text('Hoy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_pos(tester).pixels, closeTo(enHoy, 0.5));
    await _cerrar(tester, bd);
  });
}
