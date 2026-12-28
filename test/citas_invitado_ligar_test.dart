import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';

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

void _pantallaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _enDialogo(String texto) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(texto));

// Prepara la base: servicio, cliente Ana y una cita de invitado "Mariana"
// que ya empezó (la que se abre en el detalle). Devuelve su id y el servicio.
class _Base {
  _Base(this.bd, this.citaId, this.servicioId);
  final BaseDeDatos bd;
  final int citaId;
  final int servicioId;
}

Future<_Base> _preparar(
  WidgetTester tester, {
  EstadoCita estado = EstadoCita.programada,
}) async {
  final bd = BaseDeDatos(NativeDatabase.memory());
  final r = await tester.runAsync(() async {
    await bd.into(bd.clientes).insert(ClientesCompanion.insert(nombre: 'Ana'));
    final servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(
            nombre: 'Manicure básico',
            duracionMinutos: 60,
          ),
        );
    final inicio = DateTime.now().subtract(const Duration(hours: 2));
    final id = await insertarCitaDirecta(
      bd,
      invitadoNombre: 'Mariana',
      servicioId: servicio,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
      estado: Value(estado),
    );
    return (id, servicio);
  });
  return _Base(bd, r!.$1, r.$2);
}

Future<void> _abrir(WidgetTester tester, _Base b) async {
  await tester.pumpWidget(
    _app(CitaDetallePagina(datos: DatosLocales(b.bd), citaId: b.citaId)),
  );
  await _esperar(tester);
}

Future<void> _completar(WidgetTester tester) async {
  await tester.tap(find.text('Completada'));
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Sí, completada'));
  await tester.pump(const Duration(seconds: 1));
  await _esperar(tester);
  await _esperar(tester);
}

Future<int> _crearPromo(WidgetTester tester, BaseDeDatos bd, int meta) async {
  return (await tester.runAsync(
    () => DatosLocales(bd).promociones.crearPromocion(
      nombre: 'Frecuente',
      visitasNecesarias: meta,
      tipoPremio: TipoPremio.servicioGratis,
    ),
  ))!;
}

Future<List<Cita>> _citas(WidgetTester tester, BaseDeDatos bd) async =>
    (await tester.runAsync(() => bd.select(bd.citas).get()))!;

void main() {
  testWidgets('Completar invitado: diálogo con tres opciones; Ahora no deja '
      'la sección en el detalle', (tester) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester);
    await _abrir(tester, b);
    await _completar(tester);

    expect(_enDialogo('Se completó la cita'), findsOneWidget);
    expect(
      find.text('¿Quieres registrar a Mariana como cliente?'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Solo se ligará esta cita. Sus otras citas de invitado no cambian.',
      ),
      findsOneWidget,
    );
    expect(_enDialogo('Ahora no'), findsOneWidget);
    expect(_enDialogo('Ya es cliente'), findsOneWidget);
    expect(_enDialogo('Registrar cliente'), findsOneWidget);

    await tester.tap(find.text('Ahora no'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect((await _citas(tester, b.bd)).single.clienteId, isNull);
    expect(
      find.text('Esta cita no está ligada a ningún cliente.'),
      findsOneWidget,
    );
    expect(find.text('Registrar cliente'), findsOneWidget);
    expect(find.text('Ligar a cliente existente'), findsOneWidget);
    await _cerrar(tester, b.bd);
  });

  testWidgets('Registrar: solo se liga esa cita, las otras no cambian', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester);
    await tester.runAsync(() async {
      final hoy = DateTime.now();
      final ayer = hoy.subtract(const Duration(days: 1));
      await insertarCitaDirecta(
        b.bd,
        invitadoNombre: 'Mariana',
        servicioId: b.servicioId,
        inicio: ayer,
        fin: ayer.add(const Duration(hours: 1)),
        estado: const Value(EstadoCita.completada),
      );
      final manana = hoy.add(const Duration(days: 1));
      await insertarCitaDirecta(
        b.bd,
        invitadoNombre: 'Mariana',
        servicioId: b.servicioId,
        inicio: manana,
        fin: manana.add(const Duration(hours: 1)),
      );
    });
    await _abrir(tester, b);
    await _completar(tester);

    await tester.tap(_enDialogo('Registrar cliente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.widgetWithText(TextFormField, 'Mariana'), findsOneWidget);
    expect(
      find.textContaining('Al guardar se ligará solo esta cita'),
      findsOneWidget,
    );
    await tester.tap(find.text('Guardar y ligar la cita'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    final citas = await _citas(tester, b.bd);
    final nuevo = (await tester.runAsync(
      () => b.bd.select(b.bd.clientes).get(),
    ))!.firstWhere((c) => c.nombre == 'Mariana');
    final ligadas = citas.where((c) => c.clienteId == nuevo.id).toList();
    expect(ligadas, hasLength(1));
    expect(ligadas.single.id, b.citaId);
    final otras = citas.where((c) => c.id != b.citaId);
    expect(otras, hasLength(2));
    for (final c in otras) {
      expect(c.clienteId, isNull);
      expect(c.invitadoNombre, 'Mariana');
    }
    expect(find.text('Cita ligada a Mariana.'), findsOneWidget);
    await _cerrar(tester, b.bd);
  });

  testWidgets('Registrar con promoción activa: ofrece suscribir y conserva '
      'la visita', (tester) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester);
    await _crearPromo(tester, b.bd, 5);
    await _abrir(tester, b);
    await _completar(tester);

    await tester.tap(_enDialogo('Registrar cliente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Guardar y ligar la cita'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(_enDialogo('¿Suscribir a Mariana a una promoción?'), findsOneWidget);
    expect(find.text('Conservar su 1 visita'), findsOneWidget);
    expect(find.text('Empezar desde 0'), findsOneWidget);
    expect(
      tester.widget<RadioGroup<bool>>(find.byType(RadioGroup<bool>)).groupValue,
      isTrue,
    );
    expect(_enDialogo('Ahora no'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.textContaining('Frecuente').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Suscribir'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    final nuevo = (await tester.runAsync(
      () => b.bd.select(b.bd.clientes).get(),
    ))!.firstWhere((c) => c.nombre == 'Mariana');
    final resumen = (await tester.runAsync(
      () => DatosLocales(b.bd).fidelidad.leerFidelidad(nuevo.id),
    ))!;
    expect(resumen.visitas, 1);
    expect(resumen.promocion?.nombre, 'Frecuente');
    await _cerrar(tester, b.bd);
  });

  testWidgets('Registrar sin promociones activas: no ofrece suscripción', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester);
    await _abrir(tester, b);
    await _completar(tester);

    await tester.tap(_enDialogo('Registrar cliente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Guardar y ligar la cita'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Suscribir'), findsNothing);
    expect(find.text('Cita ligada a Mariana.'), findsOneWidget);
    await _cerrar(tester, b.bd);
  });

  testWidgets('Ya es cliente: liga sin ofrecer suscripción', (tester) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester);
    await _crearPromo(tester, b.bd, 5);
    await _abrir(tester, b);
    await _completar(tester);

    await tester.tap(_enDialogo('Ya es cliente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ligar a un cliente'), findsOneWidget);
    expect(find.text('Solo se ligará esta cita.'), findsOneWidget);
    await _esperar(tester);

    await tester.tap(find.text('Ana'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('¿Ligar esta cita a Ana?'), findsOneWidget);
    expect(
      find.text('Se contará como una visita suya. Sus datos no cambian.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Ligar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    final ana = (await tester.runAsync(
      () => b.bd.select(b.bd.clientes).getSingle(),
    ))!;
    expect((await _citas(tester, b.bd)).single.clienteId, ana.id);
    expect(find.textContaining('Suscribir'), findsNothing);
    expect(find.text('Cita ligada a Ana.'), findsOneWidget);
    await _cerrar(tester, b.bd);
  });

  testWidgets('Ligar a un cliente con 4 visitas y meta 5 otorga el premio', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester, estado: EstadoCita.completada);
    final promo = await _crearPromo(tester, b.bd, 5);
    final ana = (await tester.runAsync(() async {
      final ana = await b.bd.select(b.bd.clientes).getSingle();
      for (var i = 1; i <= 4; i++) {
        final ini = DateTime.now().subtract(Duration(days: 10 + i));
        await insertarCitaDirecta(
          b.bd,
          clienteId: ana.id,
          servicioId: b.servicioId,
          inicio: ini,
          fin: ini.add(const Duration(hours: 1)),
          estado: const Value(EstadoCita.completada),
        );
      }
      await DatosLocales(b.bd).fidelidad
          .suscribir(ana.id, promo, conservarVisitas: true);
      return ana;
    }))!;
    await _abrir(tester, b);

    await tester.tap(find.text('Ligar a cliente existente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.text('Ana'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.widgetWithText(FilledButton, 'Ligar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    expect(find.text('¡Mariana ganó un premio!'), findsOneWidget);
    final premios = (await tester.runAsync(
      () => b.bd.select(b.bd.premios).get(),
    ))!;
    expect(premios, hasLength(1));
    expect(premios.single.clienteId, ana.id);
    await tester.tap(find.text('¡Listo!'));
    await tester.pump(const Duration(seconds: 1));
    await _cerrar(tester, b.bd);
  });

  testWidgets('Desde la sección del detalle se puede ligar a un cliente', (
    tester,
  ) async {
    _pantallaGrande(tester);
    final b = await _preparar(tester, estado: EstadoCita.completada);
    await _abrir(tester, b);

    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.text('Ligar a cliente existente'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await tester.tap(find.text('Ana'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.widgetWithText(FilledButton, 'Ligar'));
    await tester.pump(const Duration(seconds: 1));
    await _esperar(tester);
    await _esperar(tester);

    final ana = (await tester.runAsync(
      () => b.bd.select(b.bd.clientes).getSingle(),
    ))!;
    expect((await _citas(tester, b.bd)).single.clienteId, ana.id);
    // La sección desaparece sola al refrescar el detalle.
    expect(
      find.text('Esta cita no está ligada a ningún cliente.'),
      findsNothing,
    );
    await _cerrar(tester, b.bd);
  });
}
