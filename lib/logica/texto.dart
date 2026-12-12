const _conAcento = 'áàäâéèëêíìïîóòöôúùüûñ';
const _sinAcento = 'aaaaeeeeiiiioooouuuun';

// Minúsculas y sin acentos, para comparar textos.
String normalizar(String texto) {
  final t = texto.toLowerCase();
  final b = StringBuffer();
  for (final c in t.split('')) {
    final i = _conAcento.indexOf(c);
    b.write(i >= 0 ? _sinAcento[i] : c);
  }
  return b.toString();
}

// Indica si un cliente coincide con la búsqueda (por nombre o teléfono).
bool coincideCliente({
  required String nombre,
  String? telefono,
  required String busqueda,
}) {
  final texto = busqueda.trim();
  if (texto.isEmpty) return true;
  if (normalizar(nombre).contains(normalizar(texto))) return true;
  final digitos = texto.replaceAll(RegExp(r'\s+'), '');
  return digitos.isNotEmpty && (telefono ?? '').contains(digitos);
}

// Iniciales de un nombre: primera letra del primer nombre y de la última
// palabra, en mayúscula ("Ángela Núñez" -> "ÁN", "Ana" -> "A").
String iniciales(String nombre) {
  final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (partes.isEmpty) return '';
  final primera = partes.first.substring(0, 1).toUpperCase();
  if (partes.length == 1) return primera;
  return primera + partes.last.substring(0, 1).toUpperCase();
}

// Nombres de los servicios de una cita: "A + B + C".
String textoServicios(List<String> nombres) => nombres.join(' + ');

// Variante compacta: "A" o "A +2" (el primero y cuántos más hay).
String textoServiciosCompacto(List<String> nombres) {
  if (nombres.isEmpty) return '';
  if (nombres.length == 1) return nombres.first;
  return '${nombres.first} +${nombres.length - 1}';
}
