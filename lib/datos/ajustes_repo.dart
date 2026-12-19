import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'base_de_datos.dart';

const nombreNegocioPorDefecto = 'Agenda Check';
// Fondos neutros de cada modo.
const colorFondoClaro = 0xFFFAFAFA;
const colorFondoOscuro = 0xFF121212;
// Principal: índigo del logo de Agenda Check (#4F5BD5).
const colorPrincipalPorDefecto = 0xFF4F5BD5;
// Texto: tonos neutros con un leve matiz cálido, en claro y en oscuro.
const colorTextoClaroPorDefecto = 0xFF1F1D24;
const colorTextoOscuroPorDefecto = 0xFFE6E1EA;
const largoMaximoNombreNegocio = 40;

const _claveLogo = 'logo_negocio';
const _claveNombre = 'nombre_negocio';
const _claveModo = 'modo';
const _clavePrincipal = 'color_principal';
const _claveTextoClaro = 'color_texto_claro';
const _claveTextoOscuro = 'color_texto_oscuro';
// Claves de versiones anteriores.
const _clavePrimarioAntigua = 'color_primario'; // era el principal
const _claveTextoAntigua = 'color_texto'; // era el texto (modo claro)
const _claveFondoAntigua = 'color_fondo'; // oscuro => modo oscuro
const _claveSecundarioAntigua = 'color_secundario'; // se ignora

// Nombre, modo claro/oscuro y colores del negocio. Los colores son enteros
// ARGB opacos.
class AjustesNegocio {
  final String nombre;
  final bool oscuro;
  final int colorPrincipal;
  final int colorTextoClaro;
  final int colorTextoOscuro;

  const AjustesNegocio({
    this.nombre = nombreNegocioPorDefecto,
    this.oscuro = false,
    this.colorPrincipal = colorPrincipalPorDefecto,
    this.colorTextoClaro = colorTextoClaroPorDefecto,
    this.colorTextoOscuro = colorTextoOscuroPorDefecto,
  });

  // Fondo neutro del modo actual.
  int get colorFondo => oscuro ? colorFondoOscuro : colorFondoClaro;

  // Texto del modo actual.
  int get colorTexto => oscuro ? colorTextoOscuro : colorTextoClaro;

  @override
  bool operator ==(Object other) =>
      other is AjustesNegocio &&
      other.nombre == nombre &&
      other.oscuro == oscuro &&
      other.colorPrincipal == colorPrincipal &&
      other.colorTextoClaro == colorTextoClaro &&
      other.colorTextoOscuro == colorTextoOscuro;

  @override
  int get hashCode => Object.hash(
    nombre,
    oscuro,
    colorPrincipal,
    colorTextoClaro,
    colorTextoOscuro,
  );
}

// Entero ARGB opaco -> "#RRGGBB" en mayúsculas.
String colorAHex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

// "#RRGGBB" o "RRGGBB" (cualquier caja) -> entero ARGB opaco; null si no es válido.
int? hexAColor(String texto) {
  var t = texto.trim();
  if (t.startsWith('#')) t = t.substring(1);
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(t)) return null;
  return 0xFF000000 | int.parse(t, radix: 16);
}

double _luminancia(int argb) {
  double canal(int v) {
    final c = v / 255;
    return c <= 0.03928
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * canal((argb >> 16) & 0xFF) +
      0.7152 * canal((argb >> 8) & 0xFF) +
      0.0722 * canal(argb & 0xFF);
}

// Claves de ajustes que también usa la implementación en la nube.
const claveAjusteNombre = _claveNombre;
const claveAjusteModo = _claveModo;
const claveAjustePrincipal = _clavePrincipal;
const claveAjusteTextoClaro = _claveTextoClaro;
const claveAjusteTextoOscuro = _claveTextoOscuro;

// Arma los ajustes a partir de un mapa clave -> valor (lo comparten la base
// local y la nube).
AjustesNegocio ajustesDesdeMapa(Map<String, String> m) => _desdeMapa(m);

// Quita espacios y valida el nombre del negocio; lanza ArgumentError si no
// sirve. Devuelve el nombre ya limpio.
String limpiarNombreNegocio(String nombre) {
  final limpio = nombre.trim();
  if (limpio.isEmpty) {
    throw ArgumentError('El nombre del negocio no puede estar vacío.');
  }
  if (limpio.length > largoMaximoNombreNegocio) {
    throw ArgumentError(
      'El nombre del negocio no puede pasar de $largoMaximoNombreNegocio caracteres.',
    );
  }
  return limpio;
}

AjustesNegocio _desdeMapa(Map<String, String> m) {
  final modo = m[_claveModo];
  final fondoAntiguo = hexAColor(m[_claveFondoAntigua] ?? '');
  final oscuro = modo != null
      ? modo == 'oscuro'
      : (fondoAntiguo != null && _luminancia(fondoAntiguo) < 0.4);
  return AjustesNegocio(
    nombre: (m[_claveNombre]?.trim().isNotEmpty ?? false)
        ? m[_claveNombre]!
        : nombreNegocioPorDefecto,
    oscuro: oscuro,
    colorPrincipal:
        hexAColor(m[_clavePrincipal] ?? '') ??
        hexAColor(m[_clavePrimarioAntigua] ?? '') ??
        colorPrincipalPorDefecto,
    colorTextoClaro:
        hexAColor(m[_claveTextoClaro] ?? '') ??
        hexAColor(m[_claveTextoAntigua] ?? '') ??
        colorTextoClaroPorDefecto,
    colorTextoOscuro:
        hexAColor(m[_claveTextoOscuro] ?? '') ?? colorTextoOscuroPorDefecto,
  );
}

Stream<AjustesNegocio> verAjustesNegocio(BaseDeDatos bd) => bd
    .select(bd.ajustes)
    .watch()
    .map((filas) => _desdeMapa({for (final f in filas) f.clave: f.valor}));

Future<AjustesNegocio> leerAjustesNegocio(BaseDeDatos bd) async {
  final filas = await bd.select(bd.ajustes).get();
  return _desdeMapa({for (final f in filas) f.clave: f.valor});
}

Future<void> _guardar(BaseDeDatos bd, String clave, String valor) => bd
    .into(bd.ajustes)
    .insertOnConflictUpdate(
      AjustesCompanion.insert(clave: clave, valor: valor),
    );

Future<void> guardarNombreNegocio(BaseDeDatos bd, String nombre) async {
  await _guardar(bd, _claveNombre, limpiarNombreNegocio(nombre));
}

Future<void> guardarModoOscuro(BaseDeDatos bd, bool oscuro) =>
    _guardar(bd, _claveModo, oscuro ? 'oscuro' : 'claro');

Future<void> guardarColores(
  BaseDeDatos bd, {
  int? principal,
  int? textoClaro,
  int? textoOscuro,
}) => bd.transaction(() async {
  if (principal != null) {
    await _guardar(bd, _clavePrincipal, colorAHex(principal));
  }
  if (textoClaro != null) {
    await _guardar(bd, _claveTextoClaro, colorAHex(textoClaro));
  }
  if (textoOscuro != null) {
    await _guardar(bd, _claveTextoOscuro, colorAHex(textoOscuro));
  }
});

// Borra modo y colores guardados (también las claves antiguas): vuelven a los
// de por defecto (modo claro).
Future<void> restablecerApariencia(BaseDeDatos bd) =>
    (bd.delete(bd.ajustes)..where(
          (a) => a.clave.isIn([
            _claveModo,
            _clavePrincipal,
            _claveTextoClaro,
            _claveTextoOscuro,
            _clavePrimarioAntigua,
            _claveTextoAntigua,
            _claveFondoAntigua,
            _claveSecundarioAntigua,
          ]),
        ))
        .go();

// Logo del negocio: PNG guardado en base64 en su propia fila de ajustes. No
// forma parte de [AjustesNegocio] para no decodificarlo al cambiar colores.
Uint8List? _decodificarLogo(String? texto) {
  if (texto == null || texto.isEmpty) return null;
  try {
    return base64Decode(texto);
  } on FormatException {
    return null;
  }
}

Stream<Uint8List?> verLogoNegocio(BaseDeDatos bd) =>
    (bd.select(bd.ajustes)..where((a) => a.clave.equals(_claveLogo)))
        .watchSingleOrNull()
        .map((fila) => fila?.valor)
        .distinct()
        .map(_decodificarLogo);

Future<Uint8List?> leerLogoNegocio(BaseDeDatos bd) async {
  final fila = await (bd.select(
    bd.ajustes,
  )..where((a) => a.clave.equals(_claveLogo))).getSingleOrNull();
  return _decodificarLogo(fila?.valor);
}

Future<void> guardarLogoNegocio(BaseDeDatos bd, Uint8List png) =>
    _guardar(bd, _claveLogo, base64Encode(png));

Future<void> quitarLogoNegocio(BaseDeDatos bd) =>
    (bd.delete(bd.ajustes)..where((a) => a.clave.equals(_claveLogo))).go();

// Para datos de ejemplo: vuelve a escribir lo leído antes de borrar.
Future<void> restaurarAjustesNegocio(BaseDeDatos bd, AjustesNegocio a) =>
    bd.transaction(() async {
      await _guardar(bd, _claveNombre, a.nombre);
      await _guardar(bd, _claveModo, a.oscuro ? 'oscuro' : 'claro');
      await _guardar(bd, _clavePrincipal, colorAHex(a.colorPrincipal));
      await _guardar(bd, _claveTextoClaro, colorAHex(a.colorTextoClaro));
      await _guardar(bd, _claveTextoOscuro, colorAHex(a.colorTextoOscuro));
    });
