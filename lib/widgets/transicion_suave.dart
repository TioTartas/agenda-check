import 'package:material_ui/material_ui.dart';

/// Transición de página global: la página entrante aparece con un fundido
/// (0 a 1) y un deslizamiento vertical corto (de 4% de alto a 0), con
/// `Curves.easeOutCubic`. La de abajo se queda quieta al salir.
///
/// Solo usa opacidad y traslación (barato para tabletas de 32 bits). Al
/// reemplazar la transición de Material se pierde el "atrás predictivo" de
/// Android; es una decisión aceptada.
class TransicionSuave extends PageTransitionsBuilder {
  const TransicionSuave();

  static final _desplazamiento = Tween<Offset>(
    begin: const Offset(0, 0.04),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final _opacidad = Tween<double>(
    begin: 0,
    end: 1,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(_opacidad),
      child: SlideTransition(
        position: animation.drive(_desplazamiento),
        child: child,
      ),
    );
  }
}
