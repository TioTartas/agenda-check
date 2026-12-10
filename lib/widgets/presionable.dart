import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Vibración muy suave de confirmación. Úsala dentro de un onTap propio.
void vibrarSuave() => HapticFeedback.selectionClick();

/// Efecto de "botón que se hunde": el [child] se encoge a 0.97 (110 ms) mientras
/// hay un dedo encima y vuelve a 1 al soltarlo o cancelar.
///
/// NO maneja el tap: solo escucha con un [Listener] (no entra en la arena de
/// gestos), así que el InkWell/botón hijo conserva su ripple y su onTap.
/// Por eso [Presionable] no tiene onTap; si quieres vibración al tocar, deja
/// [vibrar] en true (vibra al levantar el dedo, sin importar si el hijo lo
/// atendió) o llama a [vibrarSuave] desde tu onTap y pasa `vibrar: false`.
///
/// Ejemplo:
///   Presionable(
///     child: Card(child: InkWell(onTap: abrir, child: ...)),
///   )
class Presionable extends StatefulWidget {
  const Presionable({super.key, required this.child, this.vibrar = true});

  final Widget child;
  final bool vibrar;

  @override
  State<Presionable> createState() => _PresionableState();
}

class _PresionableState extends State<Presionable> {
  bool _presionado = false;

  void _poner(bool valor) {
    if (_presionado != valor) setState(() => _presionado = valor);
  }

  @override
  Widget build(BuildContext context) {
    final sinAnimar = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _poner(true),
      onPointerUp: (_) {
        _poner(false);
        if (widget.vibrar) vibrarSuave();
      },
      onPointerCancel: (_) => _poner(false),
      child: AnimatedScale(
        scale: _presionado && !sinAnimar ? 0.97 : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
