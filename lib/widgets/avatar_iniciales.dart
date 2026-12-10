import 'package:material_ui/material_ui.dart';

import '../logica/texto.dart';

/// Círculo con las iniciales de [nombre] (ver `iniciales()`).
///
/// Fondo por defecto: primaryContainer; texto: onPrimaryContainer. No lleva
/// Hero; si hace falta, envuélvelo: `Hero(tag: ..., child: AvatarIniciales(...))`.
///
/// Ejemplo: `AvatarIniciales(nombre: cliente.nombre, tamano: 48)`
class AvatarIniciales extends StatelessWidget {
  const AvatarIniciales({
    super.key,
    required this.nombre,
    this.tamano = 44,
    this.fondo,
    this.colorTexto,
  });

  final String nombre;
  final double tamano;
  final Color? fondo;
  final Color? colorTexto;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fondo ?? e.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        iniciales(nombre),
        style: TextStyle(
          color: colorTexto ?? e.onPrimaryContainer,
          fontSize: tamano * 0.36,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
