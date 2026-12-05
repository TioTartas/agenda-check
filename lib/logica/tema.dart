import 'package:material_ui/material_ui.dart';

import '../datos/ajustes_repo.dart';

// Relación de contraste WCAG entre dos colores (1 a 21).
double contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final claro = la > lb ? la : lb;
  final oscuro = la > lb ? lb : la;
  return (claro + 0.05) / (oscuro + 0.05);
}

// Por debajo de esto el texto puede leerse mal.
const contrasteMinimo = 4.5;

// Blanco o negro, el que mejor se lea sobre [fondo] (con preferencia por el
// blanco mientras su contraste sea razonable, como en Material).
Color colorSobre(Color fondo) =>
    contraste(Colors.white, fondo) >= 4.0 ? Colors.white : Colors.black;

Color _conLuminosidad(Color c, double delta) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
}

// Esquema de colores a partir de fondo, color principal y color del texto.
ColorScheme esquemaDe(AjustesNegocio a) {
  final fondo = Color(a.colorFondo);
  final principal = Color(a.colorPrincipal);
  final texto = Color(a.colorTexto);
  final oscuro = fondo.computeLuminance() < 0.4;
  final base = ColorScheme.fromSeed(
    seedColor: principal,
    brightness: oscuro ? Brightness.dark : Brightness.light,
  );
  // Las tarjetas se distinguen un poco del fondo: más oscuras sobre fondos
  // claros y más claras sobre fondos oscuros.
  final d = oscuro ? 1.0 : -1.0;
  Color nivel(double k) => _conLuminosidad(fondo, d * k);
  return base.copyWith(
    primary: principal,
    onPrimary: colorSobre(principal),
    surface: fondo,
    surfaceDim: fondo,
    surfaceBright: fondo,
    surfaceContainerLowest: _conLuminosidad(fondo, -d * 0.02),
    surfaceContainerLow: nivel(0.015),
    surfaceContainer: nivel(0.03),
    surfaceContainerHigh: nivel(0.045),
    surfaceContainerHighest: nivel(0.06),
    onSurface: texto,
    onSurfaceVariant: Color.lerp(fondo, texto, 0.8),
  );
}

ThemeData temaDe(AjustesNegocio a) =>
    ThemeData(colorScheme: esquemaDe(a), useMaterial3: true);
