import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

// De dónde sale una imagen de una cita. Una vez leída se queda con sus bytes:
// al pasar de la miniatura al visor, o al ampliar, se ve sin volver a cargar.
// Cada objeto identifica a su imagen, así que hay que conservarlo entre builds.
class FuenteImagen {
  FuenteImagen(Future<Uint8List> Function() this._traer);
  // Una imagen recién elegida, que ya está en memoria.
  FuenteImagen.lista(Uint8List this._bytes) : _traer = null;

  final Future<Uint8List> Function()? _traer;
  Uint8List? _bytes;

  // Null mientras no se haya leído.
  Uint8List? get bytes => _bytes;

  Future<Uint8List> leer() async => _bytes ??= await _traer!();
}

// Imagen de una cita. Si todavía no se ha leído, la trae (con un indicador). Si
// no se puede mostrar, se ve [alFallar]; si lo que falló fue la lectura, tocarla
// la intenta de nuevo.
class ImagenAdjunta extends StatefulWidget {
  const ImagenAdjunta({
    super.key,
    required this.fuente,
    required this.fit,
    required this.alFallar,
    this.cacheWidth,
  });

  final FuenteImagen fuente;
  final BoxFit fit;
  final Widget alFallar;
  final int? cacheWidth;

  @override
  State<ImagenAdjunta> createState() => _ImagenAdjuntaState();
}

class _ImagenAdjuntaState extends State<ImagenAdjunta> {
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    if (widget.fuente.bytes == null) unawaited(_traer());
  }

  @override
  void didUpdateWidget(ImagenAdjunta anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.fuente == widget.fuente) return;
    _fallo = false;
    if (widget.fuente.bytes == null) unawaited(_traer());
  }

  Future<void> _traer() async {
    final fuente = widget.fuente;
    var bien = true;
    try {
      await fuente.leer();
    } catch (_) {
      bien = false;
    }
    if (!mounted || fuente != widget.fuente) return;
    setState(() => _fallo = !bien);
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
    final bytes = widget.fuente.bytes;
    if (bytes == null) {
      // Aparece poco a poco: leer del equipo es casi inmediato y un indicador
      // que se ve un instante parpadea.
      return Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 300),
          curve: const Interval(0.5, 1),
          builder: (_, opacidad, hijo) =>
              Opacity(opacity: opacidad, child: hijo),
          child: const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    return Image.memory(
      bytes,
      cacheWidth: widget.cacheWidth,
      fit: widget.fit,
      errorBuilder: (context, error, stack) => widget.alFallar,
    );
  }
}
