import 'package:material_ui/material_ui.dart';

// Marco común de las pantallas de acceso (entrar, código, elegir negocio...):
// contenido centrado y con desplazamiento, en una tarjeta de ancho acotado
// para que se vea bien en tablet horizontal y en pantallas angostas.
class MarcoAcceso extends StatelessWidget {
  const MarcoAcceso({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.icono = Icons.event_available,
    required this.children,
    this.conAppBar = false,
  });

  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final List<Widget> children;
  // Con barra superior (y botón de atrás) para páginas apiladas.
  final bool conAppBar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return Scaffold(
      appBar: conAppBar ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: e.primaryContainer,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Icon(icono, size: 38, color: e.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    titulo,
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitulo != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitulo!,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: e.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Aviso de error dentro del formulario, con animación corta al aparecer.
class CajaError extends StatelessWidget {
  const CajaError({super.key, this.mensaje});

  final String? mensaje;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: mensaje == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: e.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: e.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        mensaje!,
                        style: TextStyle(color: e.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

// Botón principal que muestra un indicador mientras [cargando].
class BotonCarga extends StatelessWidget {
  const BotonCarga({
    super.key,
    required this.texto,
    required this.cargando,
    required this.onPressed,
  });

  final String texto;
  final bool cargando;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: cargando
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Text(texto),
    );
  }
}
