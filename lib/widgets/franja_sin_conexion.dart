import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';

const textoFranjaSinConexion =
    'Sin conexión. Lo que ves puede no estar al día.';

/// Pone debajo de [child] (normalmente el Navigator) una franja discreta que
/// solo aparece mientras `datos.problema` tenga un error de conexión. La
/// franja ocupa su propio espacio (no tapa el contenido), respeta el área
/// segura y se oculta con el teclado abierto. Sin [datos] solo deja pasar a
/// [child].
class ConFranjaSinConexion extends StatelessWidget {
  const ConFranjaSinConexion({
    super.key,
    required this.datos,
    required this.child,
  });

  final Datos? datos;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = datos;
    if (d == null) return _Disposicion(franja: null, child: child);
    return ValueListenableBuilder(
      valueListenable: d.problema,
      builder: (context, problema, _) {
        final tecladoAbierto = MediaQuery.viewInsetsOf(context).bottom > 0;
        return _Disposicion(
          franja: problema == null || tecladoAbierto ? null : _Franja(datos: d),
          child: child,
        );
      },
    );
  }
}

// Estructura fija (el hijo siempre en la misma posición) para no recrear el
// Navigator cuando la franja aparece o desaparece.
class _Disposicion extends StatelessWidget {
  const _Disposicion({required this.franja, required this.child});

  final Widget? franja;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Column(
      children: [
        Expanded(
          child: MediaQuery(
            // La franja ya cubre el área segura de abajo.
            data: franja == null
                ? media
                : media.removePadding(removeBottom: true),
            child: child,
          ),
        ),
        ?franja,
      ],
    );
  }
}

class _Franja extends StatefulWidget {
  const _Franja({required this.datos});

  final Datos datos;

  @override
  State<_Franja> createState() => _FranjaState();
}

class _FranjaState extends State<_Franja> {
  bool _esperando = false;

  Future<void> _reintentar() async {
    if (_esperando) return;
    setState(() => _esperando = true);
    try {
      await widget.datos.refrescar();
    } catch (_) {
      // Si sigue sin haber conexión, la franja se queda.
    } finally {
      if (mounted) setState(() => _esperando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return Material(
      color: e.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Icon(Icons.cloud_off, size: 18, color: e.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  textoFranjaSinConexion,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: e.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(
                onPressed: _esperando ? null : _reintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
