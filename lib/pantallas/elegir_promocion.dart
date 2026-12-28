import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/promociones_repo.dart';

/// Diálogo para suscribir a un cliente a una promoción. Devuelve la promoción
/// elegida y si conserva sus [visitas] (true) o empieza desde 0 (false); null
/// si se cancela.
///
/// Ejemplo:
///   final res = await elegirPromocion(
///     context,
///     promociones: promos,
///     visitas: 1,
///   );
Future<(int, bool)?> elegirPromocion(
  BuildContext context, {
  required List<Promocion> promociones,
  required int visitas,
  String titulo = 'Elegir promoción',
  String textoCancelar = 'Cancelar',
}) {
  int? seleccion;
  var conservar = true;
  return showDialog<(int, bool)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(titulo),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (promociones.isEmpty)
                  const Text('No hay promociones. Créalas en Promociones.'),
                if (promociones.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: seleccion,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Promoción'),
                    hint: const Text('Elige una promoción'),
                    items: [
                      for (final p in promociones)
                        DropdownMenuItem<int>(
                          value: p.id,
                          child: Text(
                            '${p.nombre} · Después de ${p.visitasNecesarias} visitas: ${descripcionPremio(p)}',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                    ],
                    onChanged: (v) => setLocal(() => seleccion = v),
                  ),
                if (seleccion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(() {
                      final p = promociones.firstWhere(
                        (p) => p.id == seleccion,
                      );
                      return '${p.nombre}: después de ${p.visitasNecesarias} visitas, ${descripcionPremio(p)}';
                    }(), style: Theme.of(ctx).textTheme.bodySmall),
                  ),
                if (visitas > 0) ...[
                  const Divider(),
                  RadioGroup<bool>(
                    groupValue: conservar,
                    onChanged: (v) => setLocal(() => conservar = v ?? true),
                    child: Column(
                      children: [
                        RadioListTile<bool>(
                          value: true,
                          title: Text(
                            visitas == 1
                                ? 'Conservar su 1 visita'
                                : 'Conservar sus $visitas visitas',
                          ),
                        ),
                        const RadioListTile<bool>(
                          value: false,
                          title: Text('Empezar desde 0'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(textoCancelar),
          ),
          FilledButton(
            onPressed: seleccion == null
                ? null
                : () => Navigator.pop(ctx, (seleccion!, conservar)),
            child: const Text('Suscribir'),
          ),
        ],
      ),
    ),
  );
}
