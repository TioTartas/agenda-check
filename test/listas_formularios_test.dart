import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:agenda_check/widgets/avatar_iniciales.dart';
import 'package:agenda_check/widgets/buscador_pildora.dart';
import 'package:agenda_check/widgets/estado_vacio.dart';
import 'package:agenda_check/widgets/fila_tarjeta.dart';
import 'package:agenda_check/widgets/hoja_inferior.dart';

Widget _app(Widget hijo) => MaterialApp(home: Scaffold(body: hijo));

void main() {
  testWidgets('AvatarIniciales muestra las iniciales', (tester) async {
    await tester.pumpWidget(
      _app(const AvatarIniciales(nombre: 'Ángela Núñez')),
    );
    expect(find.text('ÁN'), findsOneWidget);
  });

  testWidgets('EstadoVacio muestra textos y llama onAccion', (tester) async {
    var n = 0;
    await tester.pumpWidget(
      _app(
        EstadoVacio(
          icono: Icons.people,
          titulo: 'Sin nada',
          texto: 'Agrega algo',
          accion: 'Nuevo',
          onAccion: () => n++,
        ),
      ),
    );
    expect(find.text('Sin nada'), findsOneWidget);
    expect(find.text('Agrega algo'), findsOneWidget);
    await tester.tap(find.text('Nuevo'));
    expect(n, 1);
  });

  testWidgets('BuscadorPildora muestra y usa el botón borrar', (tester) async {
    String ultimo = 'x';
    await tester.pumpWidget(
      _app(BuscadorPildora(ayuda: 'Buscar', onChanged: (t) => ultimo = t)),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Borrar'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump();
    expect(find.byTooltip('Borrar'), findsOneWidget);
    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump();
    expect(find.byTooltip('Borrar'), findsNothing);
    expect(ultimo, '');
  });

  testWidgets('FilaTarjeta llama onTap y muestra chevron', (tester) async {
    var n = 0;
    await tester.pumpWidget(
      _app(FilaTarjeta(titulo: 'Fila', subtitulo: 'sub', onTap: () => n++)),
    );
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('Fila'));
    expect(n, 1);
  });

  testWidgets('abrirHoja muestra título y contenido y se cierra', (
    tester,
  ) async {
    int? resultado;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => resultado = await abrirHoja<int>(
              context,
              titulo: 'Mi hoja',
              contenido: (ctx) => TextButton(
                onPressed: () => Navigator.pop(ctx, 7),
                child: const Text('Guardar'),
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Mi hoja'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Mi hoja'), findsNothing);
    expect(resultado, isNull);

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Mi hoja'), findsNothing);
    expect(resultado, 7);
  });
}
