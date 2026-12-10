import 'package:material_ui/material_ui.dart';

/// Campo de búsqueda en forma de píldora (un solo TextField) con lupa y botón
/// "Borrar" cuando hay texto. [ayuda] se muestra como hintText.
/// Si no se pasa [controlador], crea uno interno y lo libera.
///
/// Ejemplo:
///   BuscadorPildora(
///     ayuda: 'Buscar por nombre o teléfono',
///     onChanged: (t) => setState(() => _filtro = t),
///   )
class BuscadorPildora extends StatefulWidget {
  const BuscadorPildora({
    super.key,
    this.controlador,
    required this.ayuda,
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController? controlador;
  final String ayuda;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  State<BuscadorPildora> createState() => _BuscadorPildoraState();
}

class _BuscadorPildoraState extends State<BuscadorPildora> {
  TextEditingController? _propio;
  TextEditingController get _c =>
      widget.controlador ?? (_propio ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _c.addListener(_cambio);
  }

  @override
  void didUpdateWidget(BuscadorPildora viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.controlador != widget.controlador) {
      (viejo.controlador ?? _propio)?.removeListener(_cambio);
      _c.addListener(_cambio);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_cambio);
    _propio?.dispose();
    super.dispose();
  }

  void _cambio() {
    if (mounted) setState(() {});
  }

  void _borrar() {
    _c.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final deTema = tema.inputDecorationTheme;
    final colorFoco = deTema.focusedBorder?.borderSide.color ?? e.primary;
    OutlineInputBorder borde(BorderSide lado) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: lado,
    );
    return SizedBox(
      height: 52,
      child: TextField(
        controller: _c,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.ayuda,
          filled: true,
          fillColor: deTema.fillColor ?? e.surfaceContainerHighest,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Borrar',
                  onPressed: _borrar,
                ),
          border: borde(BorderSide.none),
          enabledBorder: borde(BorderSide.none),
          focusedBorder: borde(BorderSide(color: colorFoco, width: 2)),
        ),
      ),
    );
  }
}
