import 'package:material_ui/material_ui.dart';

import '../servicios/navegador.dart' as navegador;
import 'sesion_scope.dart';

const textoFranjaZona =
    'Este equipo está en otra zona horaria. Las horas que ves pueden no ser '
    'las del negocio.';

typedef HoraEnZona = DateTime? Function(String zona, DateTime instante);

// Si el reloj del equipo marca otra hora que el negocio, ahora o en algún mes
// del próximo año. Se comparan horas y no nombres: dos zonas con nombre distinto
// pueden ir iguales, o separarse solo en el horario de verano.
bool zonaDistinta(
  String zona,
  DateTime ahora, {
  HoraEnZona horaEnZona = navegador.horaEnZona,
}) {
  for (var mes = 0; mes < 12; mes++) {
    final instante = ahora.add(Duration(days: 30 * mes));
    final negocio = horaEnZona(zona, instante);
    if (negocio == null) continue;
    final l = instante.toLocal();
    final equipo = DateTime.utc(l.year, l.month, l.day, l.hour, l.minute);
    // Menos de un minuto es solo el redondeo de los segundos.
    if (negocio.difference(equipo).inMinutes != 0) return true;
  }
  return false;
}

// Pone debajo de [child] un aviso fijo mientras la zona horaria del equipo no
// coincida con la del negocio activo. Solo se usa en web: la app muestra las
// horas en la zona del equipo.
class ConFranjaZona extends StatelessWidget {
  const ConFranjaZona({
    super.key,
    required this.control,
    required this.child,
    this.horaEnZona = navegador.horaEnZona,
  });

  final ControlSesion control;
  final Widget child;
  final HoraEnZona horaEnZona;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ListenableBuilder(
      listenable: control,
      builder: (context, _) {
        final negocio = control.negocio;
        final avisar =
            negocio != null &&
            media.viewInsets.bottom == 0 &&
            zonaDistinta(
              negocio.zonaHoraria,
              DateTime.now(),
              horaEnZona: horaEnZona,
            );
        // Estructura fija para no recrear el Navigator.
        return Column(
          children: [
            Expanded(
              child: MediaQuery(
                data: avisar ? media.removePadding(removeBottom: true) : media,
                child: child,
              ),
            ),
            if (avisar) const _Franja(),
          ],
        );
      },
    );
  }
}

class _Franja extends StatelessWidget {
  const _Franja();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return Material(
      color: e.errorContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.schedule, size: 18, color: e.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  textoFranjaZona,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: e.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
