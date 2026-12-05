import 'package:material_ui/material_ui.dart';

import '../datos/ajustes_respaldo.dart';
import '../datos/base_de_datos.dart';
import '../logica/recordatorio.dart';
import 'agenda_pagina.dart';
import 'bloqueos_pagina.dart';
import 'calendario_inicio.dart';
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

  Widget _banner(ColorScheme colores) {
    return Card(
      color: colores.errorContainer,
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(Icons.warning_amber, color: colores.onErrorContainer),
        title: Text(
          'No has hecho tu respaldo de esta semana.',
          style: TextStyle(color: colores.onErrorContainer),
        ),
        trailing: FilledButton(
          onPressed: () => _abrir((_) => RespaldoPagina(bd: widget.bd)),
          child: const Text('Respaldar ahora'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final bd = widget.bd;
    final citas = _Tarjeta(
      icono: Icons.event_note,
      titulo: 'Citas',
      onTap: () => _abrir((_) => AgendaPagina(bd: bd)),
    );
    final fidelidad = _Tarjeta(
      icono: Icons.loyalty,
      titulo: 'Fidelidad',
      onTap: () => _abrir((_) => PromocionesPagina(bd: bd)),
    );
    final servicios = _Tarjeta(
      icono: Icons.spa,
      titulo: 'Servicios',
      onTap: () => _abrir((_) => ServiciosPagina(bd: bd)),
    );
    final clientas = _Tarjeta(
      icono: Icons.people,
      titulo: 'Clientas',
      onTap: () => _abrir((_) => ClientasPagina(bd: bd)),
    );
    final disponibilidad = _Tarjeta(
      icono: Icons.event_available,
      titulo: 'Disponibilidad',
      onTap: () => _abrir((_) => DisponibilidadPagina(bd: bd)),
    );
    final jornada = _Tarjeta(
      icono: Icons.schedule,
      titulo: 'Jornada laboral',
      onTap: () => _abrir((_) => HorarioPagina(bd: bd)),
    );
    final bloqueos = _Tarjeta(
      icono: Icons.block,
      titulo: 'Bloqueos',
      onTap: () => _abrir((_) => BloqueosPagina(bd: bd)),
    );
    final respaldo = _Tarjeta(
      icono: Icons.backup,
      titulo: 'Respaldo',
      onTap: () => _abrir((_) => RespaldoPagina(bd: bd)),
    );
    final calendario = CalendarioInicio(bd: bd);

    const sep = 12.0;
    Widget fila(List<Widget> hijos) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < hijos.length; i++) ...[
              if (i > 0) const SizedBox(width: sep),
              Expanded(child: hijos[i]),
            ],
          ],
        );
    final aviso = _avisar
        ? [const SizedBox(height: sep), _banner(colores)]
        : <Widget>[];

    return Scaffold(
      appBar: AppBar(title: const Text('nailsCheck')),
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            // Mosaico de 4 columnas x 3 filas; el calendario ocupa 2x2.
            return Padding(
              padding: const EdgeInsets.all(sep),
              child: Column(
                children: [
                  Expanded(
                    flex: 2,
                    child: fila([
                      calendario,
                      Column(
                        children: [
                          Expanded(child: fila([citas, fidelidad])),
                          const SizedBox(height: sep),
                          Expanded(child: fila([servicios, clientas])),
                        ],
                      ),
                    ]),
                  ),
                  const SizedBox(height: sep),
                  Expanded(
                    child: fila([disponibilidad, jornada, bloqueos, respaldo]),
                  ),
                  ...aviso,
                ],
              ),
            );
          }
          // Pantalla angosta o vertical: calendario arriba y tarjetas debajo.
          return SingleChildScrollView(
            padding: const EdgeInsets.all(sep),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 520, child: calendario),
                const SizedBox(height: sep),
                GridView.count(
                  crossAxisCount: c.maxWidth >= 600 ? 3 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: sep,
                  crossAxisSpacing: sep,
                  childAspectRatio: 1.5,
                  children: [
                    citas,
                    fidelidad,
                    servicios,
                    clientas,
                    disponibilidad,
                    jornada,
                    bloqueos,
                    respaldo,
                  ],
                ),
                ...aviso,
              ],
            ),
          );
        },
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
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 48),
                const SizedBox(height: 8),
                Text(titulo, style: const TextStyle(fontSize: 22)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
