import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../datos/adjuntos_repo.dart';
import 'imagen_adjunta.dart';

const _lado = 96.0;

// Sección "Imágenes (n/5)": miniaturas cuadradas de las imágenes de una cita.
// Tocar una llama a [onAbrir] con su posición. Con [onQuitar] cada miniatura
// lleva una ✕; con [onAgregar] (y menos de 5) aparece el recuadro "Agregar".
class ImagenesCita extends StatelessWidget {
  const ImagenesCita({
    super.key,
    required this.archivos,
    required this.onAbrir,
    this.onQuitar,
    this.onAgregar,
    this.descargar,
    this.guardando = false,
  });

  final List<File> archivos;
  final void Function(int indice) onAbrir;
  final void Function(int indice)? onQuitar;
  final VoidCallback? onAgregar;
  // Trae al equipo una imagen que todavía no está (ver [ImagenAdjunta]).
  final Future<void> Function(File archivo)? descargar;
  // Con true el recuadro "Agregar" muestra que se están guardando.
  final bool guardando;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Imágenes (${archivos.length}/$maxAdjuntosPorCita)',
          style: tema.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, f) in archivos.indexed)
              _Miniatura(
                key: ValueKey(f.path),
                archivo: f,
                descargar: descargar,
                onAbrir: () => onAbrir(i),
                onQuitar: onQuitar == null ? null : () => onQuitar!(i),
              ),
            if (onAgregar != null && archivos.length < maxAdjuntosPorCita)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: guardando ? null : onAgregar,
                child: Container(
                  width: _lado,
                  height: _lado,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (guardando)
                        const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      else
                        const Icon(Icons.add_photo_alternate_outlined),
                      const SizedBox(height: 4),
                      Text(
                        guardando ? 'Guardando…' : 'Agregar',
                        style: tema.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({
    super.key,
    required this.archivo,
    required this.onAbrir,
    this.onQuitar,
    this.descargar,
  });

  final File archivo;
  final Future<void> Function(File archivo)? descargar;
  final VoidCallback onAbrir;
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final ancho = (_lado * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox(
      width: _lado,
      height: _lado,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: onAbrir,
                child: ImagenAdjunta(
                  archivo: archivo,
                  descargar: descargar,
                  cacheWidth: ancho,
                  fit: BoxFit.cover,
                  alFallar: Container(
                    color: e.surfaceContainerHighest,
                    child: Icon(Icons.broken_image_outlined, color: e.outline),
                  ),
                ),
              ),
            ),
          ),
          if (onQuitar != null)
            Positioned(
              top: 2,
              right: 2,
              child: InkWell(
                onTap: onQuitar,
                child: Tooltip(
                  message: 'Quitar imagen',
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: e.inverseSurface,
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: e.onInverseSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
