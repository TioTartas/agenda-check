import 'dart:io' show File;

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/adjuntos_almacen.dart';
import '../datos/adjuntos_repo.dart';
import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/fidelidad_repo.dart';
import '../datos/promociones_repo.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';
import '../logica/texto.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/celebracion.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/guardado.dart';
import '../widgets/imagenes_cita.dart';
import '../widgets/mensajes.dart';
import '../widgets/palomita_animada.dart';
import '../widgets/presionable.dart';
import 'cita_formulario_pagina.dart';
import 'visor_imagenes_pagina.dart';

// Detalle de una cita con acciones (reprogramar, cancelar, marcar estado).
class CitaDetallePagina extends StatelessWidget {
  const CitaDetallePagina({
    super.key,
    required this.datos,
    required this.citaId,
    this.inicial,
    this.elegirImagenes = elegirImagenesDeGaleria,
  });

  final Datos datos;
  final int citaId;
  // Detalle ya cargado (viene del calendario) para pintar el primer frame.
  final CitaDetalle? inicial;
  // Abre la galería (se inyecta en pruebas).
  final ElegirImagenes elegirImagenes;

  Future<void> _accion(BuildContext context, Future<void> Function() f) =>
      intentarGuardar(context, f);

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
      await _accion(context, () => datos.citas.cancelarCita(citaId));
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
      try {
        final resumen = await datos.fidelidad.leerFidelidad(d.cliente.id);
        pendientes = resumen.premiosPendientes;
      } catch (e) {
        if (context.mounted) {
          mostrarMensaje(
            context,
            textoErrorGuardado(
              e,
              generico: 'No se pudo consultar la fidelidad del cliente.',
            ),
            error: true,
          );
        }
        return;
      }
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
                : '¿Marcar que el cliente no asistió?',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${d.cliente.nombre} · ${textoServicios(d.nombresServicios)} · ${hora(d.cita.inicio)}',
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
        final pend = (await datos.fidelidad.leerPremios(d.cliente.id))
            .where((p) => p.reclamadoEl == null)
            .toList();
        if (pend.isNotEmpty) {
          final promos = await datos.promociones.leerPromociones(
            soloActivas: false,
          );
          for (final pr in promos) {
            if (pr.id == pend.last.promocionId) usado = pr;
          }
        }
      }
      ganado = await datos.citas.marcarEstado(
        citaId,
        estado,
        usarPremio: usarPremio,
      );
      ok = true;
    });
    if (!ok || !context.mounted) return;
    if (completada) {
      vibrarSuave();
      final premio = ganado;
      if (premio != null) {
        // Premio ganado: solo la celebración (sin segundo diálogo).
        Promocion? promo;
        try {
          final promos = await datos.promociones.leerPromociones(
            soloActivas: false,
          );
          for (final pr in promos) {
            if (pr.id == premio.promocionId) promo = pr;
          }
        } catch (_) {
          // El premio ya se registró: sin el detalle, el aviso sigue siendo cierto.
        }
        if (!context.mounted) return;
        await mostrarCelebracion(
          context,
          titulo: '¡${d.cliente.nombre} ganó un premio!',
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
              Text(
                '${d.cliente.nombre} · ${textoServicios(d.nombresServicios)}',
              ),
              const SizedBox(height: 16),
              _ResumenFidelidadCita(
                datos: datos,
                clienteId: d.cliente.id,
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

  Widget _fila(
    IconData icono,
    String titulo,
    String valor, {
    List<String>? lineas,
  }) {
    return ListTile(
      leading: Icon(icono),
      title: Text(titulo),
      subtitle: lineas == null
          ? Text(valor)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final l in lineas) Text(l)],
            ),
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
            child: AvatarIniciales(nombre: d.cliente.nombre, tamano: 60),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.cliente.nombre, style: tema.textTheme.titleLarge),
              Text(
                '${hora(c.inicio)} – ${hora(c.fin)} · ${textoServicios(d.nombresServicios)}',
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
        stream: datos.citas.verCita(citaId),
        initialData: inicial,
        builder: (context, snapshot) {
          if (cargando(snapshot)) {
            return const EsqueletoLista(filas: 4);
          }
          if (snapshot.hasError && !snapshot.hasData) {
            return ErrorCarga(error: snapshot.error!, datos: datos);
          }
          final d = snapshot.data;
          if (d == null) {
            return const Center(child: Text('La cita ya no existe.'));
          }
          final c = d.cita;
          final empezo = !c.inicio.isAfter(DateTime.now());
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
                    'Cliente',
                    d.cliente.telefono == null
                        ? d.cliente.nombre
                        : '${d.cliente.nombre} · ${d.cliente.telefono}',
                  ),
                  _fila(
                    Icons.design_services,
                    d.servicios.length == 1 ? 'Servicio' : 'Servicios',
                    '',
                    lineas: [
                      for (final s in d.servicios)
                        '${s.nombre} · ${s.duracionMinutos} min',
                    ],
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
                  const SizedBox(height: 8),
                  // En web se activa en la fase W2.
                  if (!kIsWeb)
                    _SeccionImagenes(
                      adjuntos: datos.adjuntos,
                      citaId: citaId,
                      elegirImagenes: elegirImagenes,
                      avisoBorrado: c.estado == EstadoCita.programada
                          ? null
                          : fechaBorradoImagenes(c.fin),
                    ),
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
                              builder: (_) => CitaFormularioPagina(
                                datos: datos,
                                reprogramar: d,
                              ),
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
class _ResumenFidelidadCita extends StatefulWidget {
  const _ResumenFidelidadCita({
    required this.datos,
    required this.clienteId,
    this.premioUsado,
  });

  final Datos datos;
  final int clienteId;
  final Promocion? premioUsado;

  @override
  State<_ResumenFidelidadCita> createState() => _ResumenFidelidadCitaState();
}

class _ResumenFidelidadCitaState extends State<_ResumenFidelidadCita> {
  late Future<ResumenFidelidad> _futuro = _leer();

  Future<ResumenFidelidad> _leer() =>
      widget.datos.fidelidad.leerFidelidad(widget.clienteId);

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final premioUsado = widget.premioUsado;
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
          future: _futuro,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorCarga(
                error: snapshot.error!,
                datos: datos,
                compacto: true,
                alReintentar: () => setState(() => _futuro = _leer()),
              );
            }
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
                      'Se usó el premio: ${descripcionPremio(premioUsado)}',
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

// Sección "Imágenes (n/5)" del detalle: miniaturas, agregar y (desde el
// visor) quitar. Se ve en cualquier estado de la cita.
class _SeccionImagenes extends StatefulWidget {
  const _SeccionImagenes({
    required this.adjuntos,
    required this.citaId,
    required this.elegirImagenes,
    this.avisoBorrado,
  });

  final DatosAdjuntos adjuntos;
  final int citaId;
  final ElegirImagenes elegirImagenes;
  // Fecha en que se borrarán las imágenes; null si la cita sigue programada.
  final DateTime? avisoBorrado;

  @override
  State<_SeccionImagenes> createState() => _SeccionImagenesState();
}

class _SeccionImagenesState extends State<_SeccionImagenes> {
  DatosAdjuntos get adjuntos => widget.adjuntos;
  DateTime? get avisoBorrado => widget.avisoBorrado;

  // En la nube guardar tarda: mientras tanto no se puede agregar otra vez.
  bool _guardando = false;

  Future<void> _agregar(int actuales) async {
    if (_guardando) return;
    try {
      final rutas = await widget.elegirImagenes(maxAdjuntosPorCita - actuales);
      if (rutas.isEmpty || !mounted) return;
      setState(() => _guardando = true);
      await adjuntos.agregarAdjuntos(widget.citaId, rutas);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      mostrarMensaje(context, '${e.message}', error: true);
    } on PlatformException {
      if (!mounted) return;
      mostrarMensaje(context, 'No se pudo abrir la galería.', error: true);
    } catch (_) {
      if (!mounted) return;
      mostrarMensaje(
        context,
        'No se pudieron guardar las imágenes.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CitaAdjunto>>(
      stream: adjuntos.verAdjuntos(widget.citaId),
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('No se pudieron cargar las imágenes.'),
          );
        }
        final lista = snapshot.data ?? const <CitaAdjunto>[];
        final archivos = [for (final a in lista) adjuntos.archivo(a)];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _imagenes(lista, archivos, cargada: snapshot.hasData),
              if (avisoBorrado != null && lista.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    avisoBorrado!.isBefore(DateTime.now())
                        ? 'Estas imágenes se borrarán pronto'
                        : 'Estas imágenes se borrarán el ${fechaCorta(avisoBorrado!)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _imagenes(
    List<CitaAdjunto> lista,
    List<File> archivos, {
    required bool cargada,
  }) {
    Future<void> descargar(File archivo) async {
      for (final a in lista) {
        if (adjuntos.archivo(a).path == archivo.path) {
          return adjuntos.descargar(a);
        }
      }
    }

    return ImagenesCita(
      archivos: archivos,
      descargar: descargar,
      guardando: _guardando,
      // Sin la lista no se sabe cuántas caben.
      onAgregar: cargada ? () => _agregar(lista.length) : null,
      onAbrir: (i) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VisorImagenesPagina(
            archivos: archivos,
            inicial: i,
            descargar: descargar,
            onQuitar: (archivo) async {
              final fila = lista.where(
                (a) => adjuntos.archivo(a).path == archivo.path,
              );
              if (fila.isNotEmpty) {
                await adjuntos.quitarAdjunto(fila.first.id);
              }
            },
          ),
        ),
      ),
    );
  }
}
