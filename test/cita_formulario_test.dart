import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';
import 'package:agenda_check/widgets/fila_tarjeta.dart';
import 'package:agenda_check/widgets/invitado.dart';

import 'ayuda_citas.dart';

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
    await bd
        .into(bd.servicios)
        .insert(ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 30));
    // Una cita mañana a las 12:00 para que esa hora no esté libre.
    final c = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    final inicio = DateTime(manana.year, manana.month, manana.day, 12);
    await insertarCitaDirecta(
      bd,
      clienteId: c,
      servicioId: 1,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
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

Future<void> _marcar(WidgetTester tester, String nombre) async {
  await tester.tap(find.widgetWithText(FilaTarjeta, nombre));
  await tester.pump(const Duration(seconds: 1));
}

// Marca Manicure y continúa al paso del día.
Future<void> _elegirServicio(WidgetTester tester) async {
  await _marcar(tester, 'Manicure');
  await tester.tap(find.text('Continuar'));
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

  testWidgets('el flujo avanza de cliente a servicio, y Continuar a día', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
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
    // Tocar un servicio solo lo marca: no avanza.
    await _marcar(tester, 'Manicure');
    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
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
          datos: DatosLocales(bd),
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
          datos: DatosLocales(bd),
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

  testWidgets('horaInicial que no cabe con varios servicios usa plural', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(
        CitaFormularioPagina(
          datos: DatosLocales(bd),
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 12),
        ),
      ),
    );
    await _esperar(tester);
    await _elegirCliente(tester);
    await _marcar(tester, 'Manicure');
    await _marcar(tester, 'Gel');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(
      find.text('A las 12:00 no caben estos servicios. Elige otra hora.'),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('Atrás regresa y conserva lo elegido', (tester) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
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
                  builder: (_) => CitaFormularioPagina(
                    datos: DatosLocales(bd),
                    fechaInicial: manana,
                  ),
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
      _app(CitaFormularioPagina(datos: DatosLocales(bd), reprogramar: detalle)),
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

  testWidgets('varios servicios: resumen, Continuar y desmarcar', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await _elegirCliente(tester);

    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await _marcar(tester, 'Manicure');
    expect(find.text('1 servicio · 60 min'), findsOneWidget);
    await _marcar(tester, 'Gel');
    expect(find.text('2 servicios · 90 min'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await _marcar(tester, 'Manicure');
    expect(find.text('1 servicio · 30 min'), findsOneWidget);
    await _marcar(tester, 'Gel');
    expect(find.text('Marca uno o más servicios'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('las horas libres usan la suma de los servicios', (tester) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await _elegirCliente(tester);
    await _marcar(tester, 'Manicure');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    // 11:00 a 12:00 es un hueco de una hora: cabe Manicure (60 min).
    expect(find.widgetWithText(ChoiceChip, '11:00'), findsOneWidget);

    // Atrás hasta servicios y suma Gel: 90 min ya no caben en ese hueco.
    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _marcar(tester, 'Gel');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.widgetWithText(ChoiceChip, '11:00'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, '10:00'), findsOneWidget);
    expect(find.text('Guardar cita'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('sin horas libres el mensaje va en singular o plural', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.runAsync(() async {
      for (final nombre in ['Largo A', 'Largo B']) {
        await bd
            .into(bd.servicios)
            .insert(
              ServiciosCompanion.insert(nombre: nombre, duracionMinutos: 400),
            );
      }
    });
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await _elegirCliente(tester);
    await _marcar(tester, 'Largo A');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(
      find.text('No hay horas libres ese día para este servicio.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Atrás'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _marcar(tester, 'Largo B');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(
      find.text('No hay horas libres ese día para estos servicios.'),
      findsOneWidget,
    );

    await _cerrar(tester, bd);
  });

  testWidgets('guardar crea la cita con los servicios en orden de marcado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await _elegirCliente(tester);
    // Manicure (id 1) antes que Gel (id 2), al revés del orden alfabético.
    await _marcar(tester, 'Manicure');
    await _marcar(tester, 'Gel');
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '15:00'));
    await tester.pump();
    await tester.tap(find.text('Guardar cita'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    final nueva = (await tester.runAsync(() async {
      final citas = await bd.select(bd.citas).get();
      return leerCita(bd, citas.firstWhere((c) => c.id != 1).id);
    }))!;
    expect(nueva.nombresServicios, ['Manicure', 'Gel']);
    expect(
      nueva.cita.fin,
      DateTime(manana.year, manana.month, manana.day, 16, 30),
    );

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
      _app(CitaFormularioPagina(datos: DatosLocales(bd), clienteInicial: ana)),
    );
    await _esperar(tester);

    expect(find.text('Paso 2 de 4 · Servicio'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Ana'), findsOneWidget);
    await _elegirServicio(tester);
    expect(find.text('Paso 3 de 4 · Día'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('la fila Invitado va antes de Crear nuevo cliente', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);

    expect(find.text('Primera visita, sin registrar'), findsOneWidget);
    final invitado = tester.getTopLeft(find.text('Invitado')).dy;
    final crear = tester.getTopLeft(find.text('Crear nuevo cliente')).dy;
    expect(invitado, lessThan(crear));

    await _cerrar(tester, bd);
  });

  testWidgets('Invitado pide nombre, Cambiar vuelve a la lista', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await tester.tap(find.text('Invitado'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Nombre del invitado'), findsOneWidget);
    expect(
      find.text(
        'Las citas de invitado no suman visitas ni premios hasta que '
        'se ligan a un cliente.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'Mariana');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(
      find.widgetWithText(ActionChip, 'Invitado: Mariana'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cambiar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    expect(find.text('Crear nuevo cliente'), findsOneWidget);
    expect(find.text('Nombre del invitado'), findsNothing);

    await _cerrar(tester, bd);
  });

  testWidgets('guardar como invitado crea la cita sin cliente', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = await _crearBd(tester, manana);
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), fechaInicial: manana)),
    );
    await _esperar(tester);
    await tester.tap(find.text('Invitado'));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), '  Mariana  ');
    await tester.pump();
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _elegirServicio(tester);
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '15:00'));
    await tester.pump();
    await tester.tap(find.text('Guardar cita'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    final citas = (await tester.runAsync(() => bd.select(bd.citas).get()))!;
    final nueva = citas.firstWhere((c) => c.id != 1);
    expect(nueva.clienteId, isNull);
    expect(nueva.invitadoNombre, 'Mariana');

    await _cerrar(tester, bd);
  });

  testWidgets('reprogramar una cita de invitado conserva su nombre', (
    tester,
  ) async {
    final bd = await _crearBd(tester, manana);
    await tester.runAsync(() async {
      final inicio = DateTime(manana.year, manana.month, manana.day, 10);
      await insertarCitaDirecta(
        bd,
        invitadoNombre: 'Mariana',
        servicioId: 1,
        inicio: inicio,
        fin: inicio.add(const Duration(hours: 1)),
      );
    });
    final detalle = (await tester.runAsync(() => leerCita(bd, 2)))!;
    await tester.pumpWidget(
      _app(CitaFormularioPagina(datos: DatosLocales(bd), reprogramar: detalle)),
    );
    await _esperar(tester);

    expect(
      find.widgetWithText(ActionChip, 'Invitado: Mariana'),
      findsOneWidget,
    );
    await tester.tap(find.text('Siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '15:00'));
    await tester.pump();
    await tester.tap(find.text('Guardar cambio'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );

    final c = (await tester.runAsync(() => leerCita(bd, 2)))!;
    expect(c.cita.inicio, DateTime(manana.year, manana.month, manana.day, 15));
    expect(c.cita.invitadoNombre, 'Mariana');
    expect(c.cita.clienteId, isNull);

    await _cerrar(tester, bd);
  });

  testWidgets('AvatarInvitado y EtiquetaInvitado se dibujan', (tester) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [AvatarInvitado(tamano: 48), EtiquetaInvitado()],
        ),
      ),
    );
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(find.text('Invitado'), findsOneWidget);
    expect(tester.getSize(find.byType(AvatarInvitado)).width, 48);
  });
}
