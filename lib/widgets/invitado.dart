import 'package:material_ui/material_ui.dart';

import '../logica/tema.dart';

/// Círculo ámbar con un ícono de persona: es el avatar de un invitado (cita
/// sin cliente registrado). Misma forma que `AvatarIniciales`.
///
/// Ejemplo: `AvatarInvitado(tamano: 48)`
class AvatarInvitado extends StatelessWidget {
  const AvatarInvitado({super.key, this.tamano = 36});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    // El lector de pantalla dice "invitado" aunque la etiqueta no quepa.
    return Semantics(
      label: 'invitado',
      child: Container(
        width: tamano,
        height: tamano,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fondoInvitado(b),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.person_outline,
          size: tamano * 0.55,
          color: tintaInvitado(b),
        ),
      ),
    );
  }
}

/// Píldora "Invitado" para marcar las citas sin cliente registrado.
class EtiquetaInvitado extends StatelessWidget {
  const EtiquetaInvitado({super.key});

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: fondoInvitado(b),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Invitado',
        style: TextStyle(
          color: tintaInvitado(b),
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
