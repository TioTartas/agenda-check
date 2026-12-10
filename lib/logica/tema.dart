import 'package:material_ui/material_ui.dart';

import '../datos/ajustes_repo.dart';
import '../widgets/transicion_suave.dart';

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

// Color de las tarjetas (y del contenedor del calendario): blanco en modo
// claro (la sombra las separa del fondo) y, en oscuro, el fondo aclarado un 7%
// hacia el blanco, sin tinte del principal.
Color colorTarjeta(AjustesNegocio a) => a.oscuro
    ? Color.lerp(Color(a.colorFondo), Colors.white, 0.07)!
    : Colors.white;

// Tono suave del color principal sobre la superficie de tarjeta: el principal
// mezclado con [colorTarjeta] al [t] (0.07 tarjetas principales, 0.16 cuadros
// de ícono). En modo oscuro el porcentaje se multiplica por 1.7 para que se
// note sobre la superficie oscura (0.07 -> 0.12, 0.16 -> 0.27).
Color tonoSuave(AjustesNegocio a, double t) => Color.lerp(
  colorTarjeta(a),
  Color(a.colorPrincipal),
  (a.oscuro ? t * 1.7 : t).clamp(0.0, 1.0),
)!;

// Igual que [tonoSuave] pero a partir de un [ColorScheme] ya construido (para
// los widgets, que solo ven el tema). Da el mismo resultado.
Color tonoSuaveDe(ColorScheme e, double t) => Color.lerp(
  e.surfaceContainerLow,
  e.primary,
  (e.brightness == Brightness.dark ? t * 1.7 : t).clamp(0.0, 1.0),
)!;

// Color para íconos y textos sobre [tonoSuave]: en claro el principal
// oscurecido (canales x 0.62); en oscuro el principal aclarado un 35% hacia
// el blanco. Si no llega a contraste 3 sobre el tono suave de 0.16 (y sobre
// la tarjeta), se sigue oscureciendo (claro) o aclarando (oscuro).
Color tintaPrincipal(AjustesNegocio a) {
  final p = Color(a.colorPrincipal);
  final fondos = [tonoSuave(a, 0.16), tonoSuave(a, 0.07), colorTarjeta(a)];
  var tinta = a.oscuro
      ? Color.lerp(p, Colors.white, 0.35)!
      : Color.from(
          alpha: 1,
          red: p.r * 0.62,
          green: p.g * 0.62,
          blue: p.b * 0.62,
        );
  for (var i = 0; i < 20; i++) {
    if (fondos.every((f) => contraste(tinta, f) >= 3)) break;
    tinta = Color.lerp(tinta, a.oscuro ? Colors.white : Colors.black, 0.15)!;
  }
  return tinta;
}

// Color del principal para TEXTO y trazos sobre tarjeta o fondo (TextButton,
// OutlinedButton, borde de foco, casillas). Parte del principal y lo aclara
// hacia blanco (oscuro) u oscurece hacia negro (claro) en pasos pequeños hasta
// tener contraste >= [contrasteMinimo] con la tarjeta Y con el fondo. No
// sustituye a `primary` (que usan FilledButton y FAB con onPrimary).
Color colorTextoPrincipal(AjustesNegocio a) {
  final fondos = [colorTarjeta(a), Color(a.colorFondo)];
  var color = Color(a.colorPrincipal);
  final destino = a.oscuro ? Colors.white : Colors.black;
  for (var i = 0; i < 40; i++) {
    if (fondos.every((f) => contraste(color, f) >= contrasteMinimo)) break;
    color = Color.lerp(color, destino, 0.06)!;
  }
  return color;
}

// Línea divisoria tenue (~#EFE8EA en claro): la tarjeta con un 8% del texto.
Color lineaTenue(ColorScheme e) =>
    Color.lerp(e.surfaceContainerLow, e.onSurface, 0.08)!;

// Esquema de colores a partir del modo, el color principal y el del texto.
ColorScheme esquemaDe(AjustesNegocio a) {
  final fondo = Color(a.colorFondo);
  final principal = Color(a.colorPrincipal);
  final texto = Color(a.colorTexto);
  final base = ColorScheme.fromSeed(
    seedColor: principal,
    brightness: a.oscuro ? Brightness.dark : Brightness.light,
  );
  // Superficies neutras (gris rosado muy claro en claro, p. ej. #F3EEF0): el
  // fondo mezclado con el texto y apenas un 3% del principal.
  Color neutro(double k) =>
      Color.lerp(Color.lerp(fondo, texto, k)!, principal, 0.03)!;
  final o = a.oscuro;
  return base.copyWith(
    primary: principal,
    onPrimary: colorSobre(principal),
    primaryContainer: tonoSuave(a, 0.16),
    onPrimaryContainer: tintaPrincipal(a),
    surface: fondo,
    surfaceDim: fondo,
    surfaceBright: fondo,
    surfaceContainerLowest: neutro(o ? 0.02 : 0.01),
    surfaceContainerLow: colorTarjeta(a),
    surfaceContainer: neutro(o ? 0.05 : 0.03),
    surfaceContainerHigh: neutro(o ? 0.06 : 0.04),
    surfaceContainerHighest: neutro(o ? 0.07 : 0.05),
    onSurface: texto,
    onSurfaceVariant: Color.lerp(fondo, texto, 0.8),
  );
}

// Escala de texto con jerarquía: títulos 700-800, subtítulos 600, cuerpo 400.
// Parte de la escala M3 por defecto y solo ajusta pesos y colores.
TextTheme _textoDe(TextTheme t, ColorScheme e) {
  TextStyle? peso(TextStyle? s, FontWeight w, [Color? color]) =>
      s?.copyWith(fontWeight: w, color: color);
  return t.copyWith(
    displayLarge: peso(t.displayLarge, FontWeight.w800),
    displayMedium: peso(t.displayMedium, FontWeight.w800),
    displaySmall: peso(t.displaySmall, FontWeight.w800),
    headlineLarge: peso(t.headlineLarge, FontWeight.w800),
    headlineMedium: peso(t.headlineMedium, FontWeight.w800),
    headlineSmall: peso(t.headlineSmall, FontWeight.w700),
    titleLarge: peso(t.titleLarge, FontWeight.w800),
    titleMedium: peso(t.titleMedium, FontWeight.w600),
    titleSmall: peso(t.titleSmall, FontWeight.w600),
    bodyLarge: peso(t.bodyLarge, FontWeight.w400),
    bodyMedium: peso(t.bodyMedium, FontWeight.w400),
    bodySmall: peso(t.bodySmall, FontWeight.w400, e.onSurfaceVariant),
    labelLarge: peso(t.labelLarge, FontWeight.w700),
    labelMedium: peso(t.labelMedium, FontWeight.w600),
    labelSmall: peso(t.labelSmall, FontWeight.w600, e.onSurfaceVariant),
  );
}

// Borde redondeado (radio 20) de los campos de texto.
OutlineInputBorder _bordeCampo(BorderSide lado) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(20),
  borderSide: lado,
);

// Tema completo: fuente Nunito, formas redondeadas y colores de [esquemaDe].
// Los íconos siguen el color del texto (por defecto Flutter los pone negros).
ThemeData temaDe(AjustesNegocio a) {
  final e = esquemaDe(a);
  final base = ThemeData(
    colorScheme: e,
    useMaterial3: true,
    fontFamily: 'Nunito',
  );
  final texto = _textoDe(base.textTheme, e);
  final textoPrincipal = colorTextoPrincipal(a);

  // Botones: píldora, altura cómoda y texto en negrita.
  const forma = StadiumBorder();
  const relleno = EdgeInsets.symmetric(horizontal: 24, vertical: 12);
  const minimo = Size(0, 48);
  final estiloTexto = texto.labelLarge?.copyWith(fontWeight: FontWeight.w700);

  return base.copyWith(
    textTheme: texto,
    iconTheme: IconThemeData(color: e.onSurface),
    // Transición suave (fundido + deslizamiento corto) en todas las plataformas.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: TransicionSuave(),
        TargetPlatform.iOS: TransicionSuave(),
        TargetPlatform.windows: TransicionSuave(),
        TargetPlatform.linux: TransicionSuave(),
        TargetPlatform.macOS: TransicionSuave(),
        TargetPlatform.fuchsia: TransicionSuave(),
      },
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? textoPrincipal : null,
      ),
      checkColor: WidgetStatePropertyAll(colorSobre(textoPrincipal)),
    ),
    // Tarjetas: esquinas 24, sin borde, sombra suave (casi nula en oscuro).
    cardTheme: CardThemeData(
      color: e.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shadowColor: a.oscuro
          ? Colors.black.withValues(alpha: 0.04)
          : const Color(0xFF3A2A30).withValues(alpha: 0.12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: forma,
        padding: relleno,
        minimumSize: minimo,
        textStyle: estiloTexto,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: forma,
        padding: relleno,
        minimumSize: minimo,
        textStyle: estiloTexto,
        foregroundColor: textoPrincipal,
        side: BorderSide(color: e.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: forma,
        padding: relleno,
        minimumSize: minimo,
        textStyle: estiloTexto,
        foregroundColor: textoPrincipal,
      ),
    ),
    // Botón flotante con esquinas muy redondeadas.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    // Diálogos: esquinas 28, sin tinte, título en negrita.
    dialogTheme: DialogThemeData(
      backgroundColor: e.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: texto.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: e.onSurface,
      ),
    ),
    // Campos de texto rellenos, sin borde en reposo y con foco en el principal.
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: e.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: _bordeCampo(BorderSide.none),
      enabledBorder: _bordeCampo(BorderSide.none),
      disabledBorder: _bordeCampo(BorderSide.none),
      focusedBorder: _bordeCampo(BorderSide(color: textoPrincipal, width: 2)),
      errorBorder: _bordeCampo(BorderSide(color: e.error)),
      focusedErrorBorder: _bordeCampo(BorderSide(color: e.error, width: 2)),
    ),
    // Avisos flotantes con esquinas redondeadas y buen contraste.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: e.inverseSurface,
      contentTextStyle: texto.bodyMedium?.copyWith(color: e.onInverseSurface),
      actionTextColor: e.inversePrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    // Hojas inferiores con esquinas superiores 28.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: e.surfaceContainerLow,
      showDragHandle: true,
      dragHandleColor: e.outlineVariant,
      modalBarrierColor: Colors.black.withValues(alpha: 0.4),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    chipTheme: const ChipThemeData(shape: StadiumBorder()),
    listTileTheme: ListTileThemeData(
      iconColor: e.onSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      // Selector tipo maqueta: opción elegida en píldora clara con texto en
      // negrita, la otra transparente; sin bordes (la pista la pone quien lo usa).
      style: SegmentedButton.styleFrom(
        shape: forma,
        side: BorderSide.none,
        backgroundColor: Colors.transparent,
        foregroundColor: e.onSurfaceVariant,
        selectedBackgroundColor: a.oscuro
            ? Color.lerp(Color(a.colorFondo), Colors.white, 0.16)
            : Colors.white,
        selectedForegroundColor: e.onSurface,
        textStyle: texto.labelLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    ),
    // Barra superior plana, título en negrita.
    appBarTheme: AppBarThemeData(
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: texto.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: e.onSurface,
      ),
    ),
    dividerTheme: DividerThemeData(color: lineaTenue(e), space: 1),
  );
}
