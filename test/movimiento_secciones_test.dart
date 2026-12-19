import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/bloqueos_repo.dart';
import 'package:agenda_check/pantallas/agenda_pagina.dart';
import 'package:agenda_check/pantallas/bloqueos_pagina.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/pantallas/disponibilidad_pagina.dart';
import 'package:agenda_check/pantallas/horario_pagina.dart';
import 'package:agenda_check/pantallas/promociones_pagina.dart';
import 'package:agenda_check/pantallas/respaldo_pagina.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';
import 'package:agenda_check/widgets/esqueleto.dart';

Future<BaseDeDatos> _crearBd(WidgetTester tester) async =>
    (await tester.runAsync(() async => BaseDeDatos(NativeDatabase.memory())))!;

// Deja llegar los datos de drift (que viven fuera del reloj falso) y pinta.
Future<void> _datos(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

Finder _opacidadDe(Key k) =>
    find.descendant(of: find.byKey(k), matching: find.byType(Opacity));

void main() {
  testWidgets('Servicios muestra esqueleto antes del primer dato', (
    tester,
  ) async {
    final bd = await _crearBd(tester);
    await tester.runAsync(
      () => bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 45),
          ),
    );
    await tester.pumpWidget(
      MaterialApp(home: ServiciosPagina(datos: DatosLocales(bd))),
    );
    expect(find.byType(EsqueletoLista), findsOneWidget);
    expect(find.text('Manicure'), findsNothing);
    expect(find.textContaining('Todavía no hay servicios'), findsNothing);

    await _datos(tester);
    expect(find.byType(EsqueletoLista), findsNothing);
    expect(find.text('Manicure'), findsOneWidget);
    // El primer lote no se anima.
    expect(find.byType(Opacity), findsNothing);
    await _cerrar(tester, bd);
  });

  testWidgets('Una fila nueva tras el primer lote entra animada', (
    tester,
  ) async {
    final bd = await _crearBd(tester);
    await tester.runAsync(
      () => bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 45),
          ),
    );
    await tester.pumpWidget(
      MaterialApp(home: ServiciosPagina(datos: DatosLocales(bd))),
    );
    await _datos(tester);

    final id = await tester.runAsync(
      () => bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Pedicure', duracionMinutos: 60),
          ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Pedicure'), findsOneWidget);
    final op = _opacidadDe(ValueKey<int>(id!));
    expect(op, findsOneWidget);
    expect(tester.widget<Opacity>(op).opacity, lessThan(1));

    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<Opacity>(op).opacity, 1);
    await _cerrar(tester, bd);
  });

  testWidgets('Borrar un bloqueo anima la salida y luego desaparece', (
    tester,
  ) async {
    final bd = await _crearBd(tester);
    final manana = DateTime.now().add(const Duration(days: 1));
    await tester.runAsync(
      () => crearBloqueo(
        bd,
        inicio: DateTime(manana.year, manana.month, manana.day, 10),
        fin: DateTime(manana.year, manana.month, manana.day, 11),
        motivo: 'Comida',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: BloqueosPagina(datos: DatosLocales(bd))),
    );
    expect(find.byType(EsqueletoLista), findsOneWidget);
    await _datos(tester);
    expect(find.text('Comida'), findsOneWidget);

    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Borrar').last);
    await tester.pump(); // cierra el diálogo y arranca la salida
    await tester.pump(const Duration(milliseconds: 100));

    // A media salida la fila sigue ahí, con menos opacidad.
    expect(find.text('Comida'), findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('Comida'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, lessThan(1));

    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Comida'), findsNothing);
    expect(find.textContaining('No hay bloqueos'), findsOneWidget);
    await _cerrar(tester, bd);
  });

  group('Héroe de sección', () {
    final destinos = <String, Widget Function(BaseDeDatos)>{
      'seccion-citas': (bd) => AgendaPagina(datos: DatosLocales(bd)),
      'seccion-fidelidad': (bd) => PromocionesPagina(datos: DatosLocales(bd)),
      'seccion-servicios': (bd) => ServiciosPagina(datos: DatosLocales(bd)),
      'seccion-clientes': (bd) => ClientesPagina(datos: DatosLocales(bd)),
      'seccion-disponibilidad': (bd) =>
          DisponibilidadPagina(datos: DatosLocales(bd)),
      'seccion-jornada': (bd) => HorarioPagina(datos: DatosLocales(bd)),
      'seccion-bloqueos': (bd) => BloqueosPagina(datos: DatosLocales(bd)),
      'seccion-respaldo': (bd) => RespaldoPagina(datos: DatosLocales(bd)),
    };
    for (final e in destinos.entries) {
      testWidgets('${e.key} tiene un solo Hero', (tester) async {
        final bd = await _crearBd(tester);
        await tester.pumpWidget(MaterialApp(home: e.value(bd)));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byWidgetPredicate((w) => w is Hero && w.tag == e.key),
          findsOneWidget,
        );
        await _cerrar(tester, bd);
      });
    }
  });
}
