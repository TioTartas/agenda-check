import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/citas_repo.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';
import '../widgets/texto_servicios.dart';
import '../widgets/avatar_iniciales.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/estado_vacio.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/fila_animada.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import 'cita_detalle_pagina.dart';
import 'cita_formulario_pagina.dart';

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

// Agenda: citas del día elegido y resumen de los próximos 7 días.
class AgendaPagina extends StatefulWidget {
  const AgendaPagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<AgendaPagina> createState() => _AgendaPaginaState();
}

class _AgendaPaginaState extends State<AgendaPagina> {
  late DateTime _dia = _soloFecha(DateTime.now());
  final _vistos = IdsVistos();
  final _animar = <Object>{};
  DateTime? _diaVisto;

  void _mover(int dias) =>
      setState(() => _dia = DateTime(_dia.year, _dia.month, _dia.day + dias));

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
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
    final hoy = _soloFecha(DateTime.now());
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

  Widget _encabezado() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Día anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _mover(-1),
        ),
        Expanded(
          child: InkWell(
            onTap: _elegirFecha,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                fechaLarga(_dia),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Día siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => _mover(1),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () => setState(() => _dia = _soloFecha(DateTime.now())),
          child: const Text('Hoy'),
        ),
      ],
    );
  }

  Widget _listaDia() {
    final fin = DateTime(_dia.year, _dia.month, _dia.day + 1);
    return StreamBuilder<List<CitaDetalle>>(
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
          return EstadoVacio(
            icono: Icons.event_available,
            titulo: 'No hay citas este día.',
            accion: 'Nueva cita',
            onAccion: _nuevaCita,
          );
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
                inicio: AvatarIniciales(nombre: d.cliente.nombre, tamano: 40),
                titulo:
                    '${hora(d.cita.inicio)} – ${hora(d.cita.fin)}  ·  ${d.cliente.nombre}',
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
    final hoy = _soloFecha(DateTime.now());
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
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-citas',
                child: IconoRedondeado(
                  icono: Icons.event_note,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Citas'),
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
            final ancho = c.maxWidth >= 800;
            final principal = Column(
              children: [
                Padding(padding: const EdgeInsets.all(8), child: _encabezado()),
                const Divider(height: 1),
                Expanded(child: _listaDia()),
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
