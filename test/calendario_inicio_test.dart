import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/tablas.dart' show EstadoCita;
import 'package:agenda_check/pantallas/calendario_inicio.dart';
import 'package:agenda_check/logica/formato.dart';
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/selector_capsula.dart';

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

Future<void> _insertarCita(BaseDeDatos bd) async {
  final clienteId = await bd
      .into(bd.clientes)
      .insert(ClientesCompanion.insert(nombre: 'Ana'));
  final servicioId = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
      );
  final n = DateTime.now();
  final inicio = DateTime(n.year, n.month, n.day, 10);
  await bd
      .into(bd.citas)
      .insert(
        CitasCompanion.insert(
          clienteId: clienteId,
          servicioId: servicioId,
          inicio: inicio,
          fin: inicio.add(const Duration(hours: 1)),
        ),
      );
}

void main() {
  testWidgets(
    'SelectorCapsula: la opción elegida es píldora y cambia al tocar',
    (tester) async {
      var valor = 'a';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SelectorCapsula<String>(
                  opciones: const [('a', 'Día'), ('b', 'Semana')],
                  valor: valor,
                  onChanged: (v) => setState(() => valor = v),
                ),
              ),
            ),
          ),
        ),
      );
      final elegida = find.byKey(const ValueKey('selector_capsula_elegida'));
      ShapeDecoration deco() =>
          (tester.widget<DecoratedBox>(elegida).decoration) as ShapeDecoration;
      expect(deco().shape, isA<StadiumBorder>());
      expect(tester.getSize(elegida).height, 36);
      final x0 = tester.getCenter(elegida).dx;

      await tester.tap(find.text('Semana'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(valor, 'b');
      expect(tester.getCenter(elegida).dx, greaterThan(x0));
      expect(deco().shape, isA<StadiumBorder>());
    },
  );

  testWidgets(
    'El calendario muestra la cita, cambia a semana y abre el detalle',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final bd = (await tester.runAsync(() async {
        final b = BaseDeDatos(NativeDatabase.memory());
        await _insertarCita(b);
        return b;
      }))!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CalendarioInicio(bd: bd)),
        ),
      );
      await _esperar(tester);

      expect(find.textContaining('Ana'), findsOneWidget);
      expect(find.text('Sin citas'), findsNothing);

      await tester.tap(find.text('Semana'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.text('10:00 Ana'), findsOneWidget);

      await tester.tap(find.text('Día'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);

      await tester.tap(find.textContaining('Ana'));
      await tester.pump(const Duration(seconds: 1));
      await _esperar(tester);
      expect(find.byType(CitaDetallePagina), findsOneWidget);

      await _cerrar(tester, bd);
    },
  );

  testWidgets('Sin citas el calendario lo indica', (tester) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CalendarioInicio(bd: bd)),
      ),
    );
    await _esperar(tester);
    expect(find.text('Sin citas'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('El inicio en tablet cabe sin desbordes', (tester) async {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(MaterialApp(home: InicioPagina(bd: bd)));
    await _esperar(tester);
    expect(find.text('Citas'), findsOneWidget);
    expect(find.text('Respaldo'), findsOneWidget);
    double ancho(String t) => tester
        .getSize(find.ancestor(of: find.text(t), matching: find.byType(Card)))
        .width;
    final ref = ancho('Respaldo');
    for (final t in ['Citas', 'Fidelidad', 'Servicios', 'Clientes']) {
      expect(ancho(t), closeTo(ref, 0.5), reason: t);
    }
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });
  _pruebasTablero();
}

Future<BaseDeDatos> _bdTablero(WidgetTester tester, DateTime hoy) async {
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
    final servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
    Future<void> cita(
      String nombre,
      int h,
      int horas,
      EstadoCita estado,
    ) async {
      final c = await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: nombre));
      final inicio = DateTime(hoy.year, hoy.month, hoy.day, h);
      await bd
          .into(bd.citas)
          .insert(
            CitasCompanion.insert(
              clienteId: c,
              servicioId: servicio,
              inicio: inicio,
              fin: inicio.add(Duration(hours: horas)),
              estado: Value(estado),
            ),
          );
    }

    await cita('Ana', 9, 1, EstadoCita.completada);
    await cita('Ángela Núñez', 13, 2, EstadoCita.programada);
    await cita('Bea', 16, 1, EstadoCita.programada);
    return bd;
  }))!;
}

Future<void> _montarTablero(WidgetTester tester, BaseDeDatos bd) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final n = DateTime.now();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CalendarioInicio(
          bd: bd,
          reloj: () => DateTime(n.year, n.month, n.day, 12),
        ),
      ),
    ),
  );
  await _esperar(tester);
}

void _pruebasTablero() {
  final n = DateTime.now();
  final hoy = DateTime(n.year, n.month, n.day);

  testWidgets('Bloques: iniciales, Completada y Siguiente', (tester) async {
    final bd = await _bdTablero(tester, hoy);
    await _montarTablero(tester, bd);

    await _esperar(tester);
    expect(find.text('ÁN'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('Completada'), findsOneWidget);
    // Solo la primera programada que termina después de las 12:00.
    expect(find.text('Siguiente'), findsOneWidget);
    expect(find.text('13:00 – 15:00 · Manicure'), findsOneWidget);
    // La siguiente es alta: muestra el avance de fidelidad.
    expect(find.textContaining('Lleva'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Tocar un hueco futuro abre Nueva cita; uno pasado avisa', (
    tester,
  ) async {
    final bd = await _bdTablero(tester, hoy);
    await _montarTablero(tester, bd);

    // 11:00 ya pasó (son las 12:00): mensaje y sin navegación.
    final y11 = tester.getCenter(find.text('11:00')).dy;
    await tester.tapAt(Offset(700, y11 + 20));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Esa hora ya pasó'), findsOneWidget);
    expect(find.byType(CitaFormularioPagina), findsNothing);

    // 18:00 es futuro y está dentro de la jornada.
    final y18 = tester.getCenter(find.text('18:00')).dy;
    await tester.tapAt(Offset(700, y18 + 20));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.byType(CitaFormularioPagina), findsOneWidget);
    final form = tester.widget<CitaFormularioPagina>(
      find.byType(CitaFormularioPagina),
    );
    expect(form.horaInicial?.hour, 18);
    expect(form.horaInicial?.minute, 15);

    await _cerrar(tester, bd);
  });

  testWidgets('Deslizar cambia el día del título', (tester) async {
    final bd = await _bdTablero(tester, hoy);
    await _montarTablero(tester, bd);
    final manana = DateTime(hoy.year, hoy.month, hoy.day + 1);

    expect(find.text(fechaLarga(hoy)), findsOneWidget);
    await tester.fling(
      find.byType(CalendarioInicio),
      const Offset(-300, 0),
      1000,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(fechaLarga(manana)), findsOneWidget);

    await tester.fling(
      find.byType(CalendarioInicio),
      const Offset(300, 0),
      1000,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(fechaLarga(hoy)), findsOneWidget);
    await _cerrar(tester, bd);
  });
}
