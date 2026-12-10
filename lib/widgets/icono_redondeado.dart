import 'package:material_ui/material_ui.dart';

// Ícono dentro de un cuadro redondeado. Variantes:
// - normal: fondo en el color principal e ícono en el color sobre él.
// - [suave]: fondo en tono suave del principal (primaryContainer) e ícono en
//   la tinta del principal (onPrimaryContainer).
// - [blanco]: fondo de tarjeta (blanco en claro) e ícono en la tinta; para
//   tarjetas que ya llevan un tono suave de fondo.
class IconoRedondeado extends StatelessWidget {
  final IconData icono;
  final double tamano;
  final bool suave;
  final bool blanco;

  const IconoRedondeado({
    super.key,
    required this.icono,
    this.tamano = 44,
    this.suave = false,
    this.blanco = false,
  });

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final tinta = suave || blanco;
    final fondo = blanco
        ? e.surfaceContainerLow
        : suave
        ? e.primaryContainer
        : e.primary;
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(tamano * 0.34),
      ),
      child: Icon(
        icono,
        size: tamano * 0.5,
        color: tinta ? e.onPrimaryContainer : e.onPrimary,
      ),
    );
  }
}
