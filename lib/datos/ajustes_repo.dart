import 'base_de_datos.dart';

const nombreNegocioPorDefecto = 'nailsCheck';
// Colors.pink (semilla del tema original) y el `secondary` que genera
// ColorScheme.fromSeed con esa semilla en modo claro.
const colorPrimarioPorDefecto = 0xFFE91E63;
const colorSecundarioPorDefecto = 0xFF75565B;
const largoMaximoNombreNegocio = 40;

const _claveNombre = 'nombre_negocio';
const _clavePrimario = 'color_primario';
const _claveSecundario = 'color_secundario';

// Nombre y colores del negocio. Los colores son enteros ARGB opacos.
class AjustesNegocio {
  final String nombre;
  final int colorPrimario;
  final int colorSecundario;

  const AjustesNegocio({
    this.nombre = nombreNegocioPorDefecto,
    this.colorPrimario = colorPrimarioPorDefecto,
    this.colorSecundario = colorSecundarioPorDefecto,
  });

  @override
  bool operator ==(Object other) =>
      other is AjustesNegocio &&
      other.nombre == nombre &&
      other.colorPrimario == colorPrimario &&
      other.colorSecundario == colorSecundario;

  @override
  int get hashCode => Object.hash(nombre, colorPrimario, colorSecundario);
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
  colorPrimario: hexAColor(m[_clavePrimario] ?? '') ?? colorPrimarioPorDefecto,
  colorSecundario:
      hexAColor(m[_claveSecundario] ?? '') ?? colorSecundarioPorDefecto,
);

Stream<AjustesNegocio> verAjustesNegocio(BaseDeDatos bd) =>
    bd.select(bd.ajustes).watch().map(
      (filas) => _desdeMapa({for (final f in filas) f.clave: f.valor}),
    );

Future<AjustesNegocio> leerAjustesNegocio(BaseDeDatos bd) async {
  final filas = await bd.select(bd.ajustes).get();
  return _desdeMapa({for (final f in filas) f.clave: f.valor});
}

Future<void> _guardar(BaseDeDatos bd, String clave, String valor) => bd
    .into(bd.ajustes)
    .insertOnConflictUpdate(AjustesCompanion.insert(clave: clave, valor: valor));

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
  int? primario,
  int? secundario,
}) => bd.transaction(() async {
  if (primario != null) await _guardar(bd, _clavePrimario, colorAHex(primario));
  if (secundario != null) {
    await _guardar(bd, _claveSecundario, colorAHex(secundario));
  }
});

// Borra los colores guardados: vuelven a los de por defecto.
Future<void> restablecerApariencia(BaseDeDatos bd) => (bd.delete(
  bd.ajustes,
)..where((a) => a.clave.isIn([_clavePrimario, _claveSecundario]))).go();

// Para datos de ejemplo: vuelve a escribir lo leído antes de borrar.
Future<void> restaurarAjustesNegocio(BaseDeDatos bd, AjustesNegocio a) =>
    bd.transaction(() async {
      await _guardar(bd, _claveNombre, a.nombre);
      await _guardar(bd, _clavePrimario, colorAHex(a.colorPrimario));
      await _guardar(bd, _claveSecundario, colorAHex(a.colorSecundario));
    });
