import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/promociones_repo.dart';
import '../logica/formato.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/fila_animada.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_tarjeta.dart';
import 'cliente_detalle_pagina.dart';

// Clientes con premios por entregar, los que más esperan primero.
class PremiosPendientesPagina extends StatefulWidget {
  const PremiosPendientesPagina({super.key, required this.datos, this.reloj});

  final Datos datos;
  // Reloj para "hace N días"; por defecto la hora real.
  final DateTime Function()? reloj;

  @override
  State<PremiosPendientesPagina> createState() =>
      _PremiosPendientesPaginaState();
}

class _PremiosPendientesPaginaState extends State<PremiosPendientesPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final reloj = widget.reloj;
    return Scaffold(
      appBar: AppBar(title: const Text('Premios por entregar')),
      body: StreamBuilder<List<PremiosDeCliente>>(
        stream: datos.fidelidad.verPremiosPendientes(),
        builder: (context, snap) {
          if (cargando(snap)) return const EsqueletoLista();
          if (snap.hasError && !snap.hasData) {
            return ErrorCarga(error: snap.error!, datos: datos);
          }
          final lista = snap.data;
          if (lista == null) return const SizedBox.shrink();
          _animar.addAll(_vistos.registrar(lista.map((p) => p.cliente.id)));
          if (lista.isEmpty) {
            return const EstadoVacio(
              icono: Icons.card_giftcard,
              titulo: 'No hay premios por entregar',
              texto: 'Cuando un cliente gane un premio aparecerá aquí.',
            );
          }
          final ahora = (reloj ?? DateTime.now)();
          return ListView.separated(
            padding: rellenoLista(conBotonFlotante: false),
            itemCount: lista.length,
            separatorBuilder: (_, _) => const SizedBox(height: separacionFilas),
            itemBuilder: (context, i) => FilaAnimada(
              key: ValueKey(lista[i].cliente.id),
              animarEntrada: _animar.contains(lista[i].cliente.id),
              child: _Fila(
                datos: lista[i],
                ahora: ahora,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClienteDetallePagina(
                      datos: datos,
                      cliente: lista[i].cliente,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.datos, required this.ahora, required this.onTap});

  final PremiosDeCliente datos;
  final DateTime ahora;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final nombre = datos.cliente.nombre;
    final gano = haceDias(datos.ganadoDesde, ahora);
    final cuando = gano == 'Hoy'
        ? 'Lo ganó hoy'
        : gano == 'Ayer'
        ? 'Lo ganó ayer'
        : 'Lo ganó ${gano.toLowerCase()}';
    return FilaTarjeta(
      inicio: AvatarIniciales(nombre: nombre, tamano: 48),
      titulo: nombre,
      subtitulo: '${datos.descripcion}\n$cuando',
      fin: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (datos.pendientes > 1) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
            const SizedBox(width: 4),
          ],
          Icon(Icons.chevron_right, color: e.onSurfaceVariant),
        ],
      ),
      onTap: onTap,
    );
  }
}
