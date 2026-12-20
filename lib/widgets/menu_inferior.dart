import 'package:material_ui/material_ui.dart';

/// Pestañas del inicio en celular, en el orden del menú.
enum PestanaCelular {
  // Otro ícono que en la tablet: aquí el de Citas ya lo usa la Agenda.
  citas('Citas', Icons.list_alt),
  clientes('Clientes', Icons.people),
  agenda('Agenda', Icons.event_note),
  fidelidad('Fidelidad', Icons.loyalty),
  mas('Más', Icons.menu);

  const PestanaCelular(this.etiqueta, this.icono);

  final String etiqueta;
  final IconData icono;
}

/// Menú fijo de abajo para celular, con la Agenda al centro en un círculo que
/// sobresale. Va en `Scaffold.bottomNavigationBar` con `extendBody`: su alto
/// incluye [saliente], transparente salvo el círculo, para que todo el círculo
/// se pueda tocar.
class MenuInferior extends StatelessWidget {
  const MenuInferior({super.key, required this.actual, required this.alElegir});

  static const alto = 76.0;
  static const saliente = 16.0;
  static const _circulo = 64.0;

  final PestanaCelular actual;
  final ValueChanged<PestanaCelular> alElegir;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final abajo = MediaQuery.viewPaddingOf(context).bottom;
    return SizedBox(
      height: alto + saliente + abajo,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: saliente,
            bottom: 0,
            child: Material(
              color: e.surfaceContainerLow,
              shape: Border(top: BorderSide(color: e.outlineVariant)),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: abajo,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in PestanaCelular.values)
                  Expanded(
                    child: p == PestanaCelular.agenda
                        ? _central(context, p)
                        : Padding(
                            padding: const EdgeInsets.only(top: saliente),
                            child: _lateral(context, p),
                          ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _texto(BuildContext context, PestanaCelular p, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        p.etiqueta,
        maxLines: 1,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: p == actual ? FontWeight.w800 : FontWeight.w700,
          color: color,
        ),
      ),
    ),
  );

  Color _tinta(BuildContext context, PestanaCelular p) {
    final e = Theme.of(context).colorScheme;
    return p == actual ? e.onPrimaryContainer : e.onSurfaceVariant;
  }

  Widget _boton(PestanaCelular p, Widget child) => Semantics(
    button: true,
    selected: p == actual,
    label: p.etiqueta,
    excludeSemantics: true,
    onTap: () => alElegir(p),
    child: child,
  );

  Widget _lateral(BuildContext context, PestanaCelular p) {
    final tinta = _tinta(context, p);
    return _boton(
      p,
      Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => alElegir(p),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(p.icono, color: tinta),
              const SizedBox(height: 8),
              _texto(context, p, tinta),
            ],
          ),
        ),
      ),
    );
  }

  Widget _central(BuildContext context, PestanaCelular p) {
    final e = Theme.of(context).colorScheme;
    return _boton(
      p,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => alElegir(p),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Material(
              color: e.primary,
              shape: CircleBorder(
                side: BorderSide(color: e.primaryContainer, width: 5),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => alElegir(p),
                child: SizedBox.square(
                  dimension: _circulo,
                  child: Icon(p.icono, size: 28, color: e.onPrimary),
                ),
              ),
            ),
            _texto(context, p, _tinta(context, p)),
          ],
        ),
      ),
    );
  }
}
