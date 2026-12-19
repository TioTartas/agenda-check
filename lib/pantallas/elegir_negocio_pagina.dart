import 'package:material_ui/material_ui.dart';

import '../datos/sesion.dart';
import '../widgets/marco_acceso.dart';

// Para cuentas que son miembro de varios negocios.
class ElegirNegocioPagina extends StatelessWidget {
  const ElegirNegocioPagina({
    super.key,
    required this.negocios,
    required this.onElegir,
    required this.onSalir,
    this.ultimoId,
  });

  final List<NegocioActivo> negocios;
  final int? ultimoId;
  final ValueChanged<NegocioActivo> onElegir;
  final Future<void> Function() onSalir;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return MarcoAcceso(
      icono: Icons.storefront_outlined,
      titulo: 'Elige un negocio',
      subtitulo: 'Tu cuenta pertenece a más de un negocio.',
      children: [
        for (final n in negocios)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: n.id == ultimoId ? e.primary : e.outlineVariant,
                ),
              ),
              title: Text(n.nombre),
              subtitle: Text(
                n.id == ultimoId
                    ? 'Último que usaste'
                    : (n.esDueno ? 'Dueño' : 'Empleado'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onElegir(n),
            ),
          ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onSalir,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
