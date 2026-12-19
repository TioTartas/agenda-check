import 'package:material_ui/material_ui.dart';

import 'icono_redondeado.dart';

/// Estado vacío centrado: ícono suave, título, texto opcional y, si se pasa
/// [accion], un botón con "+" que llama a [onAccion].
///
/// Ejemplo:
///   EstadoVacio(
///     icono: Icons.people_outline,
///     titulo: 'Aún no hay clientes',
///     texto: 'Agrega la primera para empezar.',
///     accion: 'Nuevo cliente',
///     onAccion: _nueva,
///   )
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    this.texto,
    this.accion,
    this.onAccion,
    this.iconoAccion = Icons.add,
  });

  final IconData icono;
  final String titulo;
  final String? texto;
  final String? accion;
  final VoidCallback? onAccion;
  // Ícono del botón de [accion] (por defecto, "+").
  final IconData iconoAccion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconoRedondeado(icono: icono, tamano: 64, suave: true),
              const SizedBox(height: 16),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (texto != null) ...[
                const SizedBox(height: 4),
                Text(
                  texto!,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (accion != null) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onAccion,
                  icon: Icon(iconoAccion),
                  label: Text(accion!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
