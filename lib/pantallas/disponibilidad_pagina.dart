import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/base_de_datos.dart';
import '../logica/formato.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';

// Consulta de horas libres según servicio y fecha (solo lectura por ahora).
class DisponibilidadPagina extends StatefulWidget {
  const DisponibilidadPagina({super.key, required this.datos});

  final Datos datos;

  @override
  State<DisponibilidadPagina> createState() => _DisponibilidadPaginaState();
}

class _DisponibilidadPaginaState extends State<DisponibilidadPagina> {
  late Future<List<Servicio>> _servicios = widget.datos.servicios
      .leerServiciosActivos();
  late final DateTime _hoy = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  late DateTime _fecha = _hoy;
  int? _servicioId;

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: _hoy,
      lastDate: DateTime(_hoy.year + 1, _hoy.month, _hoy.day),
    );
    if (f != null) setState(() => _fecha = f);
  }

  Future<({bool abierto, List<DateTime> horas})> _calcular(
    Servicio servicio,
  ) async {
    final horario = await widget.datos.horarios.leerHorarioDia(_fecha.weekday);
    final horas = await widget.datos.citas.horasDisponibles(
      fecha: _fecha,
      duracionMinutos: servicio.duracionMinutos,
    );
    return (abierto: horario?.abierto ?? false, horas: horas);
  }

  Widget _resultado(Servicio servicio) {
    return FutureBuilder<({bool abierto, List<DateTime> horas})>(
      key: ValueKey('${servicio.id}-$_fecha'),
      future: _calcular(servicio),
      builder: (context, snapshot) {
        if (cargando(snapshot)) return const EsqueletoTarjeta(alto: 56);
        if (snapshot.hasError) {
          // Al reintentar, el setState recrea el Future de esta tarjeta.
          return ErrorCarga(
            error: snapshot.error!,
            datos: widget.datos,
            compacto: true,
            alReintentar: () => setState(() {}),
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
          return const Text('No hay horas libres ese día para este servicio.');
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final h in horas) Chip(label: Text(hora(h)))],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConBarraLateral(
      datos: widget.datos,
      seccion: Seccion.disponibilidad,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-disponibilidad',
                child: IconoRedondeado(
                  icono: Icons.event_available,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Horas disponibles'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: FutureBuilder<List<Servicio>>(
              future: _servicios,
              builder: (context, snapshot) {
                if (cargando(snapshot)) {
                  return const EsqueletoLista(filas: 3, avatar: false);
                }
                if (snapshot.hasError) {
                  return ErrorCarga(
                    error: snapshot.error!,
                    datos: widget.datos,
                    alReintentar: () => setState(() {
                      _servicios = widget.datos.servicios
                          .leerServiciosActivos();
                    }),
                  );
                }
                if (!snapshot.hasData) return const SizedBox.shrink();
                final servicios = snapshot.data!;
                if (servicios.isEmpty) {
                  return const Center(
                    child: Text('Primero agrega un servicio.'),
                  );
                }
                final servicio = servicios.firstWhere(
                  (s) => s.id == _servicioId,
                  orElse: () => servicios.first,
                );
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: servicio.id,
                      // Un nombre largo se corta en vez de salirse.
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Servicio'),
                      items: [
                        for (final s in servicios)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              '${s.nombre} · ${s.duracionMinutos} min',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _servicioId = v),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      leading: const Icon(Icons.event),
                      title: const Text('Fecha'),
                      subtitle: Text(fechaConDia(_fecha)),
                      onTap: _elegirFecha,
                    ),
                    const SizedBox(height: 16),
                    _resultado(servicio),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
