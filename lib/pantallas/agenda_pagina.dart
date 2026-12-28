import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/citas_repo.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';
import '../widgets/texto_servicios.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/invitado.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/fila_animada.dart';
import '../widgets/forma_pantalla.dart';
import '../widgets/franja_dias.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import 'cita_detalle_pagina.dart';
import 'cita_formulario_pagina.dart';

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

// Citas del día elegido y resumen de los próximos 7 días. En celular, en vez del
// resumen, hay una franja con la semana del día elegido.
class AgendaPagina extends StatefulWidget {
  const AgendaPagina({super.key, required this.datos, this.reloj});

  final Datos datos;
  // Para pruebas; por defecto la hora real.
  final DateTime Function()? reloj;

  @override
  State<AgendaPagina> createState() => _AgendaPaginaState();
}

class _AgendaPaginaState extends State<AgendaPagina> {
  late DateTime _dia = _hoy();
  late DateTime _hoyVisto = _hoy();
  Timer? _timer;
  final _vistos = IdsVistos();
  final _animar = <Object>{};
  DateTime? _diaVisto;

  DateTime _hoy() => _soloFecha((widget.reloj ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _revisarDia());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // En celular es una pestaña que no se cierra: si cambia el día mientras se
  // veía hoy, pasa al nuevo.
  void _revisarDia() {
    final hoy = _hoy();
    if (hoy == _hoyVisto || !mounted || !esCelular(context)) return;
    setState(() {
      if (_dia == _hoyVisto) _dia = hoy;
      _hoyVisto = hoy;
    });
  }

  void _mover(int dias) =>
      setState(() => _dia = DateTime(_dia.year, _dia.month, _dia.day + dias));

  // Abre la semana en hoy si es la actual; si no, en su lunes.
  void _moverSemana(int semanas) {
    final lunes = lunesDe(_dia);
    final destino = DateTime(lunes.year, lunes.month, lunes.day + 7 * semanas);
    final hoy = _hoy();
    setState(() => _dia = lunesDe(hoy) == destino ? hoy : destino);
  }

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(2020),
      lastDate: DateTime(_hoy().year + 2, 12, 31),
    );
    if (f != null) setState(() => _dia = _soloFecha(f));
  }

  void _verCita(CitaDetalle d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CitaDetallePagina(datos: widget.datos, citaId: d.cita.id),
      ),
    );
  }

  void _nuevaCita() {
    final hoy = _hoy();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CitaFormularioPagina(
          datos: widget.datos,
          fechaInicial: _dia.isBefore(hoy) ? hoy : _dia,
        ),
      ),
    );
  }

  // Con [semana], las flechas y el texto son de la semana y no del día.
  Widget _encabezado({required bool celular, bool semana = false}) {
    return Row(
      children: [
        IconButton(
          tooltip: semana ? 'Semana anterior' : 'Día anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => semana ? _moverSemana(-1) : _mover(-1),
        ),
        Expanded(
          child: InkWell(
            onTap: _elegirFecha,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                semana
                    ? rangoSemana(lunesDe(_dia), _hoy())
                    : celular
                    ? fechaSinAnio(_dia, _hoy())
                    : fechaLarga(_dia),
                textAlign: TextAlign.center,
                style: celular
                    ? Theme.of(context).textTheme.titleMedium
                    : Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: semana ? 'Semana siguiente' : 'Día siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => semana ? _moverSemana(1) : _mover(1),
        ),
        SizedBox(width: celular ? 4 : 8),
        OutlinedButton(
          onPressed: () => setState(() => _dia = _hoy()),
          child: const Text('Hoy'),
        ),
      ],
    );
  }

  Widget _listaDia({required bool celular}) {
    final fin = DateTime(_dia.year, _dia.month, _dia.day + 1);
    return StreamBuilder<List<CitaDetalle>>(
      // Al cambiar de día no deja ver un momento las citas del anterior.
      key: celular ? ValueKey(_dia) : null,
      stream: widget.datos.citas.verCitasEntre(_dia, fin),
      builder: (context, snapshot) {
        if (cargando(snapshot)) return const EsqueletoLista();
        if (snapshot.hasError && !snapshot.hasData) {
          return ErrorCarga(error: snapshot.error!, datos: widget.datos);
        }
        final citas = snapshot.data ?? [];
        // Al cambiar de día, el primer lote de ese día no se anima.
        if (_diaVisto != _dia) {
          _diaVisto = _dia;
          _vistos.reiniciar();
          _animar.clear();
        }
        _animar.addAll(_vistos.registrar(citas.map((d) => d.cita.id)));
        if (citas.isEmpty) {
          final vacio = EstadoVacio(
            icono: Icons.event_available,
            titulo: 'No hay citas este día.',
            // En celular basta el botón flotante.
            accion: celular ? null : 'Nueva cita',
            onAccion: _nuevaCita,
          );
          // Un celular acostado puede no tener alto para todo.
          return celular
              ? Center(child: SingleChildScrollView(child: vacio))
              : vacio;
        }
        return ListView.separated(
          padding: rellenoLista(),
          itemCount: citas.length,
          separatorBuilder: (_, _) => const SizedBox(height: separacionFilas),
          itemBuilder: (context, i) {
            final d = citas[i];
            final cancelada = d.cita.estado == EstadoCita.cancelada;
            return FilaAnimada(
              key: ValueKey(d.cita.id),
              animarEntrada: _animar.contains(d.cita.id),
              child: FilaTarjeta(
                inicio: d.esInvitado
                    ? const AvatarInvitado(tamano: 40)
                    : AvatarIniciales(nombre: d.nombre, tamano: 40),
                titulo:
                    '${hora(d.cita.inicio)} – ${hora(d.cita.fin)}  ·  ${d.nombre}',
                etiqueta: d.esInvitado ? const EtiquetaInvitado() : null,
                subtituloWidget: TextoServicios(
                  d.nombresServicios,
                  maxLines: 2,
                  sufijo: ' · ${d.cita.estado.etiqueta}',
                ),
                tachado: cancelada,
                atenuado: cancelada,
                onTap: () => _verCita(d),
              ),
            );
          },
        );
      },
    );
  }

  Widget _proximos() {
    final hoy = _hoy();
    final hasta = DateTime(hoy.year, hoy.month, hoy.day + 7);
    return StreamBuilder<List<CitaDetalle>>(
      stream: widget.datos.citas.verCitasEntre(hoy, hasta),
      builder: (context, snapshot) {
        final esperando = cargando(snapshot);
        final conError = snapshot.hasError && !snapshot.hasData;
        final citas = (snapshot.data ?? [])
            .where((d) => d.cita.estado == EstadoCita.programada)
            .toList();
        return ListView(
          shrinkWrap: true,
          physics: const ClampingScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Próximos 7 días',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (esperando)
              const EsqueletoLista(filas: 7, avatar: false)
            else if (conError)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ErrorCarga(
                  error: snapshot.error!,
                  datos: widget.datos,
                  compacto: true,
                ),
              )
            else
              for (var i = 0; i < 7; i++)
                _diaResumen(DateTime(hoy.year, hoy.month, hoy.day + i), citas),
          ],
        );
      },
    );
  }

  Widget _diaResumen(DateTime dia, List<CitaDetalle> todas) {
    final n = todas.where((d) => _soloFecha(d.cita.inicio) == dia).length;
    return ListTile(
      selected: dia == _dia,
      title: Text(fechaConDia(dia)),
      trailing: Text(n == 0 ? 'Sin citas' : (n == 1 ? '1 cita' : '$n citas')),
      onTap: () => setState(() => _dia = dia),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.citas,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: Row(
            children: [
              Hero(
                tag: 'seccion-citas',
                child: IconoRedondeado(
                  icono: esCelular(context) ? Icons.list_alt : Icons.event_note,
                  tamano: 36,
                  suave: true,
                ),
              ),
              const SizedBox(width: 12),
              const Text('Citas'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _nuevaCita,
          icon: const Icon(Icons.add),
          label: const Text('Nueva cita'),
        ),
        body: LayoutBuilder(
          builder: (context, c) {
            if (esCelular(context)) {
              // Acostado la franja no cabe: las flechas mueven de día.
              final franja = c.maxHeight >= 300;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 12, 6),
                    child: _encabezado(celular: true, semana: franja),
                  ),
                  if (franja) ...[
                    FranjaDias(
                      datos: widget.datos,
                      hoy: _hoy(),
                      elegido: _dia,
                      alElegir: (d) => setState(() => _dia = d),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          fechaSinAnio(_dia, _hoy()),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                  Expanded(child: _listaDia(celular: true)),
                ],
              );
            }
            final ancho = c.maxWidth >= 800;
            final principal = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: _encabezado(celular: false),
                ),
                const Divider(height: 1),
                Expanded(child: _listaDia(celular: false)),
              ],
            );
            if (ancho) {
              return Row(
                children: [
                  Expanded(child: principal),
                  const VerticalDivider(width: 1),
                  SizedBox(width: 340, child: _proximos()),
                ],
              );
            }
            return Column(
              children: [
                Expanded(flex: 3, child: principal),
                const Divider(height: 1),
                Expanded(flex: 2, child: _proximos()),
              ],
            );
          },
        ),
      ),
    );
  }
}
