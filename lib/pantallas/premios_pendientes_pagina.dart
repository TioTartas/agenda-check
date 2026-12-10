import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/promociones_repo.dart';
import '../logica/formato.dart';
import '../logica/texto.dart';
import '../widgets/icono_redondeado.dart';
import 'clienta_detalle_pagina.dart';

// Clientas con premios por entregar, las que más esperan primero.
class PremiosPendientesPagina extends StatelessWidget {
  const PremiosPendientesPagina({super.key, required this.bd, this.reloj});

  final BaseDeDatos bd;
  // Reloj para "hace N días"; por defecto la hora real.
  final DateTime Function()? reloj;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Premios por entregar')),
      body: StreamBuilder<List<PremiosDeClienta>>(
        stream: verPremiosPendientes(bd),
        builder: (context, snap) {
          final lista = snap.data;
          if (lista == null) return const SizedBox.shrink();
          if (lista.isEmpty) return const _Vacio();
          final ahora = (reloj ?? DateTime.now)();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: lista.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _Fila(
              datos: lista[i],
              ahora: ahora,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ClientaDetallePagina(bd: bd, clienta: lista[i].clienta),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconoRedondeado(
              icono: Icons.card_giftcard,
              tamano: 64,
              suave: true,
            ),
            const SizedBox(height: 16),
            Text(
              'No hay premios por entregar',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Cuando una clienta gane un premio aparecerá aquí.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.datos, required this.ahora, required this.onTap});

  final PremiosDeClienta datos;
  final DateTime ahora;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final nombre = datos.clienta.nombre;
    final gano = haceDias(datos.ganadoDesde, ahora);
    final cuando = gano == 'Hoy'
        ? 'Lo ganó hoy'
        : gano == 'Ayer'
        ? 'Lo ganó ayer'
        : 'Lo ganó ${gano.toLowerCase()}';
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: e.primaryContainer,
                child: Text(
                  iniciales(nombre),
                  style: tema.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: e.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(datos.descripcion, style: tema.textTheme.bodyMedium),
                    Text(
                      cuando,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: e.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (datos.pendientes > 1) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: e.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${datos.pendientes} premios',
                    style: tema.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: e.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
