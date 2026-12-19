import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/promociones_repo.dart';
import 'package:agenda_check/datos/tablas.dart' show TipoPremio;
import 'package:agenda_check/pantallas/calendario_inicio.dart';
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/palomita_animada.dart';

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

// Crea cliente Ana, servicio y una cita que empezó hace 2 horas. Con
// [premio] el cliente queda suscrito a una promoción de 1 visita.
Future<int> _cita(BaseDeDatos bd, {bool premio = false, int dias = 0}) async {
  final cid = await bd
      .into(bd.clientes)
      .insert(ClientesCompanion.insert(nombre: 'Ana'));
  final sid = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
      );
  if (premio) {
    final pid = await crearPromocion(
      bd,
      nombre: 'Frecuente',
      visitasNecesarias: 1,
      tipoPremio: TipoPremio.servicioGratis,
    );
    await suscribir(bd, cid, pid, conservarVisitas: true);
  }
  final n = DateTime.now();
  final inicio = dias == 0
      ? n.subtract(const Duration(hours: 2))
      : DateTime(n.year, n.month, n.day + dias, 10);
  return insertarCitaDirecta(
    bd,
    clienteId: cid,
    servicioId: sid,
    inicio: inicio,
    fin: inicio.add(const Duration(hours: 1)),
  );
}

Future<void> _completar(WidgetTester tester) async {
  await tester.tap(find.text('Completada'));
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
  await tester.tap(find.text('Sí, completada'));
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
  await _esperar(tester);
}

void main() {
  testWidgets('El inicio tiene el héroe de la sección Citas', (tester) async {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(
      MaterialApp(home: InicioPagina(datos: DatosLocales(bd))),
    );
    await _esperar(tester);
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == 'seccion-citas'),
      findsOneWidget,
    );
    await _cerrar(tester, bd);
  });

  testWidgets('Al cambiar de día no aparece "Sin citas" en falso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(() async {
      final b = BaseDeDatos(NativeDatabase.memory());
      await _cita(b, dias: 1);
      return b;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CalendarioInicio(datos: DatosLocales(bd))),
      ),
    );
    await _esperar(tester);
    // Hoy no hay citas: ahora sí se indica.
    expect(find.text('Sin citas'), findsOneWidget);

    await tester.tap(find.byTooltip('Día siguiente'));
    await tester.pump();
    // Termina el fundido del día anterior; los datos de mañana aún no llegan.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sin citas'), findsNothing);

    await _esperar(tester);
    expect(find.textContaining('Ana'), findsOneWidget);
    expect(find.text('Sin citas'), findsNothing);
    await _cerrar(tester, bd);
  });

  testWidgets('El detalle con inicial muestra el nombre en el primer frame', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    final inicial = (await tester.runAsync(() async {
      final id = await _cita(bd);
      return verCita(bd, id).first;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(
          datos: DatosLocales(bd),
          citaId: inicial.cita.id,
          inicial: inicial,
        ),
      ),
    );
    expect(find.text('Ana'), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is Hero && w.tag == 'cita-${inicial.cita.id}',
      ),
      findsOneWidget,
    );
    await _cerrar(tester, bd);
  });

  testWidgets('Completar con premio muestra la celebración', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final id = (await tester.runAsync(() => _cita(bd, premio: true)))!;
    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: id),
      ),
    );
    await _esperar(tester);
    await _completar(tester);

    expect(find.textContaining('¡Ana ganó un premio!'), findsOneWidget);
    expect(find.text('Se completó la cita'), findsNothing);
    await tester.tap(find.text('¡Listo!'));
    await tester.pump(const Duration(seconds: 2));
    await _cerrar(tester, bd);
  });

  testWidgets('Completar sin premio muestra la palomita animada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = BaseDeDatos(NativeDatabase.memory());
    final id = (await tester.runAsync(() => _cita(bd)))!;
    await tester.pumpWidget(
      MaterialApp(
        home: CitaDetallePagina(datos: DatosLocales(bd), citaId: id),
      ),
    );
    await _esperar(tester);
    await _completar(tester);

    expect(find.text('Se completó la cita'), findsOneWidget);
    expect(find.byType(PalomitaAnimada), findsOneWidget);
    await tester.tap(find.text('Listo'));
    await tester.pump(const Duration(seconds: 1));
    await _cerrar(tester, bd);
  });
}
