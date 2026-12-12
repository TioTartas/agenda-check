import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Lado (px) del PNG que se guarda como logo.
const ladoLogoPng = 512;

/// Pantalla para encuadrar el logo: un marco cuadrado fijo al centro, la
/// imagen se mueve con un dedo y se acerca con dos. Al guardar devuelve (con
/// `Navigator.pop`) un PNG de [ladoLogoPng] x [ladoLogoPng] con lo que se ve
/// dentro del marco; las zonas sin imagen quedan transparentes. Cancelar
/// devuelve null.
class AjustarLogoPagina extends StatefulWidget {
  const AjustarLogoPagina({super.key, required this.bytes});

  /// Imagen elegida (ya reducida por el selector, normalmente <= 1600 px).
  final Uint8List bytes;

  @override
  State<AjustarLogoPagina> createState() => _AjustarLogoPaginaState();
}

class _AjustarLogoPaginaState extends State<AjustarLogoPagina> {
  ui.Image? _imagen;
  bool _fallo = false;
  bool _guardando = false;

  TransformationController? _ctrl;
  Rect _marco = Rect.zero;
  double _escalaCover = 1;

  @override
  void initState() {
    super.initState();
    _decodificar();
  }

  Future<void> _decodificar() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final cuadro = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        cuadro.image.dispose();
        return;
      }
      setState(() => _imagen = cuadro.image);
    } catch (_) {
      if (mounted) setState(() => _fallo = true);
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    _imagen?.dispose();
    super.dispose();
  }

  // Matriz inicial: la imagen "contain" dentro del marco (la escala 1 del
  // visor) ampliada hasta "cover" respecto al centro del marco.
  Matrix4 _matrizInicial(Rect marco, double k) {
    final c = marco.width / 2;
    return Matrix4.translationValues(marco.left, marco.top, 0) *
        Matrix4.translationValues(c, c, 0) *
        Matrix4.diagonal3Values(k, k, 1) *
        Matrix4.translationValues(-c, -c, 0);
  }

  // Acota la traslación: si la imagen escalada es mayor que el marco en un eje,
  // lo cubre por completo en ese eje; si es menor, queda completa dentro.
  void _acotar() {
    final ctrl = _ctrl;
    final img = _imagen;
    if (ctrl == null || img == null) return;
    final m = ctrl.value;
    final s = m.storage[0];
    final lado = _marco.width;
    final iw = img.width.toDouble();
    final ih = img.height.toDouble();
    final c = lado / math.max(iw, ih);
    final dw = iw * c;
    final dh = ih * c;

    double eje(double t, double origen, double tam, double marcoIni) {
      // Extremos de la imagen en pantalla: origen*s+t y (origen+tam)*s+t.
      final a = marcoIni - origen * s;
      final b = marcoIni + lado - (origen + tam) * s;
      return t.clamp(math.min(a, b), math.max(a, b)).toDouble();
    }

    final tx = eje(m.storage[12], (lado - dw) / 2, dw, _marco.left);
    final ty = eje(m.storage[13], (lado - dh) / 2, dh, _marco.top);
    if ((tx - m.storage[12]).abs() < 0.01 &&
        (ty - m.storage[13]).abs() < 0.01) {
      return;
    }
    ctrl.value = m.clone()
      ..storage[12] = tx
      ..storage[13] = ty;
  }

  // Dibuja directamente la imagen decodificada en un lienzo de 512 x 512
  // aplicando la matriz del visor; no depende del tamaño de pantalla ni de
  // pixelRatio y conserva la transparencia.
  Future<Uint8List> _generarPng(ui.Image img, Matrix4 m, Rect marco) async {
    final lado = marco.width;
    final iw = img.width.toDouble();
    final ih = img.height.toDouble();
    final s = lado / math.max(iw, ih);
    final dw = iw * s;
    final dh = ih * s;
    final grabador = ui.PictureRecorder();
    final lienzo = Canvas(grabador);
    lienzo.scale(ladoLogoPng / lado);
    lienzo.translate(-marco.left, -marco.top);
    lienzo.transform(m.storage);
    lienzo.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, iw, ih),
      Rect.fromLTWH((lado - dw) / 2, (lado - dh) / 2, dw, dh),
      Paint()
        ..filterQuality = FilterQuality.high
        ..isAntiAlias = true,
    );
    final imagen = await grabador.endRecording().toImage(
      ladoLogoPng,
      ladoLogoPng,
    );
    try {
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      return datos!.buffer.asUint8List();
    } finally {
      imagen.dispose();
    }
  }

  Future<void> _guardar() async {
    final img = _imagen;
    final ctrl = _ctrl;
    if (img == null || ctrl == null || _guardando) return;
    setState(() => _guardando = true);
    try {
      final png = await _generarPng(img, ctrl.value, _marco);
      if (mounted) Navigator.pop(context, png);
    } catch (_) {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _area(ui.Image img) {
    return LayoutBuilder(
      builder: (context, c) {
        final lado = math.min(c.maxWidth, c.maxHeight) * 0.8;
        final marco = Rect.fromLTWH(
          (c.maxWidth - lado) / 2,
          (c.maxHeight - lado) / 2,
          lado,
          lado,
        );
        final iw = img.width.toDouble();
        final ih = img.height.toDouble();
        if (_ctrl == null) {
          _marco = marco;
          _escalaCover = math.max(iw, ih) / math.min(iw, ih);
          _ctrl = TransformationController(_matrizInicial(marco, _escalaCover))
            ..addListener(_acotar);
        }
        final radio = 18 * lado / 52;
        return Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                transformationController: _ctrl,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                minScale: 1,
                maxScale: 5 * _escalaCover,
                child: SizedBox(
                  width: lado,
                  height: lado,
                  child: RawImage(
                    image: img,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _PintorMarco(marco, radio)),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _imagen;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('Ajustar logo')),
      body: Column(
        children: [
          Expanded(
            child: img != null
                ? _area(img)
                : Center(
                    child: _fallo
                        ? const Text(
                            'No se pudo abrir la imagen.',
                            style: TextStyle(color: Colors.white),
                          )
                        : const CircularProgressIndicator(),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _guardando ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: img == null || _guardando ? null : _guardar,
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Oscurece todo menos el marco y dibuja el borde del marco.
class _PintorMarco extends CustomPainter {
  _PintorMarco(this.marco, this.radio);

  final Rect marco;
  final double radio;

  @override
  void paint(Canvas canvas, Size size) {
    final forma = RRect.fromRectAndRadius(marco, Radius.circular(radio));
    final fuera = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(forma);
    canvas.drawPath(fuera, Paint()..color = const Color(0xB3000000));
    canvas.drawRRect(
      forma,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_PintorMarco old) =>
      old.marco != marco || old.radio != radio;
}
