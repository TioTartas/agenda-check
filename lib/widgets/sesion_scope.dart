import 'package:material_ui/material_ui.dart';

import '../datos/sesion.dart';

// Guarda el servicio de sesión y el negocio activo. Se crea en main() y se
// pone sobre el MaterialApp (con [SesionScope]) para que lo vean todas las
// rutas, también las que se abren con Navigator.push.
class ControlSesion extends ChangeNotifier {
  ControlSesion(this.servicio);

  final ServicioSesion servicio;

  NegocioActivo? _negocio;
  NegocioActivo? get negocio => _negocio;

  void fijarNegocio(NegocioActivo? n) {
    if (n == _negocio) return;
    _negocio = n;
    notifyListeners();
  }
}

class SesionScope extends InheritedNotifier<ControlSesion> {
  const SesionScope({
    super.key,
    required ControlSesion control,
    required super.child,
  }) : super(notifier: control);

  // Null si la app corre sin cuenta (por ejemplo, en pruebas sin sesión).
  static ControlSesion? maybeDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SesionScope>()?.notifier;
}
