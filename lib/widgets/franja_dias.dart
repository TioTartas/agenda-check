import 'package:material_ui/material_ui.dart';

import '../datos/citas_repo.dart';
import '../datos/datos.dart';
import '../datos/tablas.dart';
import '../logica/formato.dart';

/// La semana (lunes a domingo) del día elegido en una fila, con las citas de
/// cada día. Las canceladas no cuentan.
class FranjaDias extends StatefulWidget {
  const FranjaDias({
    super.key,
    required this.datos,
    required this.hoy,
    required this.elegido,
    required this.alElegir,
  });

  final Datos datos;
  // Los dos a medianoche.
  final DateTime hoy;
  final DateTime elegido;
  final ValueChanged<DateTime> alElegir;

  @override
  State<FranjaDias> createState() => _FranjaDiasState();
}

class _FranjaDiasState extends State<FranjaDias> {
  // Se guarda para no repetir la consulta cada vez que se elige un día.
  late Stream<List<CitaDetalle>> _citas = _consultar();

  DateTime get _lunes => lunesDe(widget.elegido);

  DateTime _dia(int i) => DateTime(_lunes.year, _lunes.month, _lunes.day + i);

  Stream<List<CitaDetalle>> _consultar() =>
      widget.datos.citas.verCitasEntre(_dia(0), _dia(7));

  @override
  void didUpdateWidget(FranjaDias anterior) {
    super.didUpdateWidget(anterior);
    if (lunesDe(anterior.elegido) != _lunes || anterior.datos != widget.datos) {
      _citas = _consultar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CitaDetalle>>(
      // Otra semana empieza sin los datos de la anterior.
      key: ValueKey(_lunes),
      stream: _citas,
      builder: (context, snapshot) {
        // Sin datos (cargando o error) no se inventa un cero: la lista de
        // abajo ya muestra el error.
        final citas = snapshot.data
            ?.where((d) => d.cita.estado != EstadoCita.cancelada)
            .toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _Dia(
                    dia: _dia(i),
                    esHoy: _dia(i) == widget.hoy,
                    elegido: _dia(i) == widget.elegido,
                    citas: citas
                        ?.where((d) => soloFecha(d.cita.inicio) == _dia(i))
                        .length,
                    onTap: () => widget.alElegir(_dia(i)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Dia extends StatelessWidget {
  const _Dia({
    required this.dia,
    required this.esHoy,
    required this.elegido,
    required this.citas,
    required this.onTap,
  });

  final DateTime dia;
  final bool esHoy;
  final bool elegido;
  final int? citas; // null = todavía no se sabe
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final tinta = elegido ? e.onPrimary : e.onSurface;
    final suave = elegido ? e.onPrimary : e.onSurfaceVariant;
    final corto = diaSemanaCorto(dia.weekday);
    final n = citas;
    final cuantas = switch (n) {
      null => '',
      0 => ', sin citas',
      1 => ', 1 cita',
      _ => ', $n citas',
    };
    return Semantics(
      button: true,
      selected: elegido,
      label:
          '${esHoy ? 'Hoy, ' : ''}${diaSemanaNombre(dia.weekday)} '
          '${dia.day}$cuantas',
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: elegido ? e.primary : e.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 66,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        esHoy
                            ? 'Hoy'
                            : '${corto[0].toUpperCase()}${corto.substring(1)}',
                        style: tema.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: suave,
                        ),
                      ),
                      Text(
                        '${dia.day}',
                        style: tema.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: tinta,
                        ),
                      ),
                      Text(
                        n == null
                            ? ' '
                            : n == 0
                            ? '–'
                            : n == 1
                            ? '1 cita'
                            : '$n citas',
                        style: tema.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: suave,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
