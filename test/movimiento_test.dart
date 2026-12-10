import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/logica/tema.dart';
import 'package:agenda_check/widgets/celebracion.dart';
import 'package:agenda_check/widgets/esqueleto.dart';
import 'package:agenda_check/widgets/fila_animada.dart';
import 'package:agenda_check/widgets/palomita_animada.dart';
import 'package:agenda_check/widgets/presionable.dart';
import 'package:agenda_check/widgets/transicion_suave.dart';

Widget _app(Widget hijo) => MaterialApp(home: Scaffold(body: hijo));

void main() {
  test('la transición suave está registrada para todas las plataformas', () {
    final t = temaDe(const AjustesNegocio());
    for (final p in [
      TargetPlatform.android,
      TargetPlatform.windows,
      TargetPlatform.iOS,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    ]) {
      expect(t.pageTransitionsTheme.builders[p], isA<TransicionSuave>());
    }
  });

  test('el texto en color principal tiene contraste suficiente', () {
    for (final c in [
      0xFFE91E63,
      0xFF8E24AA,
      0xFF00897B,
      0xFF5D4037,
      0xFF1A237E,
      0xFFFFEB3B,
    ]) {
      for (final oscuro in [false, true]) {
        final a = AjustesNegocio(colorPrincipal: c, oscuro: oscuro);
        final t = temaDe(a);
        final fg = t.textButtonTheme.style!.foregroundColor!.resolve({})!;
        expect(fg, colorTextoPrincipal(a));
        expect(contraste(fg, colorTarjeta(a)), greaterThanOrEqualTo(4.5));
        expect(contraste(fg, Color(a.colorFondo)), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('Esqueleto late sin romper y respeta disableAnimations', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const EsqueletoLista(filas: 3)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Esqueleto), findsNWidgets(9));
    expect(find.byType(EsqueletoLatido), findsOneWidget);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(const EsqueletoTarjeta()),
      ),
    );
    await tester.pumpAndSettle(); // sin animación infinita
    expect(find.byType(Esqueleto), findsOneWidget);
  });

  test('cargando solo es true antes del primer dato', () {
    expect(cargando(const AsyncSnapshot.waiting()), true);
    expect(
      cargando(const AsyncSnapshot.withData(ConnectionState.active, 1)),
      false,
    );
  });

  testWidgets('FilaAnimada termina opaca y sin desplazamiento', (tester) async {
    await tester.pumpWidget(
      _app(const FilaAnimada(key: ValueKey(1), child: Text('fila'))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final parcial = tester.widget<Opacity>(
      find.ancestor(of: find.text('fila'), matching: find.byType(Opacity)),
    );
    expect(parcial.opacity, lessThan(1));
    await tester.pump(const Duration(milliseconds: 300));
    final fin = tester.widget<Opacity>(
      find.ancestor(of: find.text('fila'), matching: find.byType(Opacity)),
    );
    expect(fin.opacity, 1);
  });

  testWidgets('FilaAnimada sin animarEntrada aparece de inmediato y sale', (
    tester,
  ) async {
    final clave = GlobalKey<FilaAnimadaState>();
    await tester.pumpWidget(
      _app(
        FilaAnimada(key: clave, animarEntrada: false, child: const Text('x')),
      ),
    );
    expect(find.byType(Opacity), findsNothing);
    final futuro = clave.currentState!.salir();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await futuro;
    expect(tester.getSize(find.byType(SizeTransition)).height, 0);
  });

  test('IdsVistos: el primer lote no cuenta como nuevo', () {
    final v = IdsVistos();
    expect(v.primeraCarga, true);
    expect(v.registrar([1, 2]), isEmpty);
    expect(v.primeraCarga, false);
    expect(v.registrar([1, 2, 3]), {3});
    expect(v.esNuevo(4), true);
    expect(v.esNuevo(1), false);
  });

  testWidgets('Presionable se encoge al presionar y vuelve a 1', (
    tester,
  ) async {
    var toques = 0;
    await tester.pumpWidget(
      _app(
        Center(
          child: Presionable(
            vibrar: false,
            child: Card(
              child: InkWell(
                onTap: () => toques++,
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      ),
    );
    double escala() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(escala(), 1);
    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(Card)),
    );
    await tester.pump();
    expect(escala(), lessThan(1));
    await gesto.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(escala(), 1);
    expect(toques, 1); // el InkWell hijo sigue recibiendo el tap
  });

  testWidgets('mostrarCelebracion muestra el título y se cierra', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarCelebracion(
              context,
              titulo: '¡Felicidades!',
              detalle: 'Premio listo',
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('¡Felicidades!'), findsOneWidget);
    expect(find.text('Premio listo'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.tap(find.text('¡Listo!'));
    await tester.pumpAndSettle();
    expect(find.text('¡Felicidades!'), findsNothing);
  });

  testWidgets('PalomitaAnimada se pinta (animada y fija)', (tester) async {
    await tester.pumpWidget(_app(const PalomitaAnimada()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(PalomitaAnimada), findsOneWidget);
    await tester.pumpWidget(_app(const PalomitaAnimada(animar: false)));
    expect(
      tester.getSize(
        find
            .descendant(
              of: find.byType(PalomitaAnimada),
              matching: find.byType(CustomPaint),
            )
            .first,
      ),
      const Size(20, 20),
    );
  });
}
