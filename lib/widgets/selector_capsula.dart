import 'package:material_ui/material_ui.dart';

/// Selector en cápsula: pista redondeada y la opción elegida como píldora que
/// se desliza. Todas las opciones miden lo mismo (la más ancha).
class SelectorCapsula<T> extends StatelessWidget {
  const SelectorCapsula({
    super.key,
    required this.opciones,
    required this.valor,
    required this.onChanged,
    this.iconos,
    this.relleno = 18,
  });

  /// Espacio a los lados de cada etiqueta.
  final double relleno;

  /// Pares (valor, etiqueta).
  final List<(T, String)> opciones;
  final T valor;
  final ValueChanged<T> onChanged;

  /// Ícono opcional por opción (misma longitud y orden que [opciones]).
  final List<IconData>? iconos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final oscuro = e.brightness == Brightness.dark;
    // La pista se oscurece respecto a la tarjeta donde esté (10% del texto) y la
    // píldora elegida queda más clara que la pista, con sombra.
    final pista = Color.lerp(e.surfaceContainerLow, e.onSurface, 0.10)!;
    final fondoElegida = oscuro
        ? Color.lerp(pista, Colors.white, 0.16)!
        : Color.lerp(e.surfaceContainerLow, Colors.white, 0.7)!;
    final indice = opciones.indexWhere((o) => o.$1 == valor);
    final n = opciones.length;

    return DecoratedBox(
      decoration: ShapeDecoration(color: pista, shape: const StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: IntrinsicWidth(
          child: Stack(
            children: [
              if (indice >= 0)
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: n > 1
                        ? Alignment(-1 + 2 * indice / (n - 1), 0)
                        : Alignment.center,
                    child: FractionallySizedBox(
                      widthFactor: 1 / n,
                      heightFactor: 1,
                      child: DecoratedBox(
                        key: const ValueKey('selector_capsula_elegida'),
                        decoration: ShapeDecoration(
                          color: fondoElegida,
                          shape: const StadiumBorder(),
                          shadows: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: oscuro ? 0.3 : 0.12,
                              ),
                              blurRadius: 3,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final o in opciones)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: o.$1 == valor,
                        excludeSemantics: true,
                        label: o.$2,
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => onChanged(o.$1),
                          child: SizedBox(
                            height: 36,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: relleno,
                              ),
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (iconos != null) ...[
                                      Icon(
                                        iconos![opciones.indexOf(o)],
                                        size: 18,
                                        color: o.$1 == valor
                                            ? e.onSurface
                                            : e.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      o.$2,
                                      maxLines: 1,
                                      style: tema.textTheme.labelLarge
                                          ?.copyWith(
                                            fontSize: 14,
                                            fontWeight: o.$1 == valor
                                                ? FontWeight.w800
                                                : FontWeight.w700,
                                            color: o.$1 == valor
                                                ? e.onSurface
                                                : e.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
