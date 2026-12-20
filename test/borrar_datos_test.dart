import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/pantallas/ajustes_pagina.dart';
import 'package:agenda_check/pantallas/inicio_pagina.dart';
import 'package:agenda_check/widgets/barra_lateral.dart';

// Se comporta como la nube, sobre una base local.
class _DatosComoNube extends DatosLocales implements DatosConCierre {
  _DatosComoNube(super.bd);

  @override
  void cerrar() {}
}

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<BaseDeDatos> _montar(
  WidgetTester tester,
  Widget Function(BaseDeDatos bd) pagina, {
  Size tamano = const Size(1152, 720),
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bd = (await tester.runAsync(() async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await bd.into(bd.clientes).insert(ClientesCompanion.insert(nombre: 'Ana'));
    return bd;
  }))!;
  await tester.pumpWidget(MaterialApp(home: pagina(bd)));
  await _esperar(tester);
  return bd;
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

Future<int?> _clientes(WidgetTester tester, BaseDeDatos bd) =>
    tester.runAsync(() => bd.select(bd.clientes).get().then((l) => l.length));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Borrar todo (escondido en Ajustes)', () {
    testWidgets('no se ve; el toque largo en el título lo abre y borra', (
      tester,
    ) async {
      final copias = <String>[];
      final bd = await _montar(
        tester,
        (bd) => AjustesPagina(
          datos: DatosLocales(bd),
          copiaAutomatica: (prefijo) async => copias.add(prefijo),
        ),
      );
      expect(find.textContaining('Borrar'), findsNothing);

      await tester.tap(find.text('Ajustes'));
      await _esperar(tester);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.longPress(find.text('Ajustes'));
      await _esperar(tester);
      expect(find.textContaining('Se borrarán 1 clientes'), findsOneWidget);
      expect(find.textContaining('los de la nube'), findsNothing);
      FilledButton boton() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Borrar todo'),
      );
      expect(boton().onPressed, isNull);

      final campo = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(campo, 'borr');
      await tester.pump();
      expect(boton().onPressed, isNull);
      await tester.enterText(campo, 'borrar');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Borrar todo'));
      await _esperar(tester);
      await _esperar(tester);

      expect(copias, ['antes_de_borrar']);
      expect(await _clientes(tester, bd), 0);
      await _cerrar(tester, bd);
    });

    testWidgets('cancelar no borra nada', (tester) async {
      final bd = await _montar(
        tester,
        (bd) => AjustesPagina(datos: DatosLocales(bd)),
      );
      await tester.longPress(find.text('Ajustes'));
      await _esperar(tester);
      await tester.tap(find.text('Cancelar'));
      await _esperar(tester);
      expect(await _clientes(tester, bd), 1);
      await _cerrar(tester, bd);
    });

    testWidgets('si la copia falla no borra nada', (tester) async {
      final bd = await _montar(
        tester,
        (bd) => AjustesPagina(
          datos: DatosLocales(bd),
          copiaAutomatica: (_) async => throw StateError('sin espacio'),
        ),
      );
      await tester.longPress(find.text('Ajustes'));
      await _esperar(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'BORRAR',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Borrar todo'));
      await _esperar(tester);
      expect(await _clientes(tester, bd), 1);
      await _cerrar(tester, bd);
    });

    testWidgets('en la nube avisa que solo borra lo de la tablet', (
      tester,
    ) async {
      final bd = await _montar(
        tester,
        (bd) => AjustesPagina(datos: _DatosComoNube(bd)),
      );
      await tester.longPress(find.text('Ajustes'));
      await _esperar(tester);
      expect(find.textContaining('los de la nube no se tocan'), findsOneWidget);
      await _cerrar(tester, bd);
    });
  });

  group('Respaldo en modo nube', () {
    for (final tamano in const [Size(1152, 720), Size(800, 1100)]) {
      testWidgets('el inicio no lo muestra a ${tamano.width.round()} dp', (
        tester,
      ) async {
        final bd = await _montar(
          tester,
          (bd) => InicioPagina(datos: _DatosComoNube(bd)),
          tamano: tamano,
        );
        expect(find.text('Bloqueos'), findsOneWidget);
        expect(find.text('Respaldo'), findsNothing);
        expect(find.textContaining('toca respaldar'), findsNothing);
        expect(tester.takeException(), isNull);
        await _cerrar(tester, bd);
      });
    }

    testWidgets('la barra lateral no lo muestra; con datos locales sí', (
      tester,
    ) async {
      Widget barra(Datos d) => Scaffold(
        body: BarraLateral(datos: d, actual: Seccion.clientes),
      );
      final bd = await _montar(tester, (bd) => barra(_DatosComoNube(bd)));
      expect(find.text('Bloqueos'), findsOneWidget);
      expect(find.text('Respaldo'), findsNothing);

      await tester.pumpWidget(MaterialApp(home: barra(DatosLocales(bd))));
      await _esperar(tester);
      expect(find.text('Respaldo'), findsOneWidget);
      await _cerrar(tester, bd);
    });
  });
}
