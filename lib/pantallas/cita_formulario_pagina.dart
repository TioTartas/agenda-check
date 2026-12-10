import 'package:drift/drift.dart' show OrderingTerm;
import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import '../datos/citas_repo.dart';
import '../datos/disponibilidad_repo.dart';
import '../logica/formato.dart';
import '../widgets/mensajes.dart';
import 'elegir_clienta_dialogo.dart';

// Formulario para crear una cita o reprogramar una existente.
class CitaFormularioPagina extends StatefulWidget {
  const CitaFormularioPagina({
    super.key,
    required this.bd,
    this.fechaInicial,
    this.reprogramar,
    this.horaInicial,
  });

  final BaseDeDatos bd;
  final DateTime? fechaInicial;
  final CitaDetalle? reprogramar;
  // Hora sugerida (solo se usan hora y minuto; el día es [fechaInicial]).
  // Al cargar las horas libres del servicio elegido se marca sola si cabe;
  // si no cabe se avisa. Se ignora al reprogramar.
  final DateTime? horaInicial;

  @override
  State<CitaFormularioPagina> createState() => _CitaFormularioPaginaState();
}

class _CitaFormularioPaginaState extends State<CitaFormularioPagina> {
  late final Future<List<Servicio>> _servicios =
      (widget.bd.select(widget.bd.servicios)
            ..where((t) => t.activo.equals(true))
            ..orderBy([(t) => OrderingTerm(expression: t.nombre)]))
          .get();
  final _notas = TextEditingController();
  late final DateTime _hoy = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  late DateTime _fecha;
  Clienta? _clienta;
  Servicio? _servicio;
  DateTime? _horaElegida;
  Future<({bool abierto, List<DateTime> horas})>? _horas;
  bool _guardando = false;
  bool _eligioAMano = false;
  String? _aviso;
  int _generacion = 0;

  bool get _reprogramando => widget.reprogramar != null;

  @override
  void initState() {
    super.initState();
    final r = widget.reprogramar;
    final base = r?.cita.inicio ?? widget.fechaInicial ?? _hoy;
    var f = DateTime(base.year, base.month, base.day);
    if (f.isBefore(_hoy)) f = _hoy;
    _fecha = f;
    if (r != null) {
      _clienta = r.clienta;
      _servicio = r.servicio;
      _recalcular();
    }
  }

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  int? get _duracion => _reprogramando
      ? widget.reprogramar!.cita.fin
            .difference(widget.reprogramar!.cita.inicio)
            .inMinutes
      : _servicio?.duracionMinutos;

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
      final horario = await (widget.bd.select(
        widget.bd.horariosBase,
      )..where((t) => t.diaSemana.equals(_fecha.weekday))).getSingleOrNull();
      final horas = await horasDisponibles(
        widget.bd,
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
            'A las ${hora(sugerida)} no cabe este servicio. Elige otra hora.';
      }
    });
  }

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: _hoy,
      lastDate: DateTime(_hoy.year + 1, _hoy.month, _hoy.day),
    );
    if (f != null) {
      setState(() {
        _fecha = f;
        _recalcular();
      });
    }
  }

  Future<void> _elegirClienta() async {
    final c = await elegirClienta(context, widget.bd);
    if (c != null && mounted) setState(() => _clienta = c);
  }

  void _mensaje(String texto) {
    mostrarMensaje(context, texto);
  }

  Future<void> _guardar() async {
    final inicio = _horaElegida;
    if (inicio == null || _guardando) return;
    setState(() => _guardando = true);
    try {
      if (_reprogramando) {
        await reprogramarCita(widget.bd, widget.reprogramar!.cita.id, inicio);
      } else {
        await crearCita(
          widget.bd,
          clientaId: _clienta!.id,
          servicioId: _servicio!.id,
          inicio: inicio,
          notas: _notas.text,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      _mensaje('${e.message}');
      setState(() {
        _guardando = false;
        _recalcular();
      });
    }
  }

  Widget _horasWidget() {
    final futuro = _horas;
    if (futuro == null) return const SizedBox.shrink();
    return FutureBuilder<({bool abierto, List<DateTime> horas})>(
      future: futuro,
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final (:abierto, :horas) = snapshot.data!;
        if (!abierto) {
          return const Text(
            'Ese día no hay jornada laboral. Configúrala en Jornada laboral.',
          );
        }
        if (horas.isEmpty) {
          return const Text('No hay horas libres ese día para este servicio.');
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

  Widget _campoServicio(List<Servicio> servicios) {
    if (_reprogramando) {
      return ListTile(
        leading: const Icon(Icons.spa),
        title: const Text('Servicio'),
        subtitle: Text('${_servicio!.nombre} · $_duracion min'),
      );
    }
    if (servicios.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Primero registra un servicio en Servicios.'),
      );
    }
    return DropdownButtonFormField<int>(
      initialValue: _servicio?.id,
      decoration: const InputDecoration(labelText: 'Servicio'),
      items: [
        for (final s in servicios)
          DropdownMenuItem(
            value: s.id,
            child: Text('${s.nombre} · ${s.duracionMinutos} min'),
          ),
      ],
      onChanged: (v) => setState(() {
        _servicio = servicios.firstWhere((s) => s.id == v);
        _recalcular();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reprogramar;
    final puedeGuardar =
        _horaElegida != null &&
        _clienta != null &&
        _servicio != null &&
        !_guardando;
    return Scaffold(
      appBar: AppBar(
        title: Text(_reprogramando ? 'Reprogramar cita' : 'Nueva cita'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: FutureBuilder<List<Servicio>>(
            future: _servicios,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (r != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Ahora: ${fechaConDia(r.cita.inicio)} ${hora(r.cita.inicio)}',
                      ),
                    ),
                  if (_reprogramando)
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: const Text('Clienta'),
                      subtitle: Text(_clienta!.nombre),
                    )
                  else
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: const Text('Clienta'),
                      subtitle: Text(_clienta?.nombre ?? 'Elegir clienta'),
                      trailing: const Icon(Icons.arrow_drop_down),
                      onTap: _elegirClienta,
                    ),
                  const SizedBox(height: 8),
                  _campoServicio(snapshot.data!),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: const Icon(Icons.event),
                    title: const Text('Fecha'),
                    subtitle: Text(fechaConDia(_fecha)),
                    onTap: _elegirFecha,
                  ),
                  const SizedBox(height: 16),
                  _horasWidget(),
                  if (!_reprogramando) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _notas,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Notas (opcional)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: puedeGuardar ? _guardar : null,
                    child: Text(
                      _reprogramando ? 'Guardar cambio' : 'Guardar cita',
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
