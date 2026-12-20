// Genera los PNG del ícono de la app (mipmap-*/ic_launcher.png y los de web/)
// sin paquetes.
// Regenerar desde la raíz del proyecto:
//   flutter test tool/generar_iconos_test.dart
// Está en tool/ (no en test/) para que `flutter test` normal no lo ejecute.
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

const _acento = Color(0xFF4F5BD5);
const _suave = Color(0xFFDFE1F7);
const _tinta = Color(0xFF313884);
const _blanco = Color(0xFFFFFFFF);

/// Dibuja el logo en la cuadrícula 108 (área visible 18..90 -> cuadro completo).
///
/// Con [completo] el fondo llena el cuadro y el dibujo se encoge: el sistema
/// recorta esos íconos con su propia forma.
void _dibujar(Canvas c, double lado, {bool completo = false}) {
  final k = lado / 72;
  final fondo = Paint()..color = _acento;
  if (completo) {
    c.drawRect(Rect.fromLTWH(0, 0, lado, lado), fondo);
  } else {
    c.drawCircle(Offset(lado / 2, lado / 2), lado / 2, fondo);
  }
  c.save();
  if (completo) {
    c.translate(lado * 0.1, lado * 0.1);
    c.scale(0.8);
  }
  c.scale(k);
  c.translate(-18, -18);
  RRect rr(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
  c.drawRRect(rr(30, 34, 48, 44, 9), Paint()..color = _blanco);
  final suave = Paint()..color = _suave;
  c.drawRRect(
    RRect.fromRectAndCorners(
      const Rect.fromLTWH(30, 34, 48, 14),
      topLeft: const Radius.circular(9),
      topRight: const Radius.circular(9),
    ),
    suave,
  );
  final tinta = Paint()..color = _tinta;
  c.drawRRect(rr(40, 27, 5, 13, 2.5), tinta);
  c.drawRRect(rr(63, 27, 5, 13, 2.5), tinta);
  final palomita = Path()
    ..moveTo(43, 62)
    ..lineTo(51, 70)
    ..lineTo(66, 54);
  c.drawPath(
    palomita,
    Paint()
      ..color = _acento
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  c.restore();
}

Future<void> _guardar(String ruta, int lado, {bool completo = false}) async {
  final grabador = PictureRecorder();
  _dibujar(Canvas(grabador), lado.toDouble(), completo: completo);
  final img = await grabador.endRecording().toImage(lado, lado);
  final datos = await img.toByteData(format: ImageByteFormat.png);
  File(ruta).writeAsBytesSync(datos!.buffer.asUint8List());
}

void main() {
  const tamanos = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  testWidgets('genera ic_launcher.png', (tester) async {
    await tester.runAsync(() async {
      for (final e in tamanos.entries) {
        await _guardar(
          'android/app/src/main/res/mipmap-${e.key}/ic_launcher.png',
          e.value,
        );
      }
      await _guardar('web/favicon.png', 48);
      for (final lado in [192, 512]) {
        await _guardar('web/icons/Icon-$lado.png', lado);
        await _guardar(
          'web/icons/Icon-maskable-$lado.png',
          lado,
          completo: true,
        );
      }
    });
  });
}
