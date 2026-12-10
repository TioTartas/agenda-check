import 'package:material_ui/material_ui.dart';

/// Abre una hoja inferior con [titulo], botón "Cerrar" y [contenido] con
/// scroll (el padding inferior sigue al teclado). Máx. 720 de ancho; con
/// [alta] ocupa ~90% de la altura (para contenido largo).
///
/// - Los errores dentro de la hoja se muestran DENTRO de ella (no con
///   mostrarMensaje, que queda detrás de la barrera).
/// - Al guardar, ciérrala con `Navigator.pop(context, resultado)`; quien la
///   abrió recibe el resultado y puede mostrar el mensaje de éxito.
///
/// Ejemplo:
///   final ok = await abrirHoja(
///     context,
///     titulo: 'Nueva clienta',
///     contenido: (ctx) => FormularioClienta(alGuardar: () => Navigator.pop(ctx, true)),
///   );
///   if (ok == true && context.mounted) mostrarMensaje(context, 'Guardada.');
Future<T?> abrirHoja<T>(
  BuildContext context, {
  required String titulo,
  required Widget Function(BuildContext) contenido,
  bool alta = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (ctx) {
      final tema = Theme.of(ctx);
      final cuerpo = Column(
        mainAxisSize: alta ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 24, right: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: tema.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
          Flexible(
            fit: alta ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                24 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: contenido(ctx),
            ),
          ),
        ],
      );
      if (!alta) return cuerpo;
      return FractionallySizedBox(heightFactor: 0.9, child: cuerpo);
    },
  );
}
