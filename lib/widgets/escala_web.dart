import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

// La app está medida para una tablet de 1280 x 800. En ventanas más grandes se
// agranda completa, en proporción, en vez de dejar botones chicos y huecos.
class EscalaWeb extends StatelessWidget {
  const EscalaWeb({super.key, required this.child});

  static const _maxima = 2.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final f = math
        .min(mq.size.width / 1280, mq.size.height / 800)
        .clamp(1.0, _maxima);
    final tamano = mq.size / f;
    return MediaQuery(
      data: mq.copyWith(
        size: tamano,
        devicePixelRatio: mq.devicePixelRatio * f,
        padding: mq.padding / f,
        viewPadding: mq.viewPadding / f,
        viewInsets: mq.viewInsets / f,
      ),
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox.fromSize(size: tamano, child: child),
      ),
    );
  }
}
