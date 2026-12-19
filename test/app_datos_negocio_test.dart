import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/main.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/sesion_scope.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sesion_falsa.dart';

// Datos de un negocio "en la nube" simulados con una base local, que cuentan
// los cierres.
class _DatosFalsos extends DatosLocales implements DatosConCierre {
  _DatosFalsos(super.bd, this.negocio);

  final NegocioActivo negocio;
  int cierres = 0;

  @override
  void cerrar() => cierres++;
}

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void tablet(WidgetTester tester) {
    tester.view.physicalSize = const Size(1152, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('una instancia por negocio, sin recrearla al cambiar el nombre '
      'y cerrándola al salir', (tester) async {
    tablet(tester);
    final sesion = SesionFalsa(usuario: usuarioPrueba, negocios: [negocioA]);
    final control = ControlSesion(sesion);
    final bdNube = (await tester.runAsync(() async {
      final bd = BaseDeDatos(NativeDatabase.memory());
      // Como en la nube: el nombre del negocio ya está guardado.
      await DatosLocales(bd).ajustes.guardarNombreNegocio(negocioA.nombre);
      return bd;
    }))!;
    final creados = <_DatosFalsos>[];

    await tester.pumpWidget(
      AgendaCheckApp(
        datos: DatosLocales(bdNube),
        control: control,
        datosDeNegocio: (n) {
          final d = _DatosFalsos(bdNube, n);
          creados.add(d);
          return d;
        },
      ),
    );
    await _esperar(tester);

    // Entró al negocio: una instancia, y es la que usa el inicio.
    expect(creados, hasLength(1));
    expect(creados.single.negocio, negocioA);
    final inicio = tester.widget<InicioPagina>(find.byType(InicioPagina));
    expect(identical(inicio.datos, creados.single), isTrue);

    // Que cambie el nombre no la recrea ni la cierra.
    control.fijarNegocio(
      const NegocioActivo(
        id: 1,
        nombre: 'Otro nombre',
        zonaHoraria: 'America/Mexico_City',
        rol: 'dueno',
      ),
    );
    await _esperar(tester);
    expect(creados, hasLength(1));
    expect(creados.single.cierres, 0);

    // Salir la cierra y el inicio de sesión no crea datos.
    await sesion.salir();
    await _esperar(tester);
    expect(control.negocio, isNull);
    expect(creados, hasLength(1));
    expect(creados.single.cierres, 1);
    expect(find.byType(InicioPagina), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(creados.single.cierres, 1);
    await tester.runAsync(() async {
      await bdNube.close();
    });
  });

  testWidgets('cambiar de negocio cierra la instancia anterior y crea otra', (
    tester,
  ) async {
    tablet(tester);
    final control = ControlSesion(
      SesionFalsa(usuario: usuarioPrueba, negocios: [negocioA]),
    );
    final bd = (await tester.runAsync(() async {
      final bd = BaseDeDatos(NativeDatabase.memory());
      await DatosLocales(bd).ajustes.guardarNombreNegocio(negocioA.nombre);
      return bd;
    }))!;
    final creados = <_DatosFalsos>[];
    await tester.pumpWidget(
      AgendaCheckApp(
        datos: DatosLocales(bd),
        control: control,
        datosDeNegocio: (n) {
          final d = _DatosFalsos(bd, n);
          creados.add(d);
          return d;
        },
      ),
    );
    await _esperar(tester);
    expect(creados, hasLength(1));

    control.fijarNegocio(negocioB);
    await _esperar(tester);
    expect(creados, hasLength(2));
    expect(creados[1].negocio, negocioB);
    expect(creados[0].cierres, 1);
    expect(creados[1].cierres, 0);
    final inicio = tester.widget<InicioPagina>(find.byType(InicioPagina));
    expect(identical(inicio.datos, creados[1]), isTrue);

    // Al quitar la app se cierra la instancia vigente.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(creados[1].cierres, 1);
    expect(creados[0].cierres, 1);
    await tester.runAsync(bd.close);
  });

  testWidgets('el nombre de la nube actualiza el negocio activo', (
    tester,
  ) async {
    tablet(tester);
    final control = ControlSesion(
      SesionFalsa(usuario: usuarioPrueba, negocios: [negocioA]),
    );
    final bd = (await tester.runAsync(() async {
      final bd = BaseDeDatos(NativeDatabase.memory());
      await DatosLocales(bd).ajustes.guardarNombreNegocio(negocioA.nombre);
      return bd;
    }))!;
    await tester.pumpWidget(
      AgendaCheckApp(
        datos: DatosLocales(bd),
        control: control,
        datosDeNegocio: (n) => _DatosFalsos(bd, n),
      ),
    );
    await _esperar(tester);
    expect(control.negocio!.nombre, 'Negocio A');

    await tester.runAsync(
      () => DatosLocales(bd).ajustes.guardarNombreNegocio('Estética Luna'),
    );
    await _esperar(tester);
    expect(control.negocio!.id, negocioA.id);
    expect(control.negocio!.nombre, 'Estética Luna');
    expect(control.negocio!.rol, negocioA.rol);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(bd.close);
  });

  testWidgets('sin negocio activo se usan los ajustes por defecto, no los '
      'locales', (tester) async {
    tablet(tester);
    final control = ControlSesion(SesionFalsa());
    final bd = (await tester.runAsync(() async {
      final bd = BaseDeDatos(NativeDatabase.memory());
      await DatosLocales(bd).ajustes.guardarNombreNegocio('Nombre local');
      return bd;
    }))!;
    var llamadas = 0;
    await tester.pumpWidget(
      AgendaCheckApp(
        datos: DatosLocales(bd),
        control: control,
        datosDeNegocio: (n) {
          llamadas++;
          return DatosLocales(bd);
        },
      ),
    );
    await _esperar(tester);
    expect(llamadas, 0);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'Agenda Check');
    expect(find.byType(InicioPagina), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(bd.close);
  });
}
