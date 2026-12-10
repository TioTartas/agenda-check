import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Diálogo ligero de celebración: ícono grande con entrada elástica (~600 ms),
/// confeti simple (un solo controlador y un CustomPainter, ~1.2 s, sin repetir)
/// y vibración al aparecer. Se cierra al tocar cualquier parte o con "¡Listo!".
/// Con animaciones desactivadas en el sistema todo aparece ya terminado.
///
/// Ejemplo:
///   await mostrarCelebracion(
///     context,
///     titulo: '¡Tarjeta completa!',
///     detalle: 'Ganaste un servicio gratis',
///   );
Future<void> mostrarCelebracion(
  BuildContext context, {
  required String titulo,
  String? detalle,
}) {
  HapticFeedback.mediumImpact();
  return showDialog<void>(
    context: context,
    builder: (_) => _Celebracion(titulo: titulo, detalle: detalle),
  );
}

class _Celebracion extends StatefulWidget {
  const _Celebracion({required this.titulo, this.detalle});

  final String titulo;
  final String? detalle;

  @override
  State<_Celebracion> createState() => _CelebracionState();
}

class _CelebracionState extends State<_Celebracion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  bool _iniciado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciado) return;
    _iniciado = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controlador.value = 1;
    } else {
      _controlador.forward();
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final colores = [
      e.primary,
      e.primaryContainer,
      e.tertiary,
      const Color(0xFFFFC107),
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Center(
        child: SizedBox(
          width: 320,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _PintorConfeti(_controlador, colores),
                  ),
                ),
              ),
              Dialog(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _controlador,
                        builder: (context, hijo) {
                          // Los primeros 600 ms (la mitad) escalan el ícono.
                          final t = (_controlador.value / 0.5).clamp(0.0, 1.0);
                          return Transform.scale(
                            scale: Curves.elasticOut.transform(t),
                            child: hijo,
                          );
                        },
                        child: Icon(
                          Icons.emoji_events,
                          size: 72,
                          color: e.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.titulo,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (widget.detalle != null) ...[
                        const SizedBox(height: 8),
                        Text(widget.detalle!, textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('¡Listo!'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confeti: 14 piezas que salen del centro-arriba, se dispersan y caen
/// desvaneciéndose. Posiciones calculadas de forma determinista.
class _PintorConfeti extends CustomPainter {
  _PintorConfeti(this.animacion, this.colores) : super(repaint: animacion);

  final Animation<double> animacion;
  final List<Color> colores;

  static const _piezas = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(animacion.value);
    final opacidad = (1 - ((animacion.value - 0.7) / 0.3)).clamp(0.0, 1.0);
    if (animacion.value == 0 || opacidad == 0) return;
    final origen = Offset(size.width / 2, size.height * 0.3);
    final pintura = Paint();
    for (var i = 0; i < _piezas; i++) {
      final angulo = (i / _piezas) * 2 * math.pi + i * 0.4;
      final alcance = 90.0 + (i % 4) * 40;
      final x = origen.dx + math.cos(angulo) * alcance * t;
      // Se dispersan hacia fuera y además caen con la gravedad.
      final y = origen.dy + math.sin(angulo) * alcance * 0.6 * t + 140 * t * t;
      pintura.color = colores[i % colores.length].withValues(alpha: opacidad);
      if (i.isEven) {
        canvas.drawCircle(Offset(x, y), 5, pintura);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(angulo + t * 4);
        canvas.drawRect(const Rect.fromLTWH(-4, -4, 8, 8), pintura);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PintorConfeti o) => false;
}
