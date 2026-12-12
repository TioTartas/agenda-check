import 'package:material_ui/material_ui.dart';

import '../logica/texto.dart';

/// Servicios de una cita en una línea: "A + B + C" si caben en el ancho
/// disponible; si no, la variante compacta ("A +2"), y con puntos suspensivos
/// como último recurso.
class TextoServicios extends StatelessWidget {
  const TextoServicios(
    this.nombres, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.textAlign,
    this.prefijo = '',
    this.sufijo = '',
  });

  final List<String> nombres;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;

  // Texto fijo antes y después de los servicios (cuentan para saber si cabe).
  final String prefijo;
  final String sufijo;

  @override
  Widget build(BuildContext context) {
    final estilo = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, c) {
        final completo = '$prefijo${textoServicios(nombres)}$sufijo';
        var texto = completo;
        if (nombres.length > 1 && c.maxWidth.isFinite) {
          final p = TextPainter(
            text: TextSpan(text: completo, style: estilo),
            maxLines: maxLines,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: c.maxWidth);
          if (p.didExceedMaxLines) {
            texto = '$prefijo${textoServiciosCompacto(nombres)}$sufijo';
          }
          p.dispose();
        }
        return Text(
          texto,
          style: style,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
        );
      },
    );
  }
}
