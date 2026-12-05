import 'package:material_ui/material_ui.dart';

import '../datos/ajustes_respaldo.dart';
import '../datos/base_de_datos.dart';
import '../logica/recordatorio.dart';
import 'agenda_pagina.dart';
import 'bloqueos_pagina.dart';
import 'clientas_pagina.dart';
import 'disponibilidad_pagina.dart';
import 'horario_pagina.dart';
import 'promociones_pagina.dart';
import 'respaldo_pagina.dart';
import 'servicios_pagina.dart';

class InicioPagina extends StatefulWidget {
  const InicioPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  State<InicioPagina> createState() => _InicioPaginaState();
}

class _InicioPaginaState extends State<InicioPagina>
    with WidgetsBindingObserver {
  bool _avisar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _revisarAviso();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _revisarAviso();
  }

  Future<void> _revisarAviso() async {
    try {
      final ajustes = await AjustesRespaldo.cargar();
      final minutos = await ajustes.minutosEfectivos(widget.bd);
      final avisar = debeAvisar(
        dia: ajustes.diaRecordatorio,
        minutos: minutos,
        ahora: DateTime.now(),
        ultimoRespaldo: ajustes.ultimoRespaldo,
      );
      if (mounted && avisar != _avisar) setState(() => _avisar = avisar);
    } catch (_) {
      // Sin aviso si no se pueden leer los ajustes.
    }
  }

  Future<void> _abrir(WidgetBuilder builder) async {
    await Navigator.push(context, MaterialPageRoute(builder: builder));
    if (mounted) await _revisarAviso();
  }

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final bd = widget.bd;
    return Scaffold(
      appBar: AppBar(title: const Text('nailsCheck')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_avisar) ...[
                Card(
                  color: colores.errorContainer,
                  child: ListTile(
                    leading: Icon(
                      Icons.warning_amber,
                      color: colores.onErrorContainer,
                    ),
                    title: Text(
                      'No has hecho tu respaldo de esta semana.',
                      style: TextStyle(color: colores.onErrorContainer),
                    ),
                    trailing: FilledButton(
                      onPressed: () => _abrir((_) => RespaldoPagina(bd: bd)),
                      child: const Text('Respaldar ahora'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 24,
                runSpacing: 24,
                children: [
                  _Tarjeta(
                    icono: Icons.calendar_month,
                    titulo: 'Agenda',
                    onTap: () => _abrir((_) => AgendaPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.spa,
                    titulo: 'Servicios',
                    onTap: () => _abrir((_) => ServiciosPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.people,
                    titulo: 'Clientas',
                    onTap: () => _abrir((_) => ClientasPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.card_giftcard,
                    titulo: 'Promociones',
                    onTap: () => _abrir((_) => PromocionesPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.schedule,
                    titulo: 'Jornada laboral',
                    onTap: () => _abrir((_) => HorarioPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.block,
                    titulo: 'Bloqueos',
                    onTap: () => _abrir((_) => BloqueosPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.event_available,
                    titulo: 'Disponibilidad',
                    onTap: () => _abrir((_) => DisponibilidadPagina(bd: bd)),
                  ),
                  _Tarjeta(
                    icono: Icons.backup,
                    titulo: 'Respaldo',
                    onTap: () => _abrir((_) => RespaldoPagina(bd: bd)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.icono,
    required this.titulo,
    required this.onTap,
  });

  final IconData icono;
  final String titulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 160,
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 48),
                const SizedBox(height: 12),
                Text(titulo, style: const TextStyle(fontSize: 24)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
