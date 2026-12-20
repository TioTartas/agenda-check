import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

// Imagen de una cita. Si el archivo no está en el equipo y hay [descargar], lo
// trae primero (con un indicador). Si no se puede mostrar, se ve [alFallar]; si
// lo que falló fue la descarga, tocarla la intenta de nuevo.
class ImagenAdjunta extends StatefulWidget {
  const ImagenAdjunta({
    super.key,
    required this.archivo,
    required this.fit,
    required this.alFallar,
    this.descargar,
    this.cacheWidth,
  });

  final File archivo;
  final BoxFit fit;
  final Widget alFallar;
  final Future<void> Function(File archivo)? descargar;
  final int? cacheWidth;

  @override
  State<ImagenAdjunta> createState() => _ImagenAdjuntaState();
}

class _ImagenAdjuntaState extends State<ImagenAdjunta> {
  late bool _lista = widget.descargar == null || widget.archivo.existsSync();
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    if (!_lista) unawaited(_traer());
  }

  @override
  void didUpdateWidget(ImagenAdjunta anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.archivo.path == widget.archivo.path) return;
    _fallo = false;
    _lista = widget.descargar == null || widget.archivo.existsSync();
    if (!_lista) unawaited(_traer());
  }

  Future<void> _traer() async {
    final archivo = widget.archivo;
    var bien = true;
    try {
      await widget.descargar!(archivo);
    } catch (_) {
      bien = false;
    }
    if (!mounted || archivo.path != widget.archivo.path) return;
    setState(() {
      _lista = bien;
      _fallo = !bien;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_fallo) {
      return GestureDetector(
        onTap: () {
          setState(() => _fallo = false);
          unawaited(_traer());
        },
        child: Tooltip(
          message: 'No se pudo cargar. Toca para reintentar.',
          child: widget.alFallar,
        ),
      );
    }
    if (!_lista) {
      return const Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    return Image.file(
      widget.archivo,
      cacheWidth: widget.cacheWidth,
      fit: widget.fit,
      errorBuilder: (context, error, stack) => widget.alFallar,
    );
  }
}
