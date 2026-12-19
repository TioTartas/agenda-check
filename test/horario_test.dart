import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/horarios_repo.dart';
import 'package:agenda_check/pantallas/horario_pagina.dart';

void main() {
  late BaseDeDatos bd;

  setUp(() => bd = BaseDeDatos(NativeDatabase.memory()));
  tearDown(() async => bd.close());

  test('guardar un día dos veces actualiza el mismo registro', () async {
    await guardarHorarioDia(
      bd,
      diaSemana: 1,
      abierto: true,
      inicioMinutos: 540,
      finMinutos: 1020,
    );
    await guardarHorarioDia(
      bd,
      diaSemana: 1,
      abierto: true,
      inicioMinutos: 600,
      finMinutos: 1080,
    );
    final filas = await bd.select(bd.horariosBase).get();
    expect(filas.length, 1);
    expect(filas.first.horaInicioMinutos, 600);
    expect(filas.first.horaFinMinutos, 1080);
  });

  test('fin menor o igual que inicio lanza error', () async {
    expect(
      () => guardarHorarioDia(
        bd,
        diaSemana: 2,
        abierto: true,
        inicioMinutos: 600,
        finMinutos: 600,
      ),
      throwsArgumentError,
    );
    expect(
      () => guardarHorarioDia(
        bd,
        diaSemana: 2,
        abierto: true,
        inicioMinutos: 600,
        finMinutos: 500,
      ),
      throwsArgumentError,
    );
  });

  test('aplicarATodosLosDias deja 7 días abiertos y respeta upsert', () async {
    await guardarHorarioDia(
      bd,
      diaSemana: 3,
      abierto: false,
      inicioMinutos: 600,
      finMinutos: 700,
    );
    await aplicarATodosLosDias(bd, inicioMinutos: 540, finMinutos: 1260);
    final filas = await bd.select(bd.horariosBase).get();
    expect(filas.length, 7);
    expect(
      filas.every(
        (f) =>
            f.abierto && f.horaInicioMinutos == 540 && f.horaFinMinutos == 1260,
      ),
      isTrue,
    );
  });

  testWidgets('muestra los días cerrados con la bd vacía', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: HorarioPagina(datos: DatosLocales(bd))),
    );
    await tester.pump();
    expect(find.text('Lunes'), findsOneWidget);
    expect(find.text('Cerrado'), findsWidgets);
    // Desmonta la pantalla para que drift cancele su stream y no queden timers.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
