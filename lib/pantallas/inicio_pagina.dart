import 'package:material_ui/material_ui.dart';

import '../datos/base_de_datos.dart';
import 'agenda_pagina.dart';
import 'bloqueos_pagina.dart';
import 'clientas_pagina.dart';
import 'disponibilidad_pagina.dart';
import 'horario_pagina.dart';
import 'promociones_pagina.dart';
import 'servicios_pagina.dart';

class InicioPagina extends StatelessWidget {
  const InicioPagina({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('nailsCheck')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Wrap(
          spacing: 24,
          runSpacing: 24,
          children: [
            _Tarjeta(
              icono: Icons.calendar_month,
              titulo: 'Agenda',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AgendaPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.spa,
              titulo: 'Servicios',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ServiciosPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.people,
              titulo: 'Clientas',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ClientasPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.card_giftcard,
              titulo: 'Promociones',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PromocionesPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.schedule,
              titulo: 'Jornada laboral',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => HorarioPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.block,
              titulo: 'Bloqueos',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BloqueosPagina(bd: bd)),
              ),
            ),
            _Tarjeta(
              icono: Icons.event_available,
              titulo: 'Disponibilidad',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => DisponibilidadPagina(bd: bd)),
              ),
            ),
          ],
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
