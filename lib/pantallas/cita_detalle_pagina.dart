import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/fidelidad_repo.dart';
import '../datos/promociones_repo.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';
import '../logica/texto.dart';
import '../widgets/celebracion.dart';
import '../widgets/esqueleto.dart';
import '../widgets/mensajes.dart';
import '../widgets/palomita_animada.dart';
import '../widgets/presionable.dart';
import 'cita_formulario_pagina.dart';

// Detalle de una cita con acciones (reprogramar, cancelar, marcar estado).
class CitaDetallePagina extends StatelessWidget {
  const CitaDetallePagina({
    super.key,
    required this.bd,
    required this.citaId,
    this.inicial,
  });

  final BaseDeDatos bd;
  final int citaId;
  // Detalle ya cargado (viene del calendario) para pintar el primer frame.
  final CitaDetalle? inicial;

  Future<void> _accion(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } on ArgumentError catch (e) {
      if (!context.mounted) return;
      mostrarMensaje(context, '${e.message}');
    }
  }

  Future<void> _cancelar(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cancelar la cita?'),
        content: const Text('Quedará en el historial como cancelada.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmar == true && context.mounted) {
      await _accion(context, () => cancelarCita(bd, citaId));
    }
  }

  Future<void> _marcar(
    BuildContext context,
    CitaDetalle d,
    EstadoCita estado,
  ) async {
    if (d.cita.estado == estado) return;
    final completada = estado == EstadoCita.completada;
    var pendientes = 0;
    if (completada) {
      final resumen = await verFidelidad(bd, d.clienta.id).first;
      pendientes = resumen.premiosPendientes;
      if (!context.mounted) return;
    }
    var usarPremio = false;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(
            completada
                ? '¿Marcar la cita como completada?'
                : '¿Marcar que la clienta no asistió?',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${d.clienta.nombre} · ${d.servicio.nombre} · ${hora(d.cita.inicio)}',
              ),
              if (pendientes > 0)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: usarPremio,
                  onChanged: (v) => setLocal(() => usarPremio = v ?? false),
                  title: const Text('Usó un premio en esta cita'),
                  subtitle: Text(
                    pendientes == 1
                        ? 'Tiene 1 premio pendiente. Esta cita no contará como visita.'
                        : 'Tiene $pendientes premios pendientes. Esta cita no contará como visita.',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(completada ? 'Sí, completada' : 'Sí, no asistió'),
            ),
          ],
        ),
      ),
    );
    if (confirmar != true || !context.mounted) return;
    var ok = false;
    Premio? ganado;
    Promocion? usado;
    await _accion(context, () async {
      if (usarPremio) {
        // Se reclama el pendiente más antiguo (el último de la lista).
        final pend = (await verPremios(
          bd,
          d.clienta.id,
        ).first).where((p) => p.reclamadoEl == null).toList();
        if (pend.isNotEmpty) {
          final promos = await verPromociones(bd, soloActivas: false).first;
          for (final pr in promos) {
            if (pr.id == pend.last.promocionId) usado = pr;
          }
        }
      }
      ganado = await marcarEstado(bd, citaId, estado, usarPremio: usarPremio);
      ok = true;
    });
    if (!ok || !context.mounted) return;
    if (completada) {
      vibrarSuave();
      final premio = ganado;
      if (premio != null) {
        // Premio ganado: solo la celebración (sin segundo diálogo).
        Promocion? promo;
        final promos = await verPromociones(bd, soloActivas: false).first;
        for (final pr in promos) {
          if (pr.id == premio.promocionId) promo = pr;
        }
        if (!context.mounted) return;
        await mostrarCelebracion(
          context,
          titulo: '¡${d.clienta.nombre} ganó un premio!',
          detalle: promo == null
              ? 'Queda guardado como premio pendiente.'
              : '${descripcionPremio(promo)}\nQueda guardado como premio pendiente.',
        );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Se completó la cita'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: PalomitaAnimada(tamano: 56)),
              const SizedBox(height: 12),
              Text('${d.clienta.nombre} · ${d.servicio.nombre}'),
              const SizedBox(height: 16),
              _ResumenFidelidadCita(
                bd: bd,
                clientaId: d.clienta.id,
                premioUsado: usado,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ),
      );
    } else {
      mostrarMensaje(context, 'Cita marcada como no asistió.');
    }
  }

  Widget _fila(IconData icono, String titulo, String valor) {
    return ListTile(
      leading: Icon(icono),
      title: Text(titulo),
      subtitle: Text(valor),
    );
  }

  Widget _encabezado(BuildContext context, CitaDetalle d) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final c = d.cita;
    return Row(
      children: [
        Hero(
          tag: 'cita-${c.id}',
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: e.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Text(
                iniciales(d.clienta.nombre),
                style: TextStyle(
                  color: e.onPrimaryContainer,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.clienta.nombre, style: tema.textTheme.titleLarge),
              Text(
                '${hora(c.inicio)} – ${hora(c.fin)} · ${d.servicio.nombre}',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: e.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cita')),
      body: StreamBuilder<CitaDetalle?>(
        stream: verCita(bd, citaId),
        initialData: inicial,
        builder: (context, snapshot) {
          if (cargando(snapshot)) {
            return const EsqueletoLista(filas: 4);
          }
          final d = snapshot.data;
          if (d == null) {
            return const Center(child: Text('La cita ya no existe.'));
          }
          final c = d.cita;
          final empezo = !c.inicio.isAfter(DateTime.now());
          final precio = d.servicio.precio;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _encabezado(context, d),
                  const SizedBox(height: 8),
                  _fila(
                    Icons.person,
                    'Clienta',
                    d.clienta.telefono == null
                        ? d.clienta.nombre
                        : '${d.clienta.nombre} · ${d.clienta.telefono}',
                  ),
                  _fila(
                    Icons.spa,
                    'Servicio',
                    precio == null
                        ? d.servicio.nombre
                        : '${d.servicio.nombre} · \$${precio.toStringAsFixed(2)}',
                  ),
                  _fila(Icons.event, 'Fecha', fechaLarga(c.inicio)),
                  _fila(
                    Icons.schedule,
                    'Hora',
                    '${hora(c.inicio)} – ${hora(c.fin)}',
                  ),
                  _fila(Icons.flag, 'Estado', c.estado.etiqueta),
                  if (c.notas != null && c.notas!.isNotEmpty)
                    _fila(Icons.notes, 'Notas', c.notas!),
                  const SizedBox(height: 16),
                  if (c.estado == EstadoCita.programada)
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          icon: const Icon(Icons.edit_calendar),
                          label: const Text('Reprogramar'),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  CitaFormularioPagina(bd: bd, reprogramar: d),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Cancelar cita'),
                          onPressed: () => _cancelar(context),
                        ),
                      ],
                    ),
                  if (c.estado != EstadoCita.cancelada) ...[
                    const SizedBox(height: 16),
                    if (empezo)
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final e in [
                            EstadoCita.completada,
                            EstadoCita.noAsistio,
                          ])
                            c.estado == e
                                ? FilledButton(
                                    onPressed: null,
                                    child: Text(e.etiqueta),
                                  )
                                : OutlinedButton(
                                    onPressed: () => _marcar(context, d, e),
                                    child: Text(
                                      e == EstadoCita.completada
                                          ? 'Completada'
                                          : 'No asistió',
                                    ),
                                  ),
                        ],
                      )
                    else
                      Text(
                        'Podrás marcarla como completada o no asistió cuando empiece.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Sección "Programa de fidelidad" de la ventana de cita completada. Lee el
// resumen al construirse, es decir, después de marcar, e incluye esta cita.
class _ResumenFidelidadCita extends StatelessWidget {
  const _ResumenFidelidadCita({
    required this.bd,
    required this.clientaId,
    this.premioUsado,
  });

  final BaseDeDatos bd;
  final int clientaId;
  final Promocion? premioUsado;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Programa de fidelidad',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        FutureBuilder<ResumenFidelidad>(
          future: verFidelidad(bd, clientaId).first,
          builder: (context, snapshot) {
            final r = snapshot.data;
            if (r == null) return const Text('...');
            final promo = r.promocion;
            final meta = r.meta;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (premioUsado != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Se usó el premio: ${descripcionPremio(premioUsado!)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                if (promo != null && meta != null) ...[
                  Text('Promoción: ${promo.nombre}'),
                  Text(
                    'Lleva ${r.visitas} de $meta · Le faltan ${r.faltan ?? 0}',
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: (r.visitas / meta).clamp(0.0, 1.0).toDouble(),
                  ),
                ] else
                  Text(
                    r.visitas == 1
                        ? 'Lleva 1 visita'
                        : 'Lleva ${r.visitas} visitas',
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
