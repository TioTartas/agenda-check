import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/tablero_repo.dart';
import '../widgets/fila_tarjeta.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/logo_negocio.dart';
import '../widgets/menu_inferior.dart';
import 'agenda_pagina.dart';
import 'calendario_inicio.dart';
import 'clientes_pagina.dart';
import 'promociones_pagina.dart';

/// Un renglón de la pestaña Más.
class OpcionMas {
  const OpcionMas({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    this.alerta = false,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback onTap;
  final bool alerta; // subtítulo en color de error
}

/// Inicio para celular: menú fijo abajo y la agenda como pestaña principal.
/// Cada pestaña conserva su estado al cambiar a otra.
class InicioCelular extends StatefulWidget {
  const InicioCelular({
    super.key,
    required this.datos,
    required this.nombre,
    required this.resumen,
    required this.negocio,
    required this.ajustes,
    required this.onPremios,
    required this.alCambiarPestana,
    this.reloj,
  });

  final Datos datos;
  final String nombre;
  final ResumenTablero? resumen;
  // Opciones de Más: las del negocio y la de Ajustes.
  final List<OpcionMas> negocio;
  final OpcionMas ajustes;
  final VoidCallback onPremios;
  final VoidCallback alCambiarPestana;
  // Reloj del calendario y de Citas para pruebas; por defecto la hora real.
  final DateTime Function()? reloj;

  @override
  State<InicioCelular> createState() => _InicioCelularState();
}

class _InicioCelularState extends State<InicioCelular> {
  PestanaCelular _actual = PestanaCelular.agenda;

  // Se crean al visitarlas y se reutiliza la misma instancia, para que no
  // repitan sus consultas cada vez que se redibuja el inicio.
  final _paginas = <PestanaCelular, Widget>{};

  void _elegir(PestanaCelular p) {
    if (p == _actual) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _actual = p);
    widget.alCambiarPestana();
  }

  Widget _pestana(PestanaCelular p) => switch (p) {
    PestanaCelular.citas => AgendaPagina(
      datos: widget.datos,
      reloj: widget.reloj,
    ),
    PestanaCelular.clientes => ClientesPagina(datos: widget.datos),
    PestanaCelular.fidelidad => PromocionesPagina(datos: widget.datos),
    PestanaCelular.agenda => CalendarioInicio(
      datos: widget.datos,
      reloj: widget.reloj,
      celular: true,
    ),
    PestanaCelular.mas => const SizedBox.shrink(),
  };

  Widget _contenido(PestanaCelular p) {
    if (p == PestanaCelular.mas) {
      return _Mas(negocio: widget.negocio, ajustes: widget.ajustes);
    }
    if (p != _actual && !_paginas.containsKey(p)) {
      return const SizedBox.shrink();
    }
    final pagina = _paginas[p] ??= _pestana(p);
    if (p != PestanaCelular.agenda) return pagina;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          _Encabezado(
            datos: widget.datos,
            nombre: widget.nombre,
            resumen: widget.resumen,
            onPremios: widget.onPremios,
          ),
          Expanded(child: pagina),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final abajo = MediaQuery.viewPaddingOf(context).bottom;
    return PopScope(
      // Atrás regresa primero a la Agenda.
      canPop: _actual == PestanaCelular.agenda,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _elegir(PestanaCelular.agenda);
      },
      child: Scaffold(
        extendBody: true,
        bottomNavigationBar: MenuInferior(actual: _actual, alElegir: _elegir),
        body: Padding(
          padding: EdgeInsets.only(bottom: MenuInferior.alto + abajo),
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: IndexedStack(
              index: _actual.index,
              sizing: StackFit.expand,
              children: [
                for (final p in PestanaCelular.values)
                  // Sin héroes ni animaciones en las pestañas ocultas: dos
                  // botones flotantes a la vez chocarían al abrir una página.
                  HeroMode(
                    enabled: p == _actual,
                    child: TickerMode(
                      enabled: p == _actual,
                      child: _contenido(p),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.datos,
    required this.nombre,
    required this.resumen,
    required this.onPremios,
  });

  final Datos datos;
  final String nombre;
  final ResumenTablero? resumen;
  final VoidCallback onPremios;

  String _texto() {
    final r = resumen;
    if (r == null) return '…';
    if (r.citasHoy == 0) return 'Sin citas hoy';
    final citas = r.citasHoy == 1 ? '1 cita hoy' : '${r.citasHoy} citas hoy';
    if (r.completadasHoy == 0) return citas;
    return '$citas · ${r.completadasHoy} '
        '${r.completadasHoy == 1 ? 'completada' : 'completadas'}';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final premios = resumen?.premiosPendientes ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          LogoNegocio(datos: datos, nombre: nombre, tamano: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleLarge?.copyWith(fontSize: 20),
                ),
                Text(
                  _texto(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: e.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (premios > 0) ...[
            const SizedBox(width: 12),
            Badge(
              label: Text('$premios'),
              backgroundColor: e.primary,
              textColor: e.onPrimary,
              child: IconButton(
                tooltip: premios == 1
                    ? '1 premio por entregar'
                    : '$premios premios por entregar',
                onPressed: onPremios,
                style: IconButton.styleFrom(
                  backgroundColor: e.surfaceContainerLow,
                  foregroundColor: e.onPrimaryContainer,
                  fixedSize: const Size.square(44),
                ),
                icon: const Icon(Icons.card_giftcard, size: 22),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Mas extends StatelessWidget {
  const _Mas({required this.negocio, required this.ajustes});

  final List<OpcionMas> negocio;
  final OpcionMas ajustes;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget grupo(String texto) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Text(
        texto,
        style: tema.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: tema.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    Widget fila(OpcionMas o) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _FilaMas(opcion: o),
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Más',
              style: tema.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          grupo('Tu negocio'),
          for (final o in negocio) fila(o),
          grupo('La app'),
          fila(ajustes),
        ],
      ),
    );
  }
}

class _FilaMas extends StatelessWidget {
  const _FilaMas({required this.opcion});

  final OpcionMas opcion;

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return FilaTarjeta(
      inicio: IconoRedondeado(icono: opcion.icono, suave: true),
      titulo: opcion.titulo,
      subtitulo: opcion.subtitulo,
      fin: Icon(
        opcion.alerta ? Icons.error_outline : Icons.chevron_right,
        color: opcion.alerta ? e.error : e.onSurfaceVariant,
      ),
      onTap: opcion.onTap,
    );
  }
}
