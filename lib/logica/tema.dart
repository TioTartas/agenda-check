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

// Color de las tarjetas (y del contenedor del calendario): el principal
// mezclado con el fondo, más fuerte en modo oscuro.
Color colorTarjeta(AjustesNegocio a) => Color.lerp(
  Color(a.colorFondo),
  Color(a.colorPrincipal),
  a.oscuro ? 0.28 : 0.18,
)!;

// Esquema de colores a partir del modo, el color principal y el del texto.
ColorScheme esquemaDe(AjustesNegocio a) {
  final fondo = Color(a.colorFondo);
  final principal = Color(a.colorPrincipal);
  final texto = Color(a.colorTexto);
  final base = ColorScheme.fromSeed(
    seedColor: principal,
    brightness: a.oscuro ? Brightness.dark : Brightness.light,
  );
  Color tinte(double k) => Color.lerp(fondo, principal, k)!;
  final f = a.oscuro ? 1.0 : 0.0; // oscuro: mezclas algo más fuertes
  return base.copyWith(
    primary: principal,
    onPrimary: colorSobre(principal),
    surface: fondo,
    surfaceDim: fondo,
    surfaceBright: fondo,
    surfaceContainerLowest: tinte(0.06 + 0.04 * f),
    surfaceContainerLow: colorTarjeta(a),
    surfaceContainer: tinte(0.22 + 0.10 * f),
    surfaceContainerHigh: tinte(0.26 + 0.10 * f),
    surfaceContainerHighest: tinte(0.30 + 0.10 * f),
    onSurface: texto,
    onSurfaceVariant: Color.lerp(fondo, texto, 0.8),
  );
}

// Los íconos siguen el color del texto (por defecto Flutter los pone negros).
ThemeData temaDe(AjustesNegocio a) {
  final esquema = esquemaDe(a);
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    iconTheme: IconThemeData(color: esquema.onSurface),
    listTileTheme: ListTileThemeData(iconColor: esquema.onSurface),
  );
}
