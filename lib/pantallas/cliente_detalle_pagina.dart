import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/fidelidad_repo.dart';
import '../datos/promociones_repo.dart';
import '../datos/tablas.dart' show EstadoCita, EstadoCitaEtiqueta;
import '../logica/formato.dart';
import '../widgets/texto_servicios.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/guardado.dart';
import 'cita_detalle_pagina.dart';
import 'cita_formulario_pagina.dart';

// Ficha de un cliente: crear (si no se pasa cliente) o editar, con su historial de citas.
class ClienteDetallePagina extends StatefulWidget {
  const ClienteDetallePagina({super.key, required this.datos, this.cliente});

  final Datos datos;
  final Cliente? cliente;

  @override
  State<ClienteDetallePagina> createState() => _ClienteDetallePaginaState();
}

class _ClienteDetallePaginaState extends State<ClienteDetallePagina>
    with GuardadoEnCurso {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre = TextEditingController(
    text: widget.cliente?.nombre ?? '',
  );
  late final TextEditingController _telefono = TextEditingController(
    text: widget.cliente?.telefono ?? '',
  );
  late final TextEditingController _notas = TextEditingController(
    text: widget.cliente?.notas ?? '',
  );
  late DateTime? _cumpleanos = widget.cliente?.cumpleanos;

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    _notas.dispose();
    super.dispose();
  }

  String? _textoOpcional(String valor) {
    final t = valor.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _elegirCumpleanos() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _cumpleanos ?? DateTime(1990, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (elegida != null) setState(() => _cumpleanos = elegida);
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final nombre = _nombre.text.trim();
    final telefono = _textoOpcional(_telefono.text);
    final notas = _textoOpcional(_notas.text);

    var id = widget.cliente?.id ?? 0;
    final ok = await guardarSeguro(() async {
      if (widget.cliente == null) {
        id = await widget.datos.clientes.crearCliente(
          nombre: nombre,
          telefono: telefono,
          cumpleanos: _cumpleanos,
          notas: notas,
        );
      } else {
        await widget.datos.clientes.editarCliente(
          id,
          nombre: nombre,
          telefono: telefono,
          cumpleanos: _cumpleanos,
          notas: notas,
        );
      }
    });
    if (ok && mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final cliente = widget.cliente;
    final editando = cliente != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Ficha de cliente' : 'Nuevo cliente'),
      ),
      // Column dentro de un scroll (no ListView) para que todo se construya siempre.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editando) ...[
              Row(
                children: [
                  AvatarIniciales(nombre: cliente.nombre, tamano: 64),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      cliente.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _agendar,
                icon: const Icon(Icons.event),
                label: const Text('Agendar cita'),
              ),
              const SizedBox(height: 24),
            ],
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nombre,
                    onFieldSubmitted: alEnter(_guardar),
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Escribe el nombre'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _telefono,
                    onFieldSubmitted: alEnter(_guardar),
                    decoration: const InputDecoration(
                      labelText: 'Teléfono (opcional)',
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _elegirCumpleanos,
                    icon: const Icon(Icons.cake),
                    label: Text(
                      _cumpleanos == null
                          ? 'Agregar cumpleaños (opcional)'
                          : 'Cumpleaños: ${fechaCorta(_cumpleanos!)}',
                    ),
                  ),
                  if (_cumpleanos != null)
                    TextButton(
                      onPressed: () => setState(() => _cumpleanos = null),
                      child: const Text('Quitar cumpleaños'),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notas,
                    decoration: const InputDecoration(
                      labelText: 'Notas (opcional)',
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: guardando ? null : _guardar,
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
            if (editando) ...[
              const SizedBox(height: 32),
              _TarjetaFidelidad(datos: widget.datos, clienteId: cliente.id),
              const SizedBox(height: 24),
              _TarjetaPremios(datos: widget.datos, clienteId: cliente.id),
              const SizedBox(height: 24),
              StreamBuilder<List<CitaDetalle>>(
                stream: widget.datos.citas.verCitasDeCliente(cliente.id),
                builder: (context, snapshot) {
                  if (cargando(snapshot)) {
                    return const EsqueletoLista(filas: 3, avatar: false);
                  }
                  if (snapshot.hasError && !snapshot.hasData) {
                    return ErrorCarga(
                      error: snapshot.error!,
                      datos: widget.datos,
                      compacto: true,
                    );
                  }
                  final todas = snapshot.data ?? [];
                  final ahora = DateTime.now();
                  final proximas =
                      todas
                          .where((c) => !c.cita.inicio.isBefore(ahora))
                          .toList()
                        ..sort(
                          (a, b) => a.cita.inicio.compareTo(b.cita.inicio),
                        );
                  final anteriores =
                      todas.where((c) => c.cita.inicio.isBefore(ahora)).toList()
                        ..sort(
                          (a, b) => b.cita.inicio.compareTo(a.cita.inicio),
                        );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _seccion(
                        'Próximas',
                        proximas,
                        'Sin citas próximas.',
                        accion: TextButton(
                          onPressed: _agendar,
                          child: const Text('Agendar una'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _seccion(
                        'Anteriores',
                        anteriores,
                        'Sin citas anteriores.',
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _agendar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CitaFormularioPagina(
          datos: widget.datos,
          clienteInicial: widget.cliente,
        ),
      ),
    );
  }

  Widget _seccion(
    String titulo,
    List<CitaDetalle> citas,
    String vacio, {
    Widget? accion,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (citas.isEmpty)
          Row(
            children: [
              Flexible(
                child: Text(
                  vacio,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              ?accion,
            ],
          ),
        for (final c in citas) _filaCita(c),
      ],
    );
  }

  Widget _filaCita(CitaDetalle c) {
    final cancelada = c.cita.estado == EstadoCita.cancelada;
    return Padding(
      padding: const EdgeInsets.only(bottom: separacionFilas),
      child: FilaTarjeta(
        inicio: Icon(
          cancelada ? Icons.event_busy : Icons.event,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        titulo:
            '${fechaConDia(c.cita.inicio)}  ${hora(c.cita.inicio)}–${hora(c.cita.fin)}',
        subtituloWidget: TextoServicios(
          c.nombresServicios,
          maxLines: 2,
          sufijo: ' · ${c.cita.estado.etiqueta}',
        ),
        atenuado: cancelada,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                CitaDetallePagina(datos: widget.datos, citaId: c.cita.id),
          ),
        ),
      ),
    );
  }
}

Future<void> _intentar(BuildContext context, Future<void> Function() f) =>
    intentarGuardar(context, f);

// Tarjeta de fidelidad del cliente, con su promoción.
class _TarjetaFidelidad extends StatelessWidget {
  const _TarjetaFidelidad({required this.datos, required this.clienteId});

  final Datos datos;
  final int clienteId;

  Future<void> _reiniciar(BuildContext context) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Reiniciar el contador de visitas?'),
        content: const Text(
          'Las visitas vuelven a 0. El historial de citas no se borra.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (confirmado == true) {
      await _intentar(
        // ignore: use_build_context_synchronously
        context,
        () => datos.fidelidad.reiniciarContador(clienteId),
      );
    }
  }

  Future<void> _elegir(BuildContext context, ResumenFidelidad r) async {
    final actual = r.promocion;
    final todas = await intentarObtener(
      context,
      () => datos.promociones.leerPromociones(),
    );
    if (todas == null || !context.mounted) return;
    final promos = todas.where((p) => p.id != actual?.id).toList();
    int? seleccion;
    var conservar = true;
    final res = await showDialog<(int, bool)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Elegir promoción'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (promos.isEmpty)
                    const Text('No hay promociones. Créalas en Promociones.'),
                  if (promos.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: seleccion,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Promoción'),
                      hint: const Text('Elige una promoción'),
                      items: [
                        for (final p in promos)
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
                        final p = promos.firstWhere((p) => p.id == seleccion);
                        return '${p.nombre}: después de ${p.visitasNecesarias} visitas, ${descripcionPremio(p)}';
                      }(), style: Theme.of(ctx).textTheme.bodySmall),
                    ),
                  if (r.visitas > 0) ...[
                    const Divider(),
                    RadioGroup<bool>(
                      groupValue: conservar,
                      onChanged: (v) => setLocal(() => conservar = v ?? true),
                      child: Column(
                        children: [
                          RadioListTile<bool>(
                            value: true,
                            title: Text('Conservar sus ${r.visitas} visitas'),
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
              child: const Text('Cancelar'),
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
    if (res == null || !context.mounted) return;
    await _intentar(
      context,
      () => datos.fidelidad.suscribir(
        clienteId,
        res.$1,
        conservarVisitas: res.$2,
      ),
    );
  }

  Future<void> _desuscribir(BuildContext context, Promocion p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Desuscribir de ${p.nombre}?'),
        content: const Text('Sus visitas se siguen contando.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desuscribir'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _intentar(context, () => datos.fidelidad.desuscribir(clienteId));
    }
  }

  Widget _contenido(BuildContext context, ResumenFidelidad r) {
    final favoritos = r.favoritos.isEmpty
        ? 'Todavía no hay'
        : r.favoritos
              .map((f) => '${f.servicio.nombre} (${f.veces})')
              .join(', ');
    final promo = r.promocion;
    final meta = r.meta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fidelidad', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          r.visitas == 1 ? '1 visita' : '${r.visitas} visitas',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          r.ultimaVisita == null
              ? 'Última visita: todavía no tiene'
              : 'Última visita: ${fechaConDia(r.ultimaVisita!)}',
        ),
        Text('Servicios favoritos: $favoritos'),
        Text(
          r.contandoDesde == null
              ? 'Contando desde: el inicio'
              : 'Contando desde: ${fechaCorta(r.contandoDesde!)}',
        ),
        const SizedBox(height: 12),
        if (promo != null) ...[
          Text('Promoción: ${promo.nombre} · ${descripcionPremio(promo)}'),
          if (meta != null) ...[
            Text('Lleva ${r.visitas} de $meta · Le faltan ${r.faltan ?? 0}'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (r.visitas / meta).clamp(0.0, 1.0).toDouble(),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              OutlinedButton(
                onPressed: () => _elegir(context, r),
                child: const Text('Cambiar promoción'),
              ),
              OutlinedButton(
                onPressed: () => _desuscribir(context, promo),
                child: const Text('Desuscribir'),
              ),
            ],
          ),
        ] else ...[
          const Text('Sin promoción'),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _elegir(context, r),
            child: const Text('Suscribir a promoción'),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: r.visitas == 0 ? null : () => _reiniciar(context),
          child: const Text('Reiniciar contador'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<ResumenFidelidad>(
          stream: datos.fidelidad.verFidelidad(clienteId),
          builder: (context, snapshot) {
            final r = snapshot.data;
            if (snapshot.hasError && r == null) {
              return ErrorCarga(
                error: snapshot.error!,
                datos: datos,
                compacto: true,
              );
            }
            if (r == null) return const EsqueletoTarjeta(alto: 80);
            return _contenido(context, r);
          },
        ),
      ),
    );
  }
}

// Premios ganados por el cliente, con opción de marcarlos como reclamados.
class _TarjetaPremios extends StatelessWidget {
  const _TarjetaPremios({required this.datos, required this.clienteId});

  final Datos datos;
  final int clienteId;

  Future<void> _reclamar(BuildContext context, Premio premio) async {
    final citas = await intentarObtener(
      context,
      () => datos.fidelidad.citasParaReclamar(clienteId),
    );
    if (citas == null || !context.mounted) return;
    final citaId = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿En qué cita lo usó?'),
        content: SizedBox(
          width: 420,
          child: citas.isEmpty
              ? const Text('No hay citas completadas disponibles.')
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in citas)
                        ListTile(
                          title: Text(
                            '${fechaConDia(c.inicio)}  ${hora(c.inicio)}',
                          ),
                          onTap: () => Navigator.pop(ctx, c.id),
                        ),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (citaId == null || !context.mounted) return;
    await _intentar(
      context,
      () => datos.fidelidad.reclamarPremio(premio.id, citaId),
    );
  }

  // Ancho de la tarjeta desde el que chip y botón van a la derecha del texto.
  static const _anchoAmplio = 520.0;

  Widget _fila(BuildContext context, Premio p, Map<int, Promocion> promos) {
    final promo = promos[p.promocionId];
    final pendiente = p.reclamadoEl == null;
    final titulo = Text(promo == null ? 'Premio' : descripcionPremio(promo));
    final subtitulo = Text('Ganado el ${fechaCorta(p.ganadoEl)}');
    final acciones = <Widget>[
      Chip(
        label: Text(
          pendiente
              ? 'Pendiente'
              : 'Reclamado el ${fechaCorta(p.reclamadoEl!)}',
        ),
        backgroundColor: pendiente
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
      ),
      if (pendiente)
        OutlinedButton(
          onPressed: () => _reclamar(context, p),
          child: const Text('Marcar como reclamado'),
        ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= _anchoAmplio) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: titulo,
            subtitle: subtitulo,
            trailing: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: acciones,
            ),
          );
        }
        // Angosto: texto a todo el ancho y las acciones debajo.
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.bodyLarge,
                child: titulo,
              ),
              DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                child: subtitulo,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: acciones,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<List<Promocion>>(
          stream: datos.promociones.verPromociones(soloActivas: false),
          builder: (context, snapPromos) {
            final promos = {
              for (final p in snapPromos.data ?? <Promocion>[]) p.id: p,
            };
            return StreamBuilder<List<Premio>>(
              stream: datos.fidelidad.verPremios(clienteId),
              builder: (context, snap) {
                final fallo = (snap.hasError && !snap.hasData)
                    ? snap.error
                    : (snapPromos.hasError && !snapPromos.hasData)
                    ? snapPromos.error
                    : null;
                if (fallo != null) {
                  return ErrorCarga(error: fallo, datos: datos, compacto: true);
                }
                if (cargando(snap) || cargando(snapPromos)) {
                  return const EsqueletoTarjeta(alto: 80);
                }
                final premios = snap.data ?? [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Premios',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    if (premios.isEmpty)
                      const Text('Todavía no ha ganado premios.'),
                    for (final p in premios) _fila(context, p, promos),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
