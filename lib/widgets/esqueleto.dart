import 'package:material_ui/material_ui.dart';

// Esqueletos de carga (bloques grises que laten suave).
//
// IMPORTANTE: el latido es una animación infinita, así que las pruebas con
// pumpAndSettle no terminarían. Por eso los esqueletos SOLO se muestran antes
// del primer dato (mientras [cargando] sea true); en cuanto llega el dato (o
// un error) se reemplazan por el contenido real y la animación se destruye.
// Si el sistema pide menos animaciones (MediaQuery.disableAnimations), los
// bloques se quedan fijos.
//
// Ejemplo:
//   StreamBuilder<List<Cita>>(
//     stream: repo.observar(),
//     builder: (context, snap) {
//       if (cargando(snap)) return const EsqueletoLista();
//       return ListView(...);
//     },
//   )

/// True mientras no ha llegado el primer dato de un Stream/Future.
bool cargando(AsyncSnapshot<dynamic> s) =>
    !s.hasData && !s.hasError && s.connectionState == ConnectionState.waiting;

/// Anima la opacidad (0.5 a 1.0, ~900 ms, repetido) de todo su [child] con UN
/// solo controlador. Envuelve un grupo de [Esqueleto] para que latan juntos.
class EsqueletoLatido extends StatefulWidget {
  const EsqueletoLatido({super.key, required this.child});

  final Widget child;

  @override
  State<EsqueletoLatido> createState() => _EsqueletoLatidoState();
}

class _EsqueletoLatidoState extends State<EsqueletoLatido>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _opacidad = Tween<double>(
    begin: 0.5,
    end: 1,
  ).animate(CurvedAnimation(parent: _controlador, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controlador.stop();
    } else if (!_controlador.isAnimating) {
      _controlador.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacidad, child: widget.child);
}

/// Bloque gris estático (sin animación propia). Para que lata, ponlo dentro de
/// un [EsqueletoLatido] ([EsqueletoLista] y [EsqueletoTarjeta] ya lo hacen).
class Esqueleto extends StatelessWidget {
  const Esqueleto({super.key, this.ancho, this.alto = 16, this.radio = 8});

  /// Ancho; null = ocupa todo el disponible.
  final double? ancho;
  final double alto;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radio),
      ),
    );
  }
}

/// Tarjeta esqueleto que late sola (un controlador).
class EsqueletoTarjeta extends StatelessWidget {
  const EsqueletoTarjeta({super.key, this.alto = 96});

  final double alto;

  @override
  Widget build(BuildContext context) {
    return EsqueletoLatido(child: Esqueleto(alto: alto, radio: 24));
  }
}

/// Lista de [filas] tipo tarjeta (círculo de 40 + 2 líneas), con un solo
/// latido para todo el grupo. No se desplaza (úsala en lugar de la lista).
class EsqueletoLista extends StatelessWidget {
  const EsqueletoLista({super.key, this.filas = 6, this.avatar = true});

  final int filas;

  /// Si es true, cada fila lleva un círculo de 40 a la izquierda.
  final bool avatar;

  @override
  Widget build(BuildContext context) {
    return EsqueletoLatido(
      // En una ventana baja lo que no cabe se recorta en vez de desbordarse.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (var i = 0; i < filas; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    if (avatar) ...[
                      const Esqueleto(ancho: 40, alto: 40, radio: 20),
                      const SizedBox(width: 16),
                    ],
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Esqueleto(alto: 14),
                          SizedBox(height: 8),
                          Esqueleto(ancho: 120, alto: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
