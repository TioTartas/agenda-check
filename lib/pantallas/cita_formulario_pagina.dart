import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/adjuntos_almacen.dart';
import '../datos/adjuntos_repo.dart';
import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/errores_datos.dart';
import '../datos/formato_imagen.dart';
import '../logica/formato.dart';
import '../logica/tema.dart';
import '../logica/texto.dart';
import '../servicios/navegador.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/buscador_pildora.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/imagen_adjunta.dart';
import '../widgets/imagenes_cita.dart';
import '../widgets/invitado.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';
import 'cliente_detalle_pagina.dart';
import 'visor_imagenes_pagina.dart';

enum _Paso { cliente, servicio, dia, hora }

// Formulario por pasos para crear una cita (cliente, servicio, día, hora) o
// reprogramar una existente (día, hora).
class CitaFormularioPagina extends StatefulWidget {
  const CitaFormularioPagina({
    super.key,
    required this.datos,
    this.fechaInicial,
    this.reprogramar,
    this.horaInicial,
    this.clienteInicial,
    this.elegirImagenes = elegirImagenesDeGaleria,
  });

  final Datos datos;
  final DateTime? fechaInicial;
  final CitaDetalle? reprogramar;
  // Hora sugerida (solo se usan hora y minuto; el día es [fechaInicial]).
  // Al cargar las horas libres del servicio elegido se marca sola si cabe;
  // si no cabe se avisa. Se ignora al reprogramar.
  final DateTime? horaInicial;
  // Cliente ya elegido: se empieza en el paso de servicio. Se ignora al
  // reprogramar.
  final Cliente? clienteInicial;
  // Abre la galería (se inyecta en pruebas).
  final ElegirImagenes elegirImagenes;

  @override
  State<CitaFormularioPagina> createState() => _CitaFormularioPaginaState();
}

class _CitaFormularioPaginaState extends State<CitaFormularioPagina> {
  late Future<List<Servicio>> _servicios = widget.datos.servicios
      .leerServiciosActivos();
  late Future<List<Cliente>> _clientes = _cargarClientes();
  final _notas = TextEditingController();
  // Imágenes elegidas (aún no están en el almacén).
  final List<FuenteImagen> _imagenes = [];
  final _busqueda = TextEditingController();
  late final DateTime _hoy = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  late DateTime _fecha;
  late bool _diaElegido;
  Cliente? _cliente;
  // Cita de invitado: sin cliente, con un nombre temporal.
  bool _modoInvitado = false;
  final _nombreInvitado = TextEditingController();
  // Servicios marcados, en el orden en que se marcaron.
  final List<Servicio> _seleccion = [];
  DateTime? _horaElegida;
  Future<({bool abierto, List<DateTime> horas})>? _horas;
  bool _guardando = false;
  bool _eligioAMano = false;
  String? _aviso;
  int _generacion = 0;
  int _paso = 0;
  int _direccion = 1;

  bool get _reprogramando => widget.reprogramar != null;

  // Si la cita lleva más de un servicio (marcados, o los de la cita a mover).
  bool get _variosServicios => _reprogramando
      ? widget.reprogramar!.servicios.length > 1
      : _seleccion.length > 1;

  List<_Paso> get _pasos => _reprogramando
      ? const [_Paso.dia, _Paso.hora]
      : const [_Paso.cliente, _Paso.servicio, _Paso.dia, _Paso.hora];

  static const _nombres = {
    _Paso.cliente: 'Cliente',
    _Paso.servicio: 'Servicio',
    _Paso.dia: 'Día',
    _Paso.hora: 'Hora',
  };

  @override
  void initState() {
    super.initState();
    final r = widget.reprogramar;
    final base = r?.cita.inicio ?? widget.fechaInicial ?? _hoy;
    var f = DateTime(base.year, base.month, base.day);
    if (f.isBefore(_hoy)) f = _hoy;
    _fecha = f;
    _diaElegido = r != null || widget.fechaInicial != null;
    if (r == null && widget.clienteInicial != null) {
      _cliente = widget.clienteInicial;
      _paso = 1;
    }
    if (r != null) {
      _cliente = r.cliente;
      _recalcular();
    }
  }

  @override
  void dispose() {
    avisarAlSalir(false);
    _notas.dispose();
    _busqueda.dispose();
    _nombreInvitado.dispose();
    super.dispose();
  }

  Future<List<Cliente>> _cargarClientes() {
    return widget.datos.clientes.leerClientes();
  }

  int? get _duracion => _reprogramando
      ? widget.reprogramar!.cita.fin
            .difference(widget.reprogramar!.cita.inicio)
            .inMinutes
      : _seleccion.isEmpty
      ? null
      : _seleccion.fold<int>(0, (a, s) => a + s.duracionMinutos);

  String get _invitado => _nombreInvitado.text.trim();

  // Si ya hay algo que se perdería al recargar la página.
  bool get _empezada => _reprogramando
      ? _horaElegida != null
      : _seleccion.isNotEmpty ||
            (_cliente != null && _cliente != widget.clienteInicial) ||
            (_modoInvitado && _invitado.isNotEmpty);

  bool _completo(_Paso p) => switch (p) {
    _Paso.cliente =>
      _cliente != null || (_modoInvitado && _invitado.isNotEmpty),
    _Paso.servicio => _seleccion.isNotEmpty,
    _Paso.dia => _diaElegido,
    _Paso.hora => _horaElegida != null,
  };

  // Se puede ir al paso [j] si todos los anteriores están completos.
  bool _puedeIr(int j) {
    for (var i = 0; i < j; i++) {
      if (!_completo(_pasos[i])) return false;
    }
    return true;
  }

  void _irA(int j) {
    if (j == _paso || j < 0 || j >= _pasos.length || !_puedeIr(j)) return;
    setState(() {
      _direccion = j > _paso ? 1 : -1;
      _paso = j;
    });
  }

  void _recalcular() {
    _horaElegida = null;
    _aviso = null;
    final gen = ++_generacion;
    final dur = _duracion;
    if (dur == null) {
      _horas = null;
      return;
    }
    _horas = () async {
      final horario = await widget.datos.horarios.leerHorarioDia(
        _fecha.weekday,
      );
      final horas = await widget.datos.citas.horasDisponibles(
        fecha: _fecha,
        duracionMinutos: dur,
        excluirCitaId: widget.reprogramar?.cita.id,
      );
      _aplicarHoraInicial(gen, horas);
      return (abierto: horario?.abierto ?? false, horas: horas);
    }();
  }

  // Marca la hora sugerida si está libre; si no, deja un aviso.
  void _aplicarHoraInicial(int gen, List<DateTime> horas) {
    final sugerida = widget.horaInicial;
    if (_reprogramando || sugerida == null || _eligioAMano) return;
    if (gen != _generacion || !mounted) return;
    DateTime? coincide;
    for (final h in horas) {
      if (h.hour == sugerida.hour && h.minute == sugerida.minute) coincide = h;
    }
    setState(() {
      if (coincide != null) {
        _horaElegida = coincide;
      } else {
        _aviso =
            'A las ${hora(sugerida)} no '
            '${_variosServicios ? 'caben estos servicios' : 'cabe este servicio'}. '
            'Elige otra hora.';
      }
    });
  }

  void _ponerFecha(DateTime f) {
    setState(() {
      _fecha = f;
      _diaElegido = true;
      _recalcular();
    });
  }

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: _hoy,
      lastDate: DateTime(_hoy.year + 1, _hoy.month, _hoy.day),
    );
    if (f != null) _ponerFecha(f);
  }

  void _elegirCliente(Cliente c) {
    setState(() {
      _cliente = c;
      _modoInvitado = false;
    });
    _irA(_pasos.indexOf(_Paso.servicio));
  }

  // Pasa a pedir el nombre del invitado; si había una búsqueda, la precarga.
  void _elegirInvitado() {
    setState(() {
      _cliente = null;
      _modoInvitado = true;
      if (_invitado.isEmpty) _nombreInvitado.text = _busqueda.text.trim();
    });
  }

  Future<void> _crearCliente() async {
    final id = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ClienteDetallePagina(datos: widget.datos),
      ),
    );
    if (id == null || !mounted) return;
    Cliente? c;
    try {
      c = await widget.datos.clientes.leerCliente(id);
    } catch (_) {
      // El cliente ya se guardó: sin leerlo, solo se recarga la lista.
    }
    if (!mounted) return;
    setState(() => _clientes = _cargarClientes());
    if (c != null) _elegirCliente(c);
  }

  // Marca o desmarca un servicio; los demás conservan su orden.
  void _alternarServicio(Servicio s) {
    setState(() {
      if (!_seleccion.any((x) => x.id == s.id)) {
        _seleccion.add(s);
      } else {
        _seleccion.removeWhere((x) => x.id == s.id);
      }
      // Recalcula las horas con la nueva suma y descarta la hora elegida.
      _recalcular();
    });
  }

  Future<void> _guardar() async {
    final inicio = _horaElegida;
    if (inicio == null || _guardando) return;
    setState(() => _guardando = true);
    try {
      if (_reprogramando) {
        await widget.datos.citas.reprogramarCita(
          widget.reprogramar!.cita.id,
          inicio,
        );
      } else {
        await widget.datos.citas.crearCita(
          clienteId: _cliente?.id,
          invitadoNombre: _cliente == null ? _invitado : null,
          servicioIds: [for (final s in _seleccion) s.id],
          inicio: inicio,
          notas: _notas.text,
          imagenes: [for (final i in _imagenes) i.bytes!],
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ErrorImagenesCita catch (e) {
      // La cita ya existe: se cierra el formulario para no crearla dos veces.
      if (!mounted) return;
      mostrarMensaje(context, e.message, error: true);
      Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      mostrarMensaje(context, '${e.message}');
      setState(() {
        _guardando = false;
        _recalcular();
      });
    } catch (_) {
      if (!mounted) return;
      mostrarMensaje(
        context,
        'No se pudo guardar la cita. Intenta de nuevo.',
        error: true,
      );
      setState(() => _guardando = false);
    }
  }

  // ---------- Encabezado ----------

  Widget _pastilla({
    required String texto,
    Widget? avatar,
    IconData? icono,
    VoidCallback? onTap,
  }) {
    return ActionChip(
      avatar: avatar ?? (icono == null ? null : Icon(icono, size: 18)),
      label: Text(texto),
      onPressed: onTap,
    );
  }

  Widget _encabezado() {
    final tema = Theme.of(context);
    final pasos = _pasos;
    final r = widget.reprogramar;
    final chips = <Widget>[];
    if (_reprogramando) {
      chips.add(
        r!.esInvitado
            ? _pastilla(
                texto: 'Invitado: ${r.nombre}',
                avatar: const AvatarInvitado(tamano: 22),
              )
            : _pastilla(
                texto: r.nombre,
                avatar: AvatarIniciales(nombre: r.nombre, tamano: 22),
              ),
      );
      chips.add(
        _pastilla(
          texto: '${textoServicios(r.nombresServicios)} · $_duracion min',
          icono: Icons.design_services,
        ),
      );
    }
    for (var i = 0; i < pasos.length; i++) {
      final p = pasos[i];
      if (!_completo(p)) continue;
      VoidCallback? ir() => _puedeIr(i) ? () => _irA(i) : null;
      switch (p) {
        case _Paso.cliente:
          final c = _cliente;
          chips.add(
            c == null
                ? _pastilla(
                    texto: 'Invitado: $_invitado',
                    avatar: const AvatarInvitado(tamano: 22),
                    onTap: ir(),
                  )
                : _pastilla(
                    texto: c.nombre,
                    avatar: AvatarIniciales(nombre: c.nombre, tamano: 22),
                    onTap: ir(),
                  ),
          );
        case _Paso.servicio:
          chips.add(
            _pastilla(
              texto: textoServicios([for (final s in _seleccion) s.nombre]),
              icono: Icons.design_services,
              onTap: ir(),
            ),
          );
        case _Paso.dia:
          chips.add(
            _pastilla(
              texto: fechaConDia(_fecha),
              icono: Icons.event,
              onTap: ir(),
            ),
          );
        case _Paso.hora:
          chips.add(
            _pastilla(
              texto: hora(_horaElegida!),
              icono: Icons.schedule,
              onTap: ir(),
            ),
          );
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < pasos.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: i <= _paso ? 1 : 0,
                      minHeight: 6,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Paso ${_paso + 1} de ${pasos.length} · ${_nombres[pasos[_paso]]}',
            style: tema.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (r != null) ...[
            const SizedBox(height: 4),
            Text(
              'Ahora: ${fechaConDia(r.cita.inicio)} ${hora(r.cita.inicio)}',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 0, children: chips),
          ],
        ],
      ),
    );
  }

  // ---------- Pasos ----------

  // Esqueleto sin desbordar en pantallas bajas.
  Widget _esqueleto({bool avatar = true}) => SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    child: EsqueletoLista(avatar: avatar),
  );

  // Paso de cliente cuando se eligió "Invitado": pide el nombre temporal.
  Widget _pasoInvitado() {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return ListView(
      padding: rellenoLista(conBotonFlotante: false),
      children: [
        FilaTarjeta(
          inicio: const AvatarInvitado(),
          titulo: 'Invitado',
          subtitulo: 'Primera visita, sin registrar',
          fin: TextButton(
            onPressed: () => setState(() => _modoInvitado = false),
            child: const Text('Cambiar'),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nombreInvitado,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nombre del invitado',
            helperText:
                'Es un nombre temporal para reconocerlo en la agenda. Al '
                'completar la cita podrás registrarlo como cliente.',
            helperMaxLines: 3,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (_completo(_Paso.cliente)) _irA(1);
          },
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 18, color: e.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Las citas de invitado no suman visitas ni premios hasta que '
                'se ligan a un cliente.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: e.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Fila "Invitado" de la lista de clientes, con fondo y borde ámbar.
  Widget _filaInvitado() {
    final tema = Theme.of(context);
    final b = tema.brightness;
    return Theme(
      data: tema.copyWith(
        cardTheme: CardThemeData(
          color: fondoInvitado(b).withValues(alpha: b == Brightness.dark ? 0.16 : 0.35),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: fondoInvitado(b), width: 1.5),
          ),
        ),
      ),
      child: FilaTarjeta(
        // Mismo tamaño que el avatar de las filas de cliente.
        inicio: const AvatarInvitado(tamano: 44),
        titulo: 'Invitado',
        subtitulo: 'Primera visita, sin registrar',
        onTap: _elegirInvitado,
      ),
    );
  }

  Widget _pasoCliente() {
    if (_modoInvitado) return _pasoInvitado();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: BuscadorPildora(
            controlador: _busqueda,
            ayuda: 'Buscar por nombre o teléfono',
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Cliente>>(
            future: _clientes,
            builder: (context, snapshot) {
              if (cargando(snapshot)) return _esqueleto();
              if (snapshot.hasError) {
                return ErrorCarga(
                  error: snapshot.error!,
                  datos: widget.datos,
                  alReintentar: () =>
                      setState(() => _clientes = _cargarClientes()),
                );
              }
              final filtradas = (snapshot.data ?? [])
                  .where(
                    (c) => coincideCliente(
                      nombre: c.nombre,
                      telefono: c.telefono,
                      busqueda: _busqueda.text,
                    ),
                  )
                  .toList();
              return ListView.separated(
                padding: rellenoLista(conBotonFlotante: false),
                itemCount: filtradas.length + 2,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: separacionFilas),
                itemBuilder: (context, i) {
                  if (i == 0) return _filaInvitado();
                  if (i == 1) {
                    return FilaTarjeta(
                      inicio: const IconoRedondeado(
                        icono: Icons.person_add,
                        suave: true,
                      ),
                      titulo: 'Crear nuevo cliente',
                      onTap: _crearCliente,
                    );
                  }
                  final c = filtradas[i - 2];
                  return FilaTarjeta(
                    inicio: AvatarIniciales(nombre: c.nombre),
                    titulo: c.nombre,
                    subtitulo: c.telefono,
                    onTap: () => _elegirCliente(c),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _pasoServicio() {
    return FutureBuilder<List<Servicio>>(
      future: _servicios,
      builder: (context, snapshot) {
        if (cargando(snapshot)) return _esqueleto(avatar: false);
        if (snapshot.hasError) {
          return ErrorCarga(
            error: snapshot.error!,
            datos: widget.datos,
            alReintentar: () => setState(() {
              _servicios = widget.datos.servicios.leerServiciosActivos();
            }),
          );
        }
        final servicios = snapshot.data ?? [];
        if (servicios.isEmpty) {
          return const EstadoVacio(
            icono: Icons.design_services,
            titulo: 'Primero registra un servicio en Servicios.',
          );
        }
        final tema = Theme.of(context);
        final n = _seleccion.length;
        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: rellenoLista(conBotonFlotante: false),
                itemCount: servicios.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: separacionFilas),
                itemBuilder: (context, i) {
                  final s = servicios[i];
                  final pos = _seleccion.indexWhere((x) => x.id == s.id);
                  final precio = s.precio == null
                      ? 'Sin precio'
                      : '\$${s.precio!.toStringAsFixed(2)}';
                  return FilaTarjeta(
                    inicio: const IconoRedondeado(
                      icono: Icons.design_services,
                      suave: true,
                    ),
                    titulo: s.nombre,
                    subtitulo: '${s.duracionMinutos} min · $precio',
                    fin: pos < 0
                        ? Icon(
                            Icons.circle_outlined,
                            color: tema.colorScheme.onSurfaceVariant,
                          )
                        : CircleAvatar(
                            radius: 14,
                            backgroundColor: tema.colorScheme.primary,
                            foregroundColor: tema.colorScheme.onPrimary,
                            child: Text('${pos + 1}'),
                          ),
                    onTap: () => _alternarServicio(s),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                n == 0
                    ? 'Marca uno o más servicios'
                    : '$n ${n == 1 ? 'servicio' : 'servicios'} · $_duracion min',
                style: tema.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _pasoDia() {
    final tema = Theme.of(context);
    // Suma de días por calendario (evita errores por cambio de horario).
    DateTime dia(int n) => DateTime(_hoy.year, _hoy.month, _hoy.day + n);
    final proximos = [for (var i = 2; i <= 6; i++) dia(i)];
    Widget chip(String texto, DateTime d) => ChoiceChip(
      label: Text(texto),
      selected: _diaElegido && _fecha == d,
      onSelected: (_) => _ponerFecha(d),
    );
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          _diaElegido ? fechaLarga(_fecha) : 'Elige un día',
          style: tema.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _elegirFecha,
            icon: const Icon(Icons.event),
            label: const Text('Cambiar día'),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip('Hoy', dia(0)),
            chip('Mañana', dia(1)),
            for (final d in proximos)
              chip('${diaSemanaCorto(d.weekday)} ${d.day}', d),
          ],
        ),
      ],
    );
  }

  Widget _horasWidget() {
    final futuro = _horas;
    if (futuro == null) return const SizedBox.shrink();
    return FutureBuilder<({bool abierto, List<DateTime> horas})>(
      future: futuro,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorCarga(
            error: snapshot.error!,
            datos: widget.datos,
            compacto: true,
            alReintentar: () => setState(_recalcular),
          );
        }
        if (!snapshot.hasData) return const SizedBox.shrink();
        final (:abierto, :horas) = snapshot.data!;
        if (!abierto) {
          return const Text(
            'Ese día no hay jornada laboral. Configúrala en Jornada laboral.',
          );
        }
        if (horas.isEmpty) {
          return Text(
            'No hay horas libres ese día para '
            '${_variosServicios ? 'estos servicios' : 'este servicio'}.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_aviso != null && _horaElegida == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _aviso!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in horas)
                  ChoiceChip(
                    label: Text(hora(h)),
                    selected: _horaElegida == h,
                    onSelected: (_) => setState(() {
                      _horaElegida = h;
                      _eligioAMano = true;
                    }),
                  ),
              ],
            ),
            if (_horaElegida != null) ...[
              const SizedBox(height: 12),
              Text(
                'Termina a las ${hora(_horaElegida!.add(Duration(minutes: _duracion!)))}',
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _agregarImagenes() async {
    final restantes = maxAdjuntosPorCita - _imagenes.length;
    if (restantes <= 0) return;
    try {
      final elegidas = await widget.elegirImagenes(restantes);
      if (!mounted) return;
      final (:buenas, :aviso) = revisarImagenes(elegidas);
      if (aviso != null) mostrarMensaje(context, aviso, error: true);
      setState(() {
        for (final b in buenas) {
          final repetida = _imagenes.any((i) => listEquals(i.bytes, b));
          if (_imagenes.length < maxAdjuntosPorCita && !repetida) {
            _imagenes.add(FuenteImagen.lista(b));
          }
        }
      });
    } on PlatformException {
      if (!mounted) return;
      mostrarMensaje(context, 'No se pudo abrir la galería.', error: true);
    } catch (_) {
      if (!mounted) return;
      mostrarMensaje(
        context,
        'No se pudieron cargar las imágenes.',
        error: true,
      );
    }
  }

  void _abrirVisor(int indice) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VisorImagenesPagina(
          imagenes: _imagenes,
          inicial: indice,
          onQuitar: (i) async => setState(() => _imagenes.remove(i)),
        ),
      ),
    );
  }

  Widget _pasoHora() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _horasWidget(),
        if (!_reprogramando) ...[
          const SizedBox(height: 24),
          TextField(
            controller: _notas,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Notas (opcional)'),
          ),
          const SizedBox(height: 24),
          ImagenesCita(
            imagenes: _imagenes,
            onAbrir: _abrirVisor,
            onQuitar: (i) => setState(() => _imagenes.removeAt(i)),
            onAgregar: _agregarImagenes,
          ),
        ],
      ],
    );
  }

  Widget _contenido(_Paso p) => switch (p) {
    _Paso.cliente => _pasoCliente(),
    _Paso.servicio => _pasoServicio(),
    _Paso.dia => _pasoDia(),
    _Paso.hora => _pasoHora(),
  };

  // ---------- Estructura ----------

  Widget _barraInferior() {
    final ultimo = _paso == _pasos.length - 1;
    final puede = _completo(_pasos[_paso]) && !_guardando;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if (_paso > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: _guardando ? null : () => _irA(_paso - 1),
                  child: const Text('Atrás'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: !puede
                    ? null
                    : ultimo
                    ? _guardar
                    : () => _irA(_paso + 1),
                child: Text(
                  !ultimo
                      ? (_pasos[_paso] == _Paso.servicio
                            ? 'Continuar'
                            : 'Siguiente')
                      : _reprogramando
                      ? 'Guardar cambio'
                      : 'Guardar cita',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _pasos[_paso];
    avisarAlSalir(_empezada);
    return Scaffold(
      appBar: AppBar(
        title: Text(_reprogramando ? 'Reprogramar cita' : 'Nueva cita'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            children: [
              _encabezado(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (actual, anteriores) => Stack(
                    fit: StackFit.expand,
                    children: [...anteriores, ?actual],
                  ),
                  transitionBuilder: (child, animacion) => FadeTransition(
                    opacity: animacion,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(0.08 * _direccion, 0),
                        end: Offset.zero,
                      ).animate(animacion),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(key: ValueKey(p), child: _contenido(p)),
                ),
              ),
              _barraInferior(),
            ],
          ),
        ),
      ),
    );
  }
}
