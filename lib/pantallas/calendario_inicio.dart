import 'dart:async';

import 'package:drift/drift.dart'
    show OrderingTerm, ComparableExpr, BooleanExpressionOperators;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';
import '../logica/tema.dart';
import 'cita_detalle_pagina.dart';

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
  const CalendarioInicio({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<CalendarioInicio> createState() => _CalendarioInicioState();
}

class _CalendarioInicioState extends State<CalendarioInicio> {
  _Vista _vista = _Vista.dia;
  DateTime _fecha = _soloFecha(DateTime.now());

  void _mover(int sentido) {
    final dias = _vista == _Vista.dia ? sentido : 7 * sentido;
    setState(
      () => _fecha = DateTime(_fecha.year, _fecha.month, _fecha.day + dias),
    );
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

  Stream<_Datos> _flujo() {
    final bd = widget.bd;
    final desde = _vista == _Vista.dia ? _fecha : _lunesDe(_fecha);
    final desdeD = desde;
    final hastaD = DateTime(
      desde.year,
      desde.month,
      desde.day + (_vista == _Vista.dia ? 1 : 7),
    );
    final citas = verCitasEntre(bd, desdeD, hastaD);
    final bloqueos =
        (bd.select(bd.bloqueos)
              ..where(
                (t) =>
                    t.inicio.isSmallerThanValue(hastaD) &
                    t.fin.isBiggerThanValue(desdeD),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.inicio)]))
            .watch();
    final horarios = bd.select(bd.horariosBase).watch();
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
      _stream = _flujo();
      _streamVista = _vista;
      _streamFecha = clave;
    }
    return _stream!;
  }

  void _abrirCita(CitaDetalle d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CitaDetallePagina(bd: widget.bd, citaId: d.cita.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _encabezado(),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<_Datos>(
              stream: _obtenerFlujo(),
              builder: (context, snap) {
                final datos = snap.data ?? const _Datos([], [], []);
                if (_vista == _Vista.dia) {
                  return _VistaDia(
                    fecha: _fecha,
                    datos: datos,
                    onCita: _abrirCita,
                  );
                }
                return _VistaSemana(
                  lunes: _lunesDe(_fecha),
                  datos: datos,
                  onCita: _abrirCita,
                  onDia: (d) => setState(() {
                    _fecha = d;
                    _vista = _Vista.dia;
                  }),
                );
              },
            ),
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
          TextButton(
            onPressed: () =>
                setState(() => _fecha = _soloFecha(DateTime.now())),
            child: const Text('Hoy'),
          ),
          Expanded(
            child: Text(
              _titulo(),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // Pista gris rosado redondeada; las opciones van sin bordes (tema).
          DecoratedBox(
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: SegmentedButton<_Vista>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: _Vista.dia, label: Text('Día')),
                  ButtonSegment(value: _Vista.semana, label: Text('Semana')),
                ],
                selected: {_vista},
                onSelectionChanged: (s) => setState(() => _vista = s.first),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

Color _colorFondo(ColorScheme c, EstadoCita e) => switch (e) {
  EstadoCita.programada => c.primaryContainer,
  EstadoCita.completada => c.tertiaryContainer,
  _ => c.surfaceContainerHighest,
};

Color _colorTexto(ColorScheme c, EstadoCita e) => switch (e) {
  EstadoCita.programada => c.onPrimaryContainer,
  EstadoCita.completada => c.onTertiaryContainer,
  _ => c.onSurfaceVariant,
};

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
    required this.fecha,
    required this.datos,
    required this.onCita,
  });

  final DateTime fecha;
  final _Datos datos;
  final void Function(CitaDetalle) onCita;

  @override
  State<_VistaDia> createState() => _VistaDiaState();
}

class _VistaDiaState extends State<_VistaDia> {
  static const _alturaHora = 64.0;
  static const _anchoEje = 52.0;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final dia = widget.fecha;
    final h = _horarioDe(widget.datos.horarios, dia);
    final sinJornada =
        h == null || !h.abierto || h.horaFinMinutos <= h.horaInicioMinutos;
    var ini = sinJornada ? 9 * 60 : h.horaInicioMinutos;
    var fin = sinJornada ? 19 * 60 : h.horaFinMinutos;

    final citas = widget.datos.citas
        .where(
          (d) =>
              d.cita.estado != EstadoCita.cancelada &&
              _soloFecha(d.cita.inicio) == dia,
        )
        .toList();
    final bloqueos = widget.datos.bloqueos;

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
    final alto = horas * _alturaHora;
    final ahora = DateTime.now();
    final esHoy = _soloFecha(ahora) == dia;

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
              rayado: true,
            ),
          for (final d in citas)
            _bloque(
              y: y(_minutosDelDia(d.cita.inicio, dia)),
              yFin: y(_minutosDelDia(d.cita.fin, dia)),
              ancho: anchoBloques,
              color: _colorFondo(colores, d.cita.estado),
              onTap: () => widget.onCita(d),
              child: Text(
                '${hora(d.cita.inicio)} · ${d.clienta.nombre}\n${d.servicio.nombre}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: _colorTexto(colores, d.cita.estado)),
              ),
            ),
          if (esHoy)
            () {
              final m = ahora.hour * 60.0 + ahora.minute;
              if (m < ini || m > fin) return const SizedBox.shrink();
              return Positioned(
                left: _anchoEje - 4,
                right: 0,
                top: y(m),
                child: Container(height: 2, color: colores.error),
              );
            }(),
          if (citas.isEmpty)
            Positioned.fill(
              child: Center(
                child: Text(
                  'Sin citas',
                  style: TextStyle(color: colores.outline),
                ),
              ),
            ),
        ];

        return Column(
          children: [
            if (sinJornada)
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
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SizedBox(
                    width: double.infinity,
                    height: alto,
                    child: Stack(clipBehavior: Clip.none, children: hijos),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _bloque({
    required double y,
    required double yFin,
    required double ancho,
    required Color color,
    required Widget child,
    VoidCallback? onTap,
    bool rayado = false,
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
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: rayado
                  ? BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                          width: 3,
                        ),
                      ),
                    )
                  : null,
              child: child,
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
    required this.onCita,
    required this.onDia,
  });

  final DateTime lunes;
  final _Datos datos;
  final void Function(CitaDetalle) onCita;
  final void Function(DateTime) onDia;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final hoy = _soloFecha(DateTime.now());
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
            child: ListView(
              padding: const EdgeInsets.all(3),
              children: [
                for (final d in citas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Material(
                      color: _colorFondo(colores, d.cita.estado),
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onCita(d),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Text(
                            '${hora(d.cita.inicio)} ${d.clienta.nombre}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: _colorTexto(colores, d.cita.estado),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
