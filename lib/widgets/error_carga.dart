import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/errores_datos.dart';
import 'estado_vacio.dart';

/// Error al cargar datos (de la nube), con botón Reintentar. Se usa donde una
/// lista o tarjeta tendría un estado vacío: un error nunca debe verse como
/// "no hay nada".
///
/// Reintentar llama a `datos.refrescar()` (vuelve a leer las consultas vivas)
/// y después a [alReintentar], útil para recrear un Future. Mientras espera,
/// el botón queda deshabilitado. Con [compacto] se ve como una fila corta para
/// tarjetas.
///
/// Ejemplo:
///   if (snapshot.hasError && !snapshot.hasData) {
///     return ErrorCarga(error: snapshot.error!, datos: datos);
///   }
class ErrorCarga extends StatefulWidget {
  const ErrorCarga({
    super.key,
    required this.error,
    required this.datos,
    this.alReintentar,
    this.compacto = false,
  });

  final Object error;
  final Datos datos;
  final VoidCallback? alReintentar;
  final bool compacto;

  @override
  State<ErrorCarga> createState() => _ErrorCargaState();
}

class _ErrorCargaState extends State<ErrorCarga> {
  bool _esperando = false;

  Future<void> _reintentar() async {
    if (_esperando) return;
    setState(() => _esperando = true);
    try {
      widget.alReintentar?.call();
      await widget.datos.refrescar();
    } catch (_) {
      // Si vuelve a fallar, el error llega por la propia consulta.
    } finally {
      if (mounted) setState(() => _esperando = false);
    }
  }

  // El título ya dice "Sin conexión": el mensaje de falta de conexión no lo
  // repite. Los demás mensajes de red (p. ej. conexión segura) se dejan.
  String _textoMensaje(ErrorDatos error) =>
      error.esProblemaDeRed &&
          error.message.startsWith('Sin conexión a internet')
      ? 'Revisa tu red e inténtalo de nuevo.'
      : error.message;

  @override
  Widget build(BuildContext context) {
    final error = traducirErrorDatos(widget.error);
    final deRed = error.esProblemaDeRed;
    final titulo = deRed ? 'Sin conexión' : 'No se pudo cargar';
    final icono = deRed ? Icons.cloud_off : Icons.error_outline;
    if (!widget.compacto) {
      return EstadoVacio(
        icono: icono,
        titulo: titulo,
        texto: _textoMensaje(error),
        accion: 'Reintentar',
        iconoAccion: Icons.refresh,
        onAccion: _esperando ? null : _reintentar,
      );
    }
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icono, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: tema.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  _textoMensaje(error),
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _esperando ? null : _reintentar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
