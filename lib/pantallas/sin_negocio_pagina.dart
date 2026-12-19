import 'package:material_ui/material_ui.dart';

import '../widgets/marco_acceso.dart';

class SinNegocioPagina extends StatelessWidget {
  const SinNegocioPagina({
    super.key,
    required this.correo,
    required this.onSalir,
  });

  final String correo;
  final Future<void> Function() onSalir;

  @override
  Widget build(BuildContext context) {
    return MarcoAcceso(
      icono: Icons.storefront_outlined,
      titulo: 'Tu cuenta todavía no tiene un negocio',
      subtitulo: correo.isEmpty
          ? 'Pide a quien te invitó que te agregue a un negocio.'
          : 'Entraste como $correo. Pide a quien te invitó que te agregue a '
                'un negocio.',
      children: [
        OutlinedButton.icon(
          onPressed: onSalir,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
