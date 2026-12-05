import 'base_de_datos.dart';

const nombreNegocioPorDefecto = 'nailsCheck';
// Valores que genera ColorScheme.fromSeed(Colors.pink) en modo claro:
// fondo = surface, principal = la semilla y texto = onSurface.
const colorFondoPorDefecto = 0xFFFFF8F7;
const colorPrincipalPorDefecto = 0xFFE91E63;
const colorTextoPorDefecto = 0xFF22191A;
const largoMaximoNombreNegocio = 40;

const _claveNombre = 'nombre_negocio';
const _claveFondo = 'color_fondo';
const _clavePrincipal = 'color_principal';
const _claveTexto = 'color_texto';
// Clave de versiones anteriores: era el color principal. (La del secundario
// 'color_secundario' se ignora.)
const _clavePrimarioAntigua = 'color_primario';

// Nombre y colores del negocio. Los colores son enteros ARGB opacos.
class AjustesNegocio {
  final String nombre;
  final int colorFondo;
  final int colorPrincipal;
  final int colorTexto;

  const AjustesNegocio({
    this.nombre = nombreNegocioPorDefecto,
    this.colorFondo = colorFondoPorDefecto,
    this.colorPrincipal = colorPrincipalPorDefecto,
    this.colorTexto = colorTextoPorDefecto,
  });

  @override
  bool operator ==(Object other) =>
      other is AjustesNegocio &&
      other.nombre == nombre &&
      other.colorFondo == colorFondo &&
      other.colorPrincipal == colorPrincipal &&
      other.colorTexto == colorTexto;

  @override
  int get hashCode =>
      Object.hash(nombre, colorFondo, colorPrincipal, colorTexto);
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

AjustesNegocio _desdeMapa(Map<String, String> m) => AjustesNegocio(
  nombre: (m[_claveNombre]?.trim().isNotEmpty ?? false)
      ? m[_claveNombre]!
      : nombreNegocioPorDefecto,
  colorFondo: hexAColor(m[_claveFondo] ?? '') ?? colorFondoPorDefecto,
  colorPrincipal:
      hexAColor(m[_clavePrincipal] ?? '') ??
      hexAColor(m[_clavePrimarioAntigua] ?? '') ??
      colorPrincipalPorDefecto,
  colorTexto: hexAColor(m[_claveTexto] ?? '') ?? colorTextoPorDefecto,
);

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
  final limpio = nombre.trim();
  if (limpio.isEmpty) {
    throw ArgumentError('El nombre del negocio no puede estar vacío.');
  }
  if (limpio.length > largoMaximoNombreNegocio) {
    throw ArgumentError(
      'El nombre del negocio no puede pasar de $largoMaximoNombreNegocio caracteres.',
    );
  }
  await _guardar(bd, _claveNombre, limpio);
}

Future<void> guardarColores(
  BaseDeDatos bd, {
  int? fondo,
  int? principal,
  int? texto,
}) => bd.transaction(() async {
  if (fondo != null) await _guardar(bd, _claveFondo, colorAHex(fondo));
  if (principal != null) {
    await _guardar(bd, _clavePrincipal, colorAHex(principal));
  }
  if (texto != null) await _guardar(bd, _claveTexto, colorAHex(texto));
});

// Borra los colores guardados (también las claves antiguas): vuelven a los
// de por defecto.
Future<void> restablecerApariencia(BaseDeDatos bd) =>
    (bd.delete(bd.ajustes)..where(
          (a) => a.clave.isIn([
            _claveFondo,
            _clavePrincipal,
            _claveTexto,
            _clavePrimarioAntigua,
            'color_secundario',
          ]),
        ))
        .go();

// Para datos de ejemplo: vuelve a escribir lo leído antes de borrar.
Future<void> restaurarAjustesNegocio(BaseDeDatos bd, AjustesNegocio a) =>
    bd.transaction(() async {
      await _guardar(bd, _claveNombre, a.nombre);
      await _guardar(bd, _claveFondo, colorAHex(a.colorFondo));
      await _guardar(bd, _clavePrincipal, colorAHex(a.colorPrincipal));
      await _guardar(bd, _claveTexto, colorAHex(a.colorTexto));
    });
