import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/fidelidad_repo.dart';
import '../datos/tablas.dart';
import '../datos/tablero_repo.dart' show textoFidelidad;
import '../logica/disponibilidad.dart' show minutosDeGracia;
import '../logica/formato.dart';
import '../logica/tema.dart';
import '../logica/texto.dart';
import '../widgets/texto_servicios.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/invitado.dart';
import '../widgets/mensajes.dart';
import '../widgets/palomita_animada.dart';
import '../widgets/presionable.dart';
import '../widgets/selector_capsula.dart';
import 'cita_detalle_pagina.dart';
import 'cita_formulario_pagina.dart';

enum _Vista { dia, semana }

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _lunesDe(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

// Datos de un periodo: citas, bloqueos y horarios base.
class _Datos {
  final List<CitaDetalle> citas;
  final List<Bloqueo> bloqueos;
  final List<HorarioDia> horarios;
  const _Datos(this.citas, this.bloqueos, this.horarios);
}

// Calendario de citas del menú principal: vista día y vista semana.
class CalendarioInicio extends StatefulWidget {
  const CalendarioInicio({
    super.key,
    required this.datos,
    this.reloj,
    this.celular = false,
  });

  final Datos datos;
  // Diseño para celular: título corto, semana en lista y botones sobre el
  // calendario (Hoy y nueva cita).
  final bool celular;
  // Reloj para pruebas; por defecto la hora real.
  final DateTime Function()? reloj;

  @override
  State<CalendarioInicio> createState() => _CalendarioInicioState();
}

class _CalendarioInicioState extends State<CalendarioInicio> {
  _Vista _vista = _Vista.dia;
  late DateTime _ahora;
  late DateTime _fecha;
  Timer? _timer;
  int _senalHoy = 0; // cambia al tocar "Hoy" (reposiciona el scroll)
  int _dir = 1; // sentido de la última navegación (para la animación)

  DateTime _reloj() => (widget.reloj ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _ahora = _reloj();
    _fecha = _soloFecha(_ahora);
    // Cada minuto avanza la línea de la hora y se recalcula "Siguiente".
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _ahora = _reloj());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _mover(int sentido) {
    final dias = _vista == _Vista.dia ? sentido : 7 * sentido;
    setState(() {
      _dir = sentido;
      _fecha = DateTime(_fecha.year, _fecha.month, _fecha.day + dias);
    });
  }

  void _deslizar(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 300) return;
    _mover(v < 0 ? 1 : -1);
  }

  void _nuevaCita(DateTime dia, [DateTime? hora]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CitaFormularioPagina(
          datos: widget.datos,
          fechaInicial: dia,
          horaInicial: hora,
        ),
      ),
    );
  }

  void _tocarHueco(DateTime t) {
    final limite = _ahora.subtract(const Duration(minutes: minutosDeGracia));
    if (t.isBefore(limite)) {
      mostrarMensaje(context, 'Esa hora ya pasó');
      return;
    }
    _nuevaCita(_soloFecha(t), t);
  }

  void _tocarDiaSemana(DateTime dia) {
    if (dia.isBefore(_soloFecha(_ahora))) return;
    _nuevaCita(dia);
  }

  String _titulo() {
    if (_vista == _Vista.dia) return fechaLarga(_fecha);
    final lun = _lunesDe(_fecha);
    final dom = DateTime(lun.year, lun.month, lun.day + 6);
    final izq = lun.month == dom.month
        ? '${lun.day}'
        : '${lun.day} ${_meses[lun.month - 1]}';
    return '$izq – ${dom.day} ${_meses[dom.month - 1]} ${dom.year}';
  }

  // "Mié 9 dic" o "7 – 13 dic" (el año no cabe en un celular).
  String _tituloCorto() {
    String corto(DateTime d) => '${d.day} ${_meses[d.month - 1]}';
    if (_vista == _Vista.dia) {
      final dia = diaSemanaCorto(_fecha.weekday);
      return '${dia[0].toUpperCase()}${dia.substring(1)} ${corto(_fecha)}';
    }
    final lun = _lunesDe(_fecha);
    final dom = DateTime(lun.year, lun.month, lun.day + 6);
    final izq = lun.month == dom.month ? '${lun.day}' : corto(lun);
    return '$izq – ${corto(dom)}';
  }

  void _irAHoy() => setState(() {
    _ahora = _reloj();
    final hoy = _soloFecha(_ahora);
    _dir = hoy.isBefore(_fecha) ? -1 : 1;
    _fecha = hoy;
    _senalHoy++;
  });

  bool get _muestraHoy {
    final hoy = _soloFecha(_ahora);
    return _vista == _Vista.dia
        ? _fecha == hoy
        : _lunesDe(_fecha) == _lunesDe(hoy);
  }

  Stream<_Datos> _flujo() {
    final datos = widget.datos;
    final desde = _vista == _Vista.dia ? _fecha : _lunesDe(_fecha);
    final desdeD = desde;
    final hastaD = DateTime(
      desde.year,
      desde.month,
      desde.day + (_vista == _Vista.dia ? 1 : 7),
    );
    final citas = datos.citas.verCitasEntre(desdeD, hastaD);
    final bloqueos = datos.bloqueos.verBloqueosEntre(desdeD, hastaD);
    final horarios = datos.horarios.verHorarios();
    return _combinar(citas, bloqueos, horarios);
  }

  Stream<_Datos> _combinar(
    Stream<List<CitaDetalle>> a,
    Stream<List<Bloqueo>> b,
    Stream<List<HorarioDia>> c,
  ) {
    late StreamController<_Datos> ctl;
    List<CitaDetalle>? va;
    List<Bloqueo>? vb;
    List<HorarioDia>? vc;
    final subs = <StreamSubscription<Object?>>[];
    void emitir() {
      if (va != null && vb != null && vc != null && !ctl.isClosed) {
        ctl.add(_Datos(va!, vb!, vc!));
      }
    }

    ctl = StreamController<_Datos>(
      onListen: () {
        subs.add(
          a.listen((v) {
            va = v;
            emitir();
          }, onError: ctl.addError),
        );
        subs.add(
          b.listen((v) {
            vb = v;
            emitir();
          }, onError: ctl.addError),
        );
        subs.add(
          c.listen((v) {
            vc = v;
            emitir();
          }, onError: ctl.addError),
        );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return ctl.stream;
  }

  Stream<_Datos>? _stream;
  _Vista? _streamVista;
  DateTime? _streamFecha;

  Stream<_Datos> _obtenerFlujo() {
    final clave = _vista == _Vista.dia ? _fecha : _lunesDe(_fecha);
    if (_stream == null || _streamVista != _vista || _streamFecha != clave) {
      _stream = _flujo().map((d) {
        _registrar(d);
        return d;
      });
      _streamVista = _vista;
      _streamFecha = clave;
    }
    return _stream!;
  }

  // Último estado visto de cada cita y las que pasaron a completada mientras
  // la pantalla estaba visible (solo esas animan la palomita).
  final Map<int, EstadoCita> _estados = {};
  final Set<int> _animarCheck = {};

  void _registrar(_Datos d) {
    for (final c in d.citas) {
      final id = c.cita.id;
      final antes = _estados[id];
      if (c.cita.estado == EstadoCita.completada &&
          antes != null &&
          antes != EstadoCita.completada) {
        _animarCheck.add(id);
      }
      _estados[id] = c.cita.estado;
    }
  }

  void _abrirCita(CitaDetalle d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CitaDetallePagina(
          datos: widget.datos,
          citaId: d.cita.id,
          inicial: d,
        ),
      ),
    );
  }

  Widget _cuerpo() {
    return StreamBuilder<_Datos>(
      stream: _obtenerFlujo(),
      builder: (context, snap) {
        if (snap.hasError && !snap.hasData) {
          return ErrorCarga(error: snap.error!, datos: widget.datos);
        }
        final carga = cargando(snap);
        final datos = snap.data ?? const _Datos([], [], []);
        final siguiente = _siguienteDe(datos.citas, _ahora)?.cita.id;
        if (_vista == _Vista.dia) {
          return _VistaDia(
            datos: widget.datos,
            celular: widget.celular,
            fecha: _fecha,
            periodo: datos,
            cargando: carga,
            animarCheck: _animarCheck,
            ahora: _ahora,
            senalHoy: _senalHoy,
            siguienteId: siguiente,
            onCita: _abrirCita,
            onHueco: _tocarHueco,
          );
        }
        if (widget.celular) {
          return _ListaSemana(
            lunes: _lunesDe(_fecha),
            datos: datos,
            cargando: carga,
            animarCheck: _animarCheck,
            ahora: _ahora,
            senalHoy: _senalHoy,
            siguienteId: siguiente,
            onCita: _abrirCita,
            onDia: (d) => setState(() {
              _fecha = d;
              _vista = _Vista.dia;
            }),
          );
        }
        return _VistaSemana(
          lunes: _lunesDe(_fecha),
          datos: datos,
          animarCheck: _animarCheck,
          ahora: _ahora,
          siguienteId: siguiente,
          onCita: _abrirCita,
          onHueco: _tocarDiaSemana,
          onDia: (d) => setState(() {
            _fecha = d;
            _vista = _Vista.dia;
          }),
        );
      },
    );
  }

  // Día o semana, con deslizamiento lateral y transición al cambiar.
  Widget _area() {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: _deslizar,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        layoutBuilder: (actual, anteriores) =>
            Stack(fit: StackFit.expand, children: [...anteriores, ?actual]),
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0.06 * _dir, 0),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey('${_vista.name}-$_fecha'),
          child: _cuerpo(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.celular) return _enCelular(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _encabezado(),
          const Divider(height: 1),
          Expanded(child: _area()),
        ],
      ),
    );
  }

  Widget _enCelular(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final dia = _vista == _Vista.dia;
    final area = _area();
    return Column(
      children: [
        _encabezadoCelular(),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (dia)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Material(
                    color: e.surfaceContainerLow,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: area,
                  ),
                )
              else
                area,
              if (!_muestraHoy)
                Positioned(
                  left: 24,
                  bottom: 24,
                  child: FilledButton(
                    onPressed: _irAHoy,
                    style: FilledButton.styleFrom(
                      backgroundColor: e.primaryContainer,
                      foregroundColor: e.onPrimaryContainer,
                      elevation: 3,
                    ),
                    child: const Text('Hoy'),
                  ),
                ),
              Positioned(
                right: 24,
                bottom: 24,
                child: FloatingActionButton(
                  heroTag: null,
                  tooltip: 'Nueva cita',
                  // En oscuro va invertido: si no, se confunde con las citas.
                  backgroundColor: e.brightness == Brightness.dark
                      ? e.onPrimaryContainer
                      : e.surfaceContainerLow,
                  foregroundColor: e.brightness == Brightness.dark
                      ? e.surface
                      : e.onPrimaryContainer,
                  onPressed: () {
                    final hoy = _soloFecha(_reloj());
                    final elegida = _vista == _Vista.dia ? _fecha : hoy;
                    _nuevaCita(elegida.isBefore(hoy) ? hoy : elegida);
                  },
                  child: const Icon(Icons.add, size: 28),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _encabezadoCelular() {
    final dia = _vista == _Vista.dia;
    const medida = BoxConstraints.tightFor(width: 40, height: 48);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                IconButton(
                  tooltip: dia ? 'Día anterior' : 'Semana anterior',
                  constraints: medida,
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _mover(-1),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _tituloCorto(),
                      maxLines: 1,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: dia ? 'Día siguiente' : 'Semana siguiente',
                  constraints: medida,
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _mover(1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          SelectorCapsula<_Vista>(
            opciones: const [(_Vista.dia, 'Día'), (_Vista.semana, 'Semana')],
            valor: _vista,
            relleno: 12,
            onChanged: (v) => setState(() => _vista = v),
          ),
        ],
      ),
    );
  }

  Widget _encabezado() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          IconButton(
            tooltip: _vista == _Vista.dia ? 'Día anterior' : 'Semana anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _mover(-1),
          ),
          IconButton(
            tooltip: _vista == _Vista.dia
                ? 'Día siguiente'
                : 'Semana siguiente',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => _mover(1),
          ),
          TextButton(onPressed: _irAHoy, child: const Text('Hoy')),
          Expanded(
            child: Text(
              _titulo(),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SelectorCapsula<_Vista>(
            opciones: const [(_Vista.dia, 'Día'), (_Vista.semana, 'Semana')],
            valor: _vista,
            onChanged: (v) => setState(() => _vista = v),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// Verde de "Completada": contrasta ≥3 con el gris claro y oscuro.
Color _verde(ColorScheme c) => c.brightness == Brightness.dark
    ? const Color(0xFF7BD69B)
    : const Color(0xFF2E7D4F);

bool _esNeutra(EstadoCita e) =>
    e == EstadoCita.completada || e == EstadoCita.noAsistio;

Color _colorFondo(ColorScheme c, EstadoCita e) =>
    _esNeutra(e) ? c.surfaceContainer : c.primaryContainer;

Color _colorTexto(ColorScheme c, EstadoCita e) =>
    _esNeutra(e) ? c.onSurfaceVariant : c.onPrimaryContainer;

// Primera cita programada de hoy cuyo fin es posterior a [ahora]
// (las citas vienen ordenadas por inicio).
CitaDetalle? _siguienteDe(List<CitaDetalle> citas, DateTime ahora) {
  final hoy = _soloFecha(ahora);
  for (final d in citas) {
    if (d.cita.estado == EstadoCita.programada &&
        _soloFecha(d.cita.inicio) == hoy &&
        d.cita.fin.isAfter(ahora)) {
      return d;
    }
  }
  return null;
}

HorarioDia? _horarioDe(List<HorarioDia> hs, DateTime dia) {
  for (final h in hs) {
    if (h.diaSemana == dia.weekday) return h;
  }
  return null;
}

double _minutosDelDia(DateTime t, DateTime dia) =>
    t.difference(dia).inSeconds / 60.0;

class _VistaDia extends StatefulWidget {
  const _VistaDia({
    required this.datos,
    required this.celular,
    required this.fecha,
    required this.periodo,
    required this.cargando,
    required this.animarCheck,
    required this.ahora,
    required this.senalHoy,
    required this.siguienteId,
    required this.onCita,
    required this.onHueco,
  });

  final Datos datos;
  final bool celular;
  final DateTime fecha;
  final _Datos periodo;
  // true mientras no llegan los datos del periodo (sin textos de "vacío").
  final bool cargando;
  final Set<int> animarCheck;
  final DateTime ahora;
  final int senalHoy;
  final int? siguienteId;
  final void Function(CitaDetalle) onCita;
  final void Function(DateTime) onHueco;

  @override
  State<_VistaDia> createState() => _VistaDiaState();
}

class _VistaDiaState extends State<_VistaDia> {
  static const _alturaMinima = 64.0;
  static const _alturaMaxima = 120.0;
  // En web y en celular crece para llenar la pantalla; en la app de tablet
  // siempre es la mínima.
  double _alturaHora = _alturaMinima;
  static const _anchoEje = 52.0;
  static const _margenSuperior = 10.0;

  final _scroll = ScrollController();
  bool _posicionado = false;
  // Offset al que debe quedar el scroll: la hora actual con 1 h de margen
  // arriba si se muestra hoy; 0 en otro día. Se recalcula en cada build.
  double _objetivo = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_VistaDia old) {
    super.didUpdateWidget(old);
    // "Hoy" tocado estando ya en hoy: volver a la hora actual con animación.
    if (old.senalHoy != widget.senalHoy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.animateTo(
          _objetivo.clamp(0.0, _scroll.position.maxScrollExtent),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
    }
  }

  // Primer posicionamiento (sin animación) cuando ya llegaron los datos.
  void _posicionar() {
    if (_posicionado || widget.cargando) return;
    _posicionado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_objetivo.clamp(0.0, _scroll.position.maxScrollExtent));
    });
  }

  // Toque en el área vacía: abre una cita nueva a esa hora (redondeada hacia
  // abajo a 15 min) si cae dentro de la jornada y no sobre un bloqueo.
  void _tocar(double dy, int ini, HorarioDia? h, bool sinJornada) {
    if (sinJornada || h == null) return;
    final dia = widget.fecha;
    final bruto = ini + dy / _alturaHora * 60;
    final m = (bruto / 15).floor() * 15;
    if (m < h.horaInicioMinutos || m >= h.horaFinMinutos) return;
    final t = DateTime(dia.year, dia.month, dia.day, 0, m);
    final tBruto = DateTime(dia.year, dia.month, dia.day, 0, bruto.floor());
    for (final b in widget.periodo.bloqueos) {
      if (!tBruto.isBefore(b.inicio) && tBruto.isBefore(b.fin)) return;
    }
    widget.onHueco(t);
  }

  @override
  Widget build(BuildContext context) => kIsWeb || widget.celular
      ? LayoutBuilder(builder: (context, c) => _construir(context, c.maxHeight))
      : _construir(context, null);

  Widget _construir(BuildContext context, double? disponible) {
    final colores = Theme.of(context).colorScheme;
    final dia = widget.fecha;
    final h = _horarioDe(widget.periodo.horarios, dia);
    final sinJornada =
        h == null || !h.abierto || h.horaFinMinutos <= h.horaInicioMinutos;
    var ini = sinJornada ? 9 * 60 : h.horaInicioMinutos;
    var fin = sinJornada ? 19 * 60 : h.horaFinMinutos;

    final citas = widget.periodo.citas
        .where(
          (d) =>
              d.cita.estado != EstadoCita.cancelada &&
              _soloFecha(d.cita.inicio) == dia,
        )
        .toList();
    final bloqueos = widget.periodo.bloqueos;

    // Ampliar el eje si hay citas fuera de la jornada.
    for (final d in citas) {
      final i = _minutosDelDia(d.cita.inicio, dia).floor();
      final f = _minutosDelDia(d.cita.fin, dia).ceil();
      if (i < ini) ini = i;
      if (f > fin) fin = f;
    }
    ini = (ini ~/ 60) * 60;
    fin = ((fin + 59) ~/ 60) * 60;
    if (fin > 24 * 60) fin = 24 * 60;
    if (ini < 0) ini = 0;
    final horas = (fin - ini) ~/ 60;
    if (disponible != null && horas > 0) {
      // 20 de márgenes y, sin jornada, el aviso de arriba.
      final libre = disponible - 20 - (sinJornada ? 24 : 0);
      _alturaHora = (libre / horas).clamp(_alturaMinima, _alturaMaxima);
    }
    final alto = horas * _alturaHora;
    final ahora = widget.ahora;
    final esHoy = _soloFecha(ahora) == dia;
    final desdeIni =
        (ahora.hour * 60.0 + ahora.minute - 60 - ini) / 60 * _alturaHora;
    _objetivo = esHoy && desdeIni > 0 ? _margenSuperior + desdeIni : 0;
    _posicionar();

    return LayoutBuilder(
      builder: (context, c) {
        final anchoBloques = (c.maxWidth - _anchoEje - 8).clamp(
          0.0,
          double.infinity,
        );
        double y(double minutos) => (minutos - ini) / 60 * _alturaHora;

        final hijos = <Widget>[
          for (var i = 0; i <= horas; i++)
            Positioned(
              left: 0,
              right: 0,
              top: i * _alturaHora,
              child: Row(
                children: [
                  SizedBox(
                    width: _anchoEje,
                    child: Transform.translate(
                      offset: const Offset(0, -7),
                      child: Text(
                        horaMinutos(ini + i * 60),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(height: 1, color: lineaTenue(colores)),
                  ),
                ],
              ),
            ),
          for (final b in bloqueos)
            _bloque(
              y: y(
                _minutosDelDia(
                  b.inicio,
                  dia,
                ).clamp(ini.toDouble(), fin.toDouble()),
              ),
              yFin: y(
                _minutosDelDia(
                  b.fin,
                  dia,
                ).clamp(ini.toDouble(), fin.toDouble()),
              ),
              ancho: anchoBloques,
              color: colores.outlineVariant,
              child: Text(
                (b.motivo == null || b.motivo!.trim().isEmpty)
                    ? 'Bloqueado'
                    : b.motivo!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colores.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          for (final d in citas)
            () {
              final yi = y(_minutosDelDia(d.cita.inicio, dia));
              final alto = (y(_minutosDelDia(d.cita.fin, dia)) - yi).clamp(
                18.0,
                double.infinity,
              );
              return Positioned(
                left: _anchoEje + 2,
                top: yi,
                width: anchoBloques,
                height: alto,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: _BloqueCita(
                    key: ValueKey(d.cita.id),
                    datos: widget.datos,
                    detalle: d,
                    alto: alto - 2,
                    celular: widget.celular,
                    siguiente: d.cita.id == widget.siguienteId,
                    animarCheck: widget.animarCheck.contains(d.cita.id),
                    onTap: () => widget.onCita(d),
                  ),
                ),
              );
            }(),
          if (esHoy)
            () {
              final m = ahora.hour * 60.0 + ahora.minute;
              if (m < ini || m > fin) return const SizedBox.shrink();
              return Positioned(
                left: _anchoEje - 5,
                right: 0,
                top: y(m) - 5,
                height: 10,
                child: IgnorePointer(
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colores.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(
                        child: Container(height: 2, color: colores.error),
                      ),
                    ],
                  ),
                ),
              );
            }(),
          if (widget.cargando)
            Positioned(
              left: _anchoEje + 2,
              top: 0,
              width: anchoBloques,
              height: alto,
              child: IgnorePointer(
                child: EsqueletoLatido(
                  child: Stack(
                    children: [
                      for (final (t, a) in [(0.6, 0.9), (2.3, 1.2), (4.2, 0.9)])
                        if ((t + a) * _alturaHora <= alto)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: t * _alturaHora,
                            height: a * _alturaHora - 4,
                            child: const Esqueleto(radio: 18),
                          ),
                    ],
                  ),
                ),
              ),
            )
          else if (citas.isEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    'Sin citas',
                    style: TextStyle(color: colores.outline),
                  ),
                ),
              ),
            ),
        ];

        return Column(
          children: [
            if (sinJornada && !widget.cargando)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Día sin jornada',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: colores.outline),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: _margenSuperior,
                    // En celular, lugar para los botones de abajo.
                    bottom: widget.celular ? 96 : 10,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) =>
                        _tocar(d.localPosition.dy, ini, h, sinJornada),
                    child: SizedBox(
                      width: double.infinity,
                      height: alto,
                      child: Stack(clipBehavior: Clip.none, children: hijos),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Bloque de bloqueo: gris con barra izquierda.
  Widget _bloque({
    required double y,
    required double yFin,
    required double ancho,
    required Color color,
    required Widget child,
  }) {
    final alto = (yFin - y).clamp(18.0, double.infinity);
    return Positioned(
      left: _anchoEje + 2,
      top: y,
      width: ancho,
      height: alto,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 1),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: Theme.of(context).colorScheme.outline,
                  width: 3,
                ),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// Bloque de una cita en la vista Día (diseño de la maqueta).
class _BloqueCita extends StatefulWidget {
  const _BloqueCita({
    super.key,
    required this.datos,
    required this.detalle,
    required this.alto,
    required this.celular,
    required this.siguiente,
    required this.animarCheck,
    required this.onTap,
  });

  final Datos datos;
  final CitaDetalle detalle;
  final double alto;
  // Sin lugar para etiquetas a la derecha: "Siguiente" baja de renglón y
  // "Completada" queda solo como palomita.
  final bool celular;
  final bool siguiente;
  final bool animarCheck;
  final VoidCallback onTap;

  @override
  State<_BloqueCita> createState() => _BloqueCitaState();
}

class _BloqueCitaState extends State<_BloqueCita> {
  static const _altoFidelidad = 110.0;
  // Ancho mínimo de la columna del nombre para añadir la etiqueta "Invitado".
  static const _anchoParaEtiqueta = 170.0;
  // En una sola línea también va el detalle (hora y servicio): pide más ancho.
  static const _anchoEtiquetaCompacto = 280.0;
  Stream<ResumenFidelidad>? _fidelidad;
  int? _clienteFid;

  bool get _quiereFidelidad =>
      widget.siguiente &&
      !widget.detalle.esInvitado &&
      widget.alto >= _altoFidelidad;

  // Una sola suscripción, solo para la siguiente cita.
  void _preparar() {
    if (!_quiereFidelidad) {
      _fidelidad = null;
      _clienteFid = null;
      return;
    }
    final id = widget.detalle.cliente!.id;
    if (_fidelidad == null || _clienteFid != id) {
      _fidelidad = widget.datos.fidelidad.verFidelidad(id);
      _clienteFid = id;
    }
  }

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  @override
  void didUpdateWidget(_BloqueCita old) {
    super.didUpdateWidget(old);
    _preparar();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final d = widget.detalle;
    final est = d.cita.estado;
    final neutra = _esNeutra(est);
    final sig = widget.siguiente;
    final compacto = widget.alto < 56;
    final texto = _colorTexto(c, est);
    final detalle =
        '${hora(d.cita.inicio)} – ${hora(d.cita.fin)} · ${textoServicios(d.nombresServicios)}';
    final estiloNombre = base.copyWith(
      color: texto,
      fontSize: sig ? 17 : 15,
      fontWeight: FontWeight.w700,
    );
    final estiloDetalle = base.copyWith(
      color: texto,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    var tam = sig ? 40.0 : (compacto ? 32.0 : 36.0);
    if (tam > widget.alto - 8) tam = widget.alto - 8;
    // El ícono del invitado se lee aun en un círculo chico; las iniciales no.
    final circulo = tam >= (d.esInvitado ? 16 : 24)
        ? Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Hero(
              tag: 'cita-${d.cita.id}',
              child: Material(
                type: MaterialType.transparency,
                child: d.esInvitado
                    ? AvatarInvitado(tamano: tam)
                    : Container(
                        width: tam,
                        height: tam,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: neutra
                              ? c.surfaceContainerHighest
                              : c.surfaceContainerLow,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          iniciales(d.nombre),
                          style: TextStyle(
                            color: texto,
                            fontSize: compacto ? 12 : 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
              ),
            ),
          )
        : const SizedBox.shrink();

    Widget? etiqueta;
    if (sig) {
      etiqueta = DecoratedBox(
        decoration: ShapeDecoration(
          color: c.surfaceContainerLow,
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            'Siguiente',
            style: TextStyle(
              color: c.onPrimaryContainer,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    } else if (est == EstadoCita.completada) {
      etiqueta = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PalomitaAnimada(
            tamano: 16,
            color: _verde(c),
            animar: widget.animarCheck,
          ),
          if (!widget.celular) ...[
            const SizedBox(width: 4),
            Text(
              'Completada',
              style: TextStyle(
                color: _verde(c),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      );
    } else if (est == EstadoCita.noAsistio) {
      etiqueta = Text(
        'No asistió',
        style: TextStyle(
          color: c.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    // En celular la siguiente cita lleva borde, y la etiqueta debajo si cabe.
    final destacada = widget.celular && sig;
    Widget? debajo;
    if (destacada) {
      if (widget.alto >= 100) debajo = etiqueta;
      etiqueta = null;
    }

    final Widget centro;
    if (compacto) {
      // Una sola línea: la etiqueta va tras el nombre si el ancho sobra.
      centro = LayoutBuilder(
        builder: (context, caja) => Text.rich(
          TextSpan(
            children: [
              TextSpan(text: d.nombre, style: estiloNombre),
              if (d.esInvitado && caja.maxWidth >= _anchoEtiquetaCompacto)
                const WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: EtiquetaInvitado(),
                  ),
                ),
              TextSpan(text: ' · $detalle', style: estiloDetalle),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    } else {
      centro = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (d.esInvitado)
            // La etiqueta solo si hay ancho de sobra; si no, queda el avatar.
            LayoutBuilder(
              builder: (context, caja) => Row(
                children: [
                  Flexible(
                    child: Text(
                      d.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: estiloNombre,
                    ),
                  ),
                  if (caja.maxWidth >= _anchoParaEtiqueta) ...[
                    const SizedBox(width: 8),
                    const EtiquetaInvitado(),
                  ],
                ],
              ),
            )
          else
            Text(
              d.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: estiloNombre,
            ),
          TextoServicios(
            d.nombresServicios,
            prefijo: '${hora(d.cita.inicio)} – ${hora(d.cita.fin)} · ',
            style: estiloDetalle,
          ),
          if (sig && d.esInvitado && widget.alto >= _altoFidelidad)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Primera visita · sin registrar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: estiloDetalle,
              ),
            ),
          if (_fidelidad != null)
            StreamBuilder<ResumenFidelidad>(
              stream: _fidelidad,
              builder: (context, snap) {
                final r = snap.data;
                if (r == null) return const SizedBox.shrink();
                final nombre = r.promocion?.nombre;
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    nombre == null || nombre.isEmpty
                        ? textoFidelidad(r)
                        : '${textoFidelidad(r)} · $nombre',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: estiloDetalle,
                  ),
                );
              },
            ),
          if (debajo != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: debajo),
        ],
      );
    }

    return Presionable(
      child: Material(
        color: _colorFondo(c, est),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sig ? 20 : 18),
          side: destacada
              ? BorderSide(color: c.onPrimaryContainer, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: widget.celular ? 12 : 16),
            child: Row(
              children: [
                circulo,
                Expanded(child: centro),
                if (etiqueta != null) ...[const SizedBox(width: 8), etiqueta],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VistaSemana extends StatelessWidget {
  const _VistaSemana({
    required this.lunes,
    required this.datos,
    required this.animarCheck,
    required this.ahora,
    required this.siguienteId,
    required this.onCita,
    required this.onDia,
    required this.onHueco,
  });

  final DateTime lunes;
  final _Datos datos;
  final Set<int> animarCheck;
  final DateTime ahora;
  final int? siguienteId;
  final void Function(CitaDetalle) onCita;
  final void Function(DateTime) onDia;
  final void Function(DateTime) onHueco;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final hoy = _soloFecha(ahora);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _columna(
              context,
              colores,
              hoy,
              DateTime(lunes.year, lunes.month, lunes.day + i),
            ),
          ),
      ],
    );
  }

  Widget _chip(BuildContext context, ColorScheme colores, CitaDetalle d) {
    final est = d.cita.estado;
    final sig = d.cita.id == siguienteId;
    final color = _colorTexto(colores, est);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: _colorFondo(colores, est),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: sig
              ? BorderSide(color: colores.onPrimaryContainer, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onCita(d),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                if (est == EstadoCita.completada)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: PalomitaAnimada(
                      tamano: 12,
                      color: _verde(colores),
                      animar: animarCheck.contains(d.cita.id),
                    ),
                  ),
                // Chip chico: solo el avatar, sin etiqueta.
                if (d.esInvitado)
                  const Padding(
                    padding: EdgeInsets.only(right: 3),
                    child: AvatarInvitado(tamano: 14),
                  ),
                Expanded(
                  child: Text(
                    '${hora(d.cita.inicio)} ${d.nombre}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                      fontWeight: sig ? FontWeight.w800 : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _columna(
    BuildContext context,
    ColorScheme colores,
    DateTime hoy,
    DateTime dia,
  ) {
    final citas = datos.citas
        .where(
          (d) =>
              d.cita.estado != EstadoCita.cancelada &&
              _soloFecha(d.cita.inicio) == dia,
        )
        .toList();
    final esHoy = dia == hoy;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: lineaTenue(colores))),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => onDia(dia),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: esHoy ? colores.secondaryContainer : null,
              child: Text(
                '${diaSemanaCorto(dia.weekday)} ${dia.day}',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: esHoy ? colores.onSecondaryContainer : null,
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            // Tocar el espacio vacío de la columna abre una cita nueva ese día.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onHueco(dia),
              child: ListView(
                padding: const EdgeInsets.all(3),
                children: [for (final d in citas) _chip(context, colores, d)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Semana en celular: los 7 días con su número de citas y, debajo, la lista de
// citas agrupada por día. Siete columnas no caben en una pantalla angosta.
class _ListaSemana extends StatefulWidget {
  const _ListaSemana({
    required this.lunes,
    required this.datos,
    required this.cargando,
    required this.animarCheck,
    required this.ahora,
    required this.senalHoy,
    required this.siguienteId,
    required this.onCita,
    required this.onDia,
  });

  final DateTime lunes;
  final _Datos datos;
  final bool cargando;
  final Set<int> animarCheck;
  final DateTime ahora;
  final int senalHoy;
  final int? siguienteId;
  final void Function(CitaDetalle) onCita;
  final void Function(DateTime) onDia;

  @override
  State<_ListaSemana> createState() => _ListaSemanaState();
}

class _ListaSemanaState extends State<_ListaSemana> {
  static const _letras = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  final _grupoHoy = GlobalKey();
  bool _posicionada = false;

  // Deja el día de hoy arriba: al abrir (con los datos ya cargados) y al tocar
  // "Hoy".
  void _irAHoy({bool animar = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destino = _grupoHoy.currentContext;
      if (!mounted || destino == null) return;
      Scrollable.ensureVisible(
        destino,
        duration: animar ? const Duration(milliseconds: 250) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void didUpdateWidget(_ListaSemana old) {
    super.didUpdateWidget(old);
    if (old.senalHoy != widget.senalHoy) _irAHoy(animar: true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_posicionada && !widget.cargando) {
      _posicionada = true;
      _irAHoy();
    }
    final hoy = _soloFecha(widget.ahora);
    final l = widget.lunes;
    final dias = [
      for (var i = 0; i < 7; i++) DateTime(l.year, l.month, l.day + i),
    ];
    final porDia = <DateTime, List<CitaDetalle>>{};
    for (final d in widget.datos.citas) {
      if (d.cita.estado == EstadoCita.cancelada) continue;
      (porDia[_soloFecha(d.cita.inicio)] ??= []).add(d);
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final (i, dia) in dias.indexed)
                Expanded(child: _dia(context, i, dia, dia == hoy, porDia[dia])),
            ],
          ),
        ),
        Expanded(
          child: widget.cargando
              ? const EsqueletoLista()
              : SingleChildScrollView(
                  // Lugar abajo para los botones flotantes.
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final dia in dias)
                        _grupo(context, dia, dia == hoy, porDia[dia] ?? []),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  String _cuantas(int n) => n == 0
      ? 'Sin citas'
      : n == 1
      ? '1 cita'
      : '$n citas';

  Widget _dia(
    BuildContext context,
    int i,
    DateTime dia,
    bool esHoy,
    List<CitaDetalle>? citas,
  ) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final color = esHoy ? e.onPrimary : e.onSurface;
    final n = citas?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        label:
            '${diaSemanaNombre(dia.weekday)} ${dia.day}'
            '${widget.cargando ? '' : ', ${_cuantas(n)}'}',
        excludeSemantics: true,
        child: Material(
          color: esHoy ? e.primary : e.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onDia(dia),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(
                    _letras[i],
                    style: tema.textTheme.labelMedium?.copyWith(color: color),
                  ),
                  Text(
                    '${dia.day}',
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  Text(
                    widget.cargando ? '' : (n == 0 ? '–' : '$n'),
                    style: tema.textTheme.labelMedium?.copyWith(
                      color: esHoy ? e.onPrimary : e.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _grupo(
    BuildContext context,
    DateTime dia,
    bool esHoy,
    List<CitaDetalle> citas,
  ) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final nombre = '${diaSemanaNombre(dia.weekday)} ${dia.day}';
    return Column(
      key: esHoy ? _grupoHoy : null,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => widget.onDia(dia),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    esHoy
                        ? 'Hoy, $nombre'
                        : '${nombre[0].toUpperCase()}${nombre.substring(1)}',
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  _cuantas(citas.length),
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: e.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final d in citas) _fila(context, d),
      ],
    );
  }

  Widget _fila(BuildContext context, CitaDetalle d) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final est = d.cita.estado;
    final sig = d.cita.id == widget.siguienteId;
    final texto = _colorTexto(c, est);
    final chico = tema.textTheme.bodyMedium?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: texto,
    );
    final negrita = chico?.copyWith(fontWeight: FontWeight.w800);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: _colorFondo(c, est),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: sig
              ? BorderSide(color: c.onPrimaryContainer, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onCita(d),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Text(hora(d.cita.inicio), style: negrita),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (d.esInvitado)
                        // La etiqueta solo si el ancho sobra (celular angosto,
                        // o con "Siguiente" a la derecha): si no, el avatar.
                        LayoutBuilder(
                          builder: (context, caja) => Row(
                            children: [
                              const AvatarInvitado(tamano: 20),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  d.nombre,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: negrita?.copyWith(fontSize: 15),
                                ),
                              ),
                              if (caja.maxWidth >= 200) ...[
                                const SizedBox(width: 8),
                                const EtiquetaInvitado(),
                              ],
                            ],
                          ),
                        )
                      else
                        Text(
                          d.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: negrita?.copyWith(fontSize: 15),
                        ),
                      TextoServicios(d.nombresServicios, style: chico),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (est == EstadoCita.completada)
                  PalomitaAnimada(
                    tamano: 18,
                    color: _verde(c),
                    animar: widget.animarCheck.contains(d.cita.id),
                  )
                else if (est == EstadoCita.noAsistio)
                  Text('No asistió', style: negrita)
                else if (sig)
                  Text('Siguiente', style: negrita),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
