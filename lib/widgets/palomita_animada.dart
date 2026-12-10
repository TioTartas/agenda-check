import 'package:material_ui/material_ui.dart';

/// Palomita dentro de un círculo: el círculo crece (escala 0.6 a 1) y el trazo
/// de la palomita se dibuja de 0 a 1 en ~350 ms. Con `animar: false` (o con
/// animaciones desactivadas en el sistema) se pinta completa.
///
/// Ejemplo: `PalomitaAnimada(tamano: 24, color: Colors.green)`
class PalomitaAnimada extends StatelessWidget {
  const PalomitaAnimada({
    super.key,
    this.tamano = 20,
    this.color,
    this.animar = true,
  });

  final double tamano;

  /// Color del círculo; null = color principal del tema.
  final Color? color;
  final bool animar;

  @override
  Widget build(BuildContext context) {
    final fondo = color ?? Theme.of(context).colorScheme.primary;
    // Trazo en blanco o negro según el contraste con el círculo.
    final trazo = fondo.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    Widget pintar(double t) => CustomPaint(
      size: Size.square(tamano),
      painter: _PintorPalomita(progreso: t, fondo: fondo, trazo: trazo),
    );
    if (!animar || MediaQuery.disableAnimationsOf(context)) return pintar(1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => pintar(t),
    );
  }
}

class _PintorPalomita extends CustomPainter {
  _PintorPalomita({
    required this.progreso,
    required this.fondo,
    required this.trazo,
  });

  final double progreso;
  final Color fondo;
  final Color trazo;

  @override
  void paint(Canvas canvas, Size size) {
    final lado = size.width;
    final centro = Offset(lado / 2, lado / 2);
    // Círculo: escala de 0.6 a 1.
    final escala = 0.6 + 0.4 * progreso;
    canvas.drawCircle(centro, lado / 2 * escala, Paint()..color = fondo);

    // Palomita: dos tramos que se recortan según el progreso.
    final p1 = Offset(lado * 0.28, lado * 0.52);
    final p2 = Offset(lado * 0.44, lado * 0.67);
    final p3 = Offset(lado * 0.72, lado * 0.35);
    final camino = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy);
    final metrica = camino.computeMetrics().first;
    canvas.drawPath(
      metrica.extractPath(0, metrica.length * progreso),
      Paint()
        ..color = trazo
        ..style = PaintingStyle.stroke
        ..strokeWidth = lado * 0.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PintorPalomita o) =>
      o.progreso != progreso || o.fondo != fondo || o.trazo != trazo;
}
