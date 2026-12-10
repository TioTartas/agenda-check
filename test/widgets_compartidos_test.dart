import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:agenda_check/datos/ajustes_repo.dart';
import 'package:agenda_check/logica/tema.dart';
import 'package:agenda_check/widgets/icono_redondeado.dart';
import 'package:agenda_check/widgets/mensajes.dart';

void main() {
  coloresDeLaMaqueta();
  testWidgets('IconoRedondeado pinta el ícono', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IconoRedondeado(icono: Icons.cake)),
      ),
    );
    expect(find.byIcon(Icons.cake), findsOneWidget);
    expect(tester.getSize(find.byType(IconoRedondeado)), const Size(44, 44));
  });

  testWidgets('mostrarMensaje muestra el texto', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => mostrarMensaje(context, 'Hola', error: true),
              child: const Text('ir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ir'));
    await tester.pump();
    expect(find.text('Hola'), findsOneWidget);
  });

  for (final oscuro in [false, true]) {
    test(
      'temaDe (${oscuro ? 'oscuro' : 'claro'}) usa Nunito y formas redondas',
      () {
        final t = temaDe(AjustesNegocio(oscuro: oscuro));
        expect(t.textTheme.bodyMedium?.fontFamily, 'Nunito');
        expect(t.textTheme.titleLarge?.fontWeight, FontWeight.w800);
        final forma = t.cardTheme.shape as RoundedRectangleBorder;
        expect(forma.borderRadius, BorderRadius.circular(24));
        final boton = t.filledButtonTheme.style?.shape?.resolve({});
        expect(boton, isA<StadiumBorder>());
        expect(
          t.colorScheme.surface,
          Color(oscuro ? colorFondoOscuro : colorFondoClaro),
        );
      },
    );
  }
}

void coloresDeLaMaqueta() {
  group('colores de la maqueta', () {
    test('colorTarjeta: blanco en claro', () {
      expect(colorTarjeta(const AjustesNegocio()), Colors.white);
    });

    test(
      'colorTarjeta oscuro: distinto del fondo y sin tono del principal',
      () {
        const a = AjustesNegocio(oscuro: true);
        final t = colorTarjeta(a);
        expect(t, isNot(Color(a.colorFondo)));
        // Gris neutro: los tres canales son iguales.
        expect(t.r, closeTo(t.g, 0.01));
        expect(t.g, closeTo(t.b, 0.01));
      },
    );

    for (final oscuro in [false, true]) {
      for (final p in [0xFFE91E63, 0xFF8E24AA, 0xFF00897B, 0xFF5D4037]) {
        test('primaryContainer/onPrimaryContainer contrastan '
            '(${oscuro ? 'oscuro' : 'claro'}, #${p.toRadixString(16)})', () {
          final a = AjustesNegocio(oscuro: oscuro, colorPrincipal: p);
          final e = esquemaDe(a);
          expect(e.primaryContainer, tonoSuave(a, 0.16));
          expect(e.onPrimaryContainer, tintaPrincipal(a));
          expect(
            contraste(e.onPrimaryContainer, e.primaryContainer),
            greaterThanOrEqualTo(3),
          );
          expect(
            contraste(e.onPrimaryContainer, tonoSuave(a, 0.07)),
            greaterThanOrEqualTo(3),
          );
        });
      }
    }
  });
}
