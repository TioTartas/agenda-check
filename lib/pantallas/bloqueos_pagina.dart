import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../logica/formato.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_animada.dart';
import '../widgets/guardado.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/hoja_inferior.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';

const _letrasDias = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

// Texto de la fecha de un bloqueo: "lun 07/12/2026".
String textoFechaBloqueo(Bloqueo b) => fechaConDia(b.inicio);

// Texto de las horas de un bloqueo: "10:00 – 11:00", "Todo el día" o "07/12 – 11/12".
String textoHorasBloqueo(Bloqueo b) {
  final mismoDia =
      _soloFecha(b.inicio) == _soloFecha(b.fin) ||
      (b.fin.hour == 0 &&
          b.fin.minute == 0 &&
          _soloFecha(b.fin) ==
              DateTime(b.inicio.year, b.inicio.month, b.inicio.day + 1));
  if (b.todoElDia) {
    final ultimo = DateTime(b.fin.year, b.fin.month, b.fin.day - 1);
    if (_soloFecha(ultimo) == _soloFecha(b.inicio)) return 'Todo el día';
    return '${diaMes(b.inicio)} – ${diaMes(ultimo)}';
  }
  if (mismoDia && _soloFecha(b.inicio) == _soloFecha(b.fin)) {
    return '${hora(b.inicio)} – ${hora(b.fin)}';
  }
  if (b.fin.hour == 0 && b.fin.minute == 0 && mismoDia) {
    return '${hora(b.inicio)} – 24:00';
  }
  return '${diaMes(b.inicio)} ${hora(b.inicio)} – ${diaMes(b.fin)} ${hora(b.fin)}';
}

// Lista de bloqueos desde hoy en adelante.
class BloqueosPagina extends StatefulWidget {
  const BloqueosPagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<BloqueosPagina> createState() => _BloqueosPaginaState();
}

class _BloqueosPaginaState extends State<BloqueosPagina> {
  final _vistos = IdsVistos();
  final _animar = <Object>{};
  final _claves = <int, GlobalKey<FilaAnimadaState>>{};
  List<Bloqueo> _actuales = const [];

  // Anima la salida de las filas con los [ids] dados.
  Future<void> _salir(Iterable<int> ids) => Future.wait([
    for (final id in ids)
      if (_claves[id]?.currentState case final fila?) fila.salir(),
  ]);

  // Si el borrado falla, las filas que ya habían salido vuelven a verse.
  Future<void> _volver(Iterable<int> ids) => Future.wait([
    for (final id in ids)
      if (_claves[id]?.currentState case final fila?) fila.volver(),
  ]);

  // Anima la salida de [ids], ejecuta [borrar] y, si falla, las devuelve a la
  // lista y muestra el mensaje.
  Future<void> _borrarAnimado(
    List<int> ids,
    Future<void> Function() borrar,
  ) async {
    await _salir(ids);
    // El borrado ya confirmado se ejecuta aunque la pantalla se haya cerrado;
    // solo el aviso de error y devolver las filas dependen de seguir montada.
    try {
      await borrar();
    } catch (e) {
      if (!mounted) return;
      mostrarMensaje(
        context,
        textoErrorGuardado(
          e,
          generico: 'No se pudo borrar el bloqueo. Inténtalo de nuevo.',
        ),
        error: true,
      );
      await _volver(ids);
    }
  }

  Future<void> _borrar(Bloqueo b) async {
    final datos = widget.datos;
    if (b.serieId == null) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Borrar este bloqueo?'),
          content: Text('${textoFechaBloqueo(b)} · ${textoHorasBloqueo(b)}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Borrar'),
            ),
          ],
        ),
      );
      if (confirmar != true || !mounted) return;
      await _borrarAnimado([b.id], () => datos.bloqueos.borrarBloqueo(b.id));
      return;
    }

    final opcion = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Este bloqueo se repite'),
        content: Text('${textoFechaBloqueo(b)} · ${textoHorasBloqueo(b)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancelar'),
            child: const Text('Cancelar'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, 'uno'),
            child: const Text('Solo este día'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'serie'),
            child: const Text('Este y los siguientes de la serie'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (opcion == 'uno') {
      await _borrarAnimado([b.id], () => datos.bloqueos.borrarBloqueo(b.id));
    } else if (opcion == 'serie') {
      await _borrarAnimado([
        for (final x in _actuales)
          if (x.serieId == b.serieId && !x.inicio.isBefore(b.inicio)) x.id,
      ], () => datos.bloqueos.borrarSerieDesde(b.serieId!, b.inicio));
    }
  }

  Future<void> _nuevo() async {
    final mensaje = await abrirHoja<String>(
      context,
      titulo: 'Nuevo bloqueo',
      alta: true,
      contenido: (ctx) => BloqueoFormulario(
        datos: widget.datos,
        alTerminar: (m) => Navigator.pop(ctx, m ?? ''),
      ),
    );
    if (mensaje != null && mensaje.isNotEmpty && mounted) {
      mostrarMensaje(context, mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final hoy = _soloFecha(DateTime.now());
    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.bloqueos,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-bloqueos',
                child: IconoRedondeado(
                  icono: Icons.block,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Bloqueos'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _nuevo,
          icon: const Icon(Icons.add),
          label: const Text('Nuevo bloqueo'),
        ),
        body: StreamBuilder<List<Bloqueo>>(
          stream: datos.bloqueos.verBloqueosDesde(hoy),
          builder: (context, snapshot) {
            if (cargando(snapshot)) return const EsqueletoLista();
            if (snapshot.hasError && !snapshot.hasData) {
              return ErrorCarga(error: snapshot.error!, datos: datos);
            }
            final bloqueos = snapshot.data ?? [];
            _actuales = bloqueos;
            _animar.addAll(_vistos.registrar(bloqueos.map((b) => b.id)));
            final ids = {for (final b in bloqueos) b.id};
            _claves.removeWhere((id, _) => !ids.contains(id));
            if (bloqueos.isEmpty) {
              return EstadoVacio(
                icono: Icons.event_busy,
                titulo: 'No hay bloqueos',
                texto: 'Bloquea horas de comida, días libres o vacaciones para que no se agenden citas.',
                accion: 'Agregar bloqueo',
                onAccion: _nuevo,
              );
            }
            return ListView.separated(
              padding: rellenoLista(),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: separacionFilas),
              itemCount: bloqueos.length,
              itemBuilder: (context, i) {
                final b = bloqueos[i];
                return FilaAnimada(
                  key: _claves.putIfAbsent(
                    b.id,
                    GlobalKey<FilaAnimadaState>.new,
                  ),
                  animarEntrada: _animar.contains(b.id),
                  child: FilaTarjeta(
                    inicio: IconoRedondeado(
                      icono: b.serieId != null ? Icons.repeat : Icons.block,
                      tamano: 40,
                      suave: true,
                    ),
                    titulo:
                        '${textoFechaBloqueo(b)}  ·  ${textoHorasBloqueo(b)}',
                    subtitulo: b.motivo,
                    fin: IconButton(
                      tooltip: 'Borrar',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _borrar(b),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// Formulario (contenido de una hoja) para crear un bloqueo suelto o una serie
// repetida. [alTerminar] cierra la hoja, con un mensaje opcional.
class BloqueoFormulario extends StatefulWidget {
  const BloqueoFormulario({
    super.key,
    required this.datos,
    required this.alTerminar,
  });

  final Datos datos;
  final void Function(String? mensaje) alTerminar;

  @override
  State<BloqueoFormulario> createState() => _BloqueoFormularioState();
}

class _BloqueoFormularioState extends State<BloqueoFormulario>
    with GuardadoEnCurso {
  static const _motivosRapidos = ['Vacaciones', 'Comida', 'Cita personal'];

  final _motivo = TextEditingController();
  late final DateTime _hoy = _soloFecha(DateTime.now());
  late DateTime _fechaInicio = _hoy;
  DateTime? _fechaFin; // solo para "Todo el día" (varios días)
  bool _todoElDia = false;
  TimeOfDay _horaInicio = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _horaFin = const TimeOfDay(hour: 11, minute: 0);
  bool _repetir = false;
  late final Set<int> _dias = {_hoy.weekday};
  DateTime? _repetirHasta;
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<DateTime?> _elegirFecha(
    DateTime inicial,
    DateTime primera,
    DateTime ultima,
  ) {
    return showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: primera,
      lastDate: ultima,
    );
  }

  Future<TimeOfDay?> _elegirHora(TimeOfDay inicial) {
    return showTimePicker(
      context: context,
      initialTime: inicial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  Future<void> _cambiarFechaInicio() async {
    final f = await _elegirFecha(_fechaInicio, _hoy, DateTime(_hoy.year + 5));
    if (f == null) return;
    setState(() {
      _fechaInicio = f;
      if (_fechaFin != null && _fechaFin!.isBefore(f)) _fechaFin = null;
      if (_repetirHasta != null && _repetirHasta!.isBefore(f)) {
        _repetirHasta = null;
      }
      if (!_repetir) {
        _dias
          ..clear()
          ..add(f.weekday);
      }
    });
  }

  Future<void> _cambiarFechaFin() async {
    final f = await _elegirFecha(
      _fechaFin ?? _fechaInicio,
      _fechaInicio,
      DateTime(_hoy.year + 5),
    );
    if (f != null) setState(() => _fechaFin = f);
  }

  Future<void> _cambiarRepetirHasta() async {
    final maximo = DateTime(
      _fechaInicio.year + 1,
      _fechaInicio.month,
      _fechaInicio.day,
    );
    final f = await _elegirFecha(
      _repetirHasta ?? _fechaInicio,
      _fechaInicio,
      maximo,
    );
    if (f != null) setState(() => _repetirHasta = f);
  }

  int _minutos(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _guardar() async {
    final motivo = _motivo.text.trim();
    String? error;
    if (!_todoElDia && _minutos(_horaFin) <= _minutos(_horaInicio)) {
      error = 'La hora de fin debe ser después de la hora de inicio.';
    } else if (_repetir && !_todoElDia) {
      final maximo = DateTime(
        _fechaInicio.year + 1,
        _fechaInicio.month,
        _fechaInicio.day,
      );
      if (_dias.isEmpty) {
        error = 'Elige al menos un día de la semana para repetir.';
      } else if (_repetirHasta == null) {
        error = 'Elige hasta qué fecha se repite.';
      } else if (_repetirHasta!.isBefore(_fechaInicio)) {
        error = 'La fecha "Repetir hasta" no puede ser antes de la fecha del bloqueo.';
      } else if (_repetirHasta!.isAfter(maximo)) {
        error = 'Solo se puede repetir hasta 1 año.';
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    if (_repetir && !_todoElDia) {
      var n = 0;
      final ok = await guardarSeguro(() async {
        n = await widget.datos.bloqueos.crearSerieBloqueos(
          desde: _fechaInicio,
          hasta: _repetirHasta!,
          diasSemana: _dias,
          inicioMinutos: _minutos(_horaInicio),
          finMinutos: _minutos(_horaFin),
          motivo: motivo,
        );
      });
      if (!ok || !mounted) return;
      if (n == 0) {
        setState(
          () => _error = 'Ningún día elegido cae entre las fechas indicadas.',
        );
        return;
      }
      widget.alTerminar(
        n == 1 ? 'Se creó 1 bloqueo' : 'Se crearon $n bloqueos',
      );
      return;
    } else {
      final d = _fechaInicio;
      final ok = await guardarSeguro(
        () => widget.datos.bloqueos.crearBloqueo(
          inicio: _todoElDia
              ? d
              : DateTime(
                  d.year,
                  d.month,
                  d.day,
                  _horaInicio.hour,
                  _horaInicio.minute,
                ),
          fin: _todoElDia
              ? (_fechaFin ?? d)
              : DateTime(
                  d.year,
                  d.month,
                  d.day,
                  _horaFin.hour,
                  _horaFin.minute,
                ),
          motivo: motivo,
          todoElDia: _todoElDia,
        ),
      );
      if (!ok || !mounted) return;
    }
    widget.alTerminar(null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.event),
          title: const Text('Fecha'),
          subtitle: Text(fechaConDia(_fechaInicio)),
          onTap: _cambiarFechaInicio,
        ),
        CheckboxListTile(
          title: const Text('Todo el día'),
          value: _todoElDia,
          onChanged: (v) => setState(() {
            _todoElDia = v ?? false;
            if (_todoElDia) _repetir = false;
          }),
        ),
        if (_todoElDia)
          ListTile(
            leading: const Icon(Icons.event_available),
            title: const Text('Hasta el día (opcional, para varios días)'),
            subtitle: Text(
              _fechaFin == null ? 'Solo ese día' : fechaConDia(_fechaFin!),
            ),
            trailing: _fechaFin == null
                ? null
                : IconButton(
                    tooltip: 'Quitar',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _fechaFin = null),
                  ),
            onTap: _cambiarFechaFin,
          )
        else
          Row(
            children: [
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Hora de inicio'),
                  subtitle: Text(horaMinutos(_minutos(_horaInicio))),
                  onTap: () async {
                    final t = await _elegirHora(_horaInicio);
                    if (t != null) setState(() => _horaInicio = t);
                  },
                ),
              ),
              Expanded(
                child: ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Hora de fin'),
                  subtitle: Text(horaMinutos(_minutos(_horaFin))),
                  onTap: () async {
                    final t = await _elegirHora(_horaFin);
                    if (t != null) setState(() => _horaFin = t);
                  },
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final m in _motivosRapidos)
              ChoiceChip(
                label: Text(m),
                selected: _motivo.text == m,
                onSelected: (_) => setState(() => _motivo.text = m),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _motivo,
          onSubmitted: alEnter(_guardar),
          decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          title: const Text('Repetir'),
          subtitle: _todoElDia
              ? const Text('No disponible con "Todo el día"')
              : null,
          value: _repetir,
          onChanged: _todoElDia
              ? null
              : (v) => setState(() {
                  _repetir = v ?? false;
                  if (_repetir && _dias.isEmpty) {
                    _dias.add(_fechaInicio.weekday);
                  }
                }),
        ),
        if (_repetir) ...[
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 7; i++)
                FilterChip(
                  label: Text(_letrasDias[i]),
                  selected: _dias.contains(i + 1),
                  onSelected: (s) => setState(() {
                    if (s) {
                      _dias.add(i + 1);
                    } else {
                      _dias.remove(i + 1);
                    }
                  }),
                ),
            ],
          ),
          ListTile(
            leading: const Icon(Icons.event_repeat),
            title: const Text('Repetir hasta (máximo 1 año)'),
            subtitle: Text(
              _repetirHasta == null
                  ? 'Elige una fecha'
                  : fechaConDia(_repetirHasta!),
            ),
            onTap: _cambiarRepetirHasta,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: guardando ? null : _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
