import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/ajustes_respaldo.dart';
import '../datos/base_de_datos.dart';
import '../logica/formato.dart';
import '../widgets/error_carga.dart';
import '../widgets/esqueleto.dart';
import '../widgets/guardado.dart';
import '../widgets/barra_lateral.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/mensajes.dart';

const _nombresDias = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];
const _inicioPorDefecto = 9 * 60;
const _finPorDefecto = 21 * 60;

// Configuración de la jornada laboral de cada día de la semana.
class HorarioPagina extends StatelessWidget {
  const HorarioPagina({super.key, required this.datos});

  final Datos datos;

  void _aviso(BuildContext context, String texto) {
    mostrarMensaje(context, texto);
  }

  Future<TimeOfDay?> _pedirHora(
    BuildContext context,
    int minutos,
    String ayuda,
  ) {
    return showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60),
      helpText: ayuda,
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: hijo!,
      ),
    );
  }

  Future<void> _guardar(
    BuildContext context, {
    required int dia,
    required bool abierto,
    required int inicio,
    required int fin,
  }) async {
    if (abierto && fin <= inicio) {
      _aviso(context, 'La hora de fin debe ser después de la de inicio');
      return;
    }
    await intentarGuardar(context, () async {
      await datos.horarios.guardarHorarioDia(
        diaSemana: dia,
        abierto: abierto,
        inicioMinutos: inicio,
        finMinutos: fin,
      );
      if (!datos.enNube) await reprogramarRecordatorio(datos.baseLocal);
    });
  }

  Future<void> _cambiarHora(
    BuildContext context,
    HorarioDia h, {
    required bool esInicio,
  }) async {
    final actual = esInicio ? h.horaInicioMinutos : h.horaFinMinutos;
    final hora = await _pedirHora(
      context,
      actual,
      esInicio ? 'Hora de inicio' : 'Hora de fin',
    );
    if (hora == null || !context.mounted) return;
    final nuevo = hora.hour * 60 + hora.minute;
    await _guardar(
      context,
      dia: h.diaSemana,
      abierto: true,
      inicio: esInicio ? nuevo : h.horaInicioMinutos,
      fin: esInicio ? h.horaFinMinutos : nuevo,
    );
  }

  Future<void> _aplicarATodos(BuildContext context) async {
    final inicio = await _pedirHora(
      context,
      _inicioPorDefecto,
      'Hora de inicio para todos los días',
    );
    if (inicio == null || !context.mounted) return;
    final fin = await _pedirHora(
      context,
      _finPorDefecto,
      'Hora de fin para todos los días',
    );
    if (fin == null || !context.mounted) return;
    final ini = inicio.hour * 60 + inicio.minute;
    final fi = fin.hour * 60 + fin.minute;
    if (fi <= ini) {
      _aviso(context, 'La hora de fin debe ser después de la de inicio');
      return;
    }
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aplicar a todos los días'),
        content: Text(
          'Los 7 días quedarán abiertos de ${horaMinutos(ini)} a ${horaMinutos(fi)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    // ignore: use_build_context_synchronously
    await intentarGuardar(context, () async {
      await datos.horarios.aplicarATodosLosDias(
        inicioMinutos: ini,
        finMinutos: fi,
      );
      if (!datos.enNube) await reprogramarRecordatorio(datos.baseLocal);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ConBarraLateral(
      datos: datos,
      seccion: Seccion.jornada,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !usaBarraLateral(context),
          title: const Row(
            children: [
              Hero(
                tag: 'seccion-jornada',
                child: IconoRedondeado(
                  icono: Icons.schedule,
                  tamano: 36,
                  suave: true,
                ),
              ),
              SizedBox(width: 12),
              Text('Jornada laboral'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: StreamBuilder<List<HorarioDia>>(
              stream: datos.horarios.verHorarios(),
              builder: (context, snapshot) {
                if (cargando(snapshot)) return const EsqueletoLista(filas: 7);
                if (snapshot.hasError && !snapshot.hasData) {
                  return ErrorCarga(error: snapshot.error!, datos: datos);
                }
                final porDia = {
                  for (final h in snapshot.data ?? <HorarioDia>[])
                    h.diaSemana: h,
                };
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Los días sin jornada se consideran cerrados. '
                      'Para apartar tiempo (comida, vacaciones) usa Bloqueos.',
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => _aplicarATodos(context),
                        icon: const Icon(Icons.copy_all),
                        label: const Text('Aplicar a todos los días'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var dia = 1; dia <= 7; dia++)
                      _fila(context, dia, porDia[dia]),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, int dia, HorarioDia? h) {
    final abierto = h?.abierto ?? false;
    final inicio = h?.horaInicioMinutos ?? _inicioPorDefecto;
    final fin = h?.horaFinMinutos ?? _finPorDefecto;
    final estado = [
      SizedBox(width: 110, child: Text(_nombresDias[dia - 1])),
      Switch(
        value: abierto,
        onChanged: (v) =>
            _guardar(context, dia: dia, abierto: v, inicio: inicio, fin: fin),
      ),
      const SizedBox(width: 8),
      Text(abierto ? 'Abierto' : 'Cerrado'),
    ];
    final horas = [
      if (abierto) ...[
        OutlinedButton(
          onPressed: () => _cambiarHora(context, h!, esInicio: true),
          child: Text(horaMinutos(inicio)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('a'),
        ),
        OutlinedButton(
          onPressed: () => _cambiarHora(context, h!, esInicio: false),
          child: Text(horaMinutos(fin)),
        ),
      ],
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: LayoutBuilder(
          builder: (context, c) {
            // En celular las horas no caben junto al día: bajan de renglón.
            if (c.maxWidth < 480) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: estado),
                  if (abierto)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 8),
                      child: Row(children: horas),
                    ),
                ],
              );
            }
            return Row(
              children: [...estado, if (abierto) const Spacer(), ...horas],
            );
          },
        ),
      ),
    );
  }
}
