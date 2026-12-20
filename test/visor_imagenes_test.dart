import 'dart:typed_data';

import 'package:agenda_check/pantallas/visor_imagenes_pagina.dart';
import 'package:agenda_check/widgets/imagen_adjunta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: VisorImagenesPagina(
        imagenes: [
          FuenteImagen.lista(Uint8List(1)),
          FuenteImagen.lista(Uint8List(2)),
        ],
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _asentar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _dobleToque(WidgetTester tester) async {
  final centro = tester.getCenter(find.byType(PageView));
  await tester.tapAt(centro);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(centro);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('un fling rápido cambia de página', (tester) async {
    await _abrir(tester);
    await tester.fling(find.byType(PageView), const Offset(-600, 0), 2500);
    await _asentar(tester);
    expect(find.text('2 de 2'), findsOneWidget);
  });

  testWidgets('un arrastre corto y rápido cambia de página', (tester) async {
    await _abrir(tester);
    await tester.timedDrag(
      find.byType(PageView),
      const Offset(-600, 0),
      const Duration(milliseconds: 120),
      frequency: 20,
    );
    await _asentar(tester);
    expect(find.text('2 de 2'), findsOneWidget);
  });

  testWidgets('un arrastre lento cambia de página', (tester) async {
    await _abrir(tester);
    await tester.timedDrag(
      find.byType(PageView),
      const Offset(-600, 0),
      const Duration(milliseconds: 800),
    );
    await _asentar(tester);
    expect(find.text('2 de 2'), findsOneWidget);
  });

  testWidgets('con zoom, arrastrar no cambia de página', (tester) async {
    await _abrir(tester);
    await _dobleToque(tester);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-600, 0), 2500);
    await _asentar(tester);
    expect(find.text('1 de 2'), findsOneWidget);
    // Sin zoom otra vez, deslizar sí cambia.
    await _dobleToque(tester);
    expect(find.byType(InteractiveViewer), findsNothing);
    await tester.fling(find.byType(PageView), const Offset(-600, 0), 2500);
    await _asentar(tester);
    expect(find.text('2 de 2'), findsOneWidget);
  });

  testWidgets('el doble toque amplía y otro lo restablece', (tester) async {
    await _abrir(tester);
    await _dobleToque(tester);
    final c = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
        .transformationController!;
    expect(c.value.getMaxScaleOnAxis(), closeTo(2.5, 0.01));
    await _dobleToque(tester);
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
