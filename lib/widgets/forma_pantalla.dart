import 'package:material_ui/material_ui.dart';

/// true si la ventana tiene tamaño de celular: angosta, o muy baja (un celular
/// acostado). Las tablets quedan fuera en las dos posiciones.
bool esCelular(BuildContext context) {
  final t = MediaQuery.sizeOf(context);
  return t.width < 600 || t.height < 500;
}
