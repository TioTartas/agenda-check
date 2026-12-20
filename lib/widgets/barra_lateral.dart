import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/ajustes_repo.dart';
import '../pantallas/agenda_pagina.dart';
import '../pantallas/ajustes_pagina.dart';
import '../pantallas/bloqueos_pagina.dart';
import '../pantallas/clientes_pagina.dart';
import '../pantallas/disponibilidad_pagina.dart';
import '../pantallas/horario_pagina.dart';
import '../pantallas/promociones_pagina.dart';
import '../pantallas/respaldo_pagina.dart';
import '../pantallas/servicios_pagina.dart';
import 'forma_pantalla.dart';
import 'logo_negocio.dart';
import 'presionable.dart';

/// Las secciones del inicio, con su etiqueta, ícono y página.
enum Seccion {
  citas('Citas', Icons.event_note),
  fidelidad('Fidelidad', Icons.loyalty),
  servicios('Servicios', Icons.design_services),
  clientes('Clientes', Icons.people),
  disponibilidad('Disponibilidad', Icons.event_available),
  jornada('Jornada', Icons.schedule),
  bloqueos('Bloqueos', Icons.block),
  respaldo('Respaldo', Icons.backup);

  const Seccion(this.etiqueta, this.icono);

  final String etiqueta;
  final IconData icono;

  /// Las que se muestran con [datos]: en la nube no hay Respaldo.
  static List<Seccion> visibles(Datos datos) => [
    for (final s in values)
      if (s != respaldo || !datos.enNube) s,
  ];

  /// Construye la página de la sección.
  Widget pagina(Datos datos) => switch (this) {
    Seccion.citas => AgendaPagina(datos: datos),
    Seccion.fidelidad => PromocionesPagina(datos: datos),
    Seccion.servicios => ServiciosPagina(datos: datos),
    Seccion.clientes => ClientesPagina(datos: datos),
    Seccion.disponibilidad => DisponibilidadPagina(datos: datos),
    Seccion.jornada => HorarioPagina(datos: datos),
    Seccion.bloqueos => BloqueosPagina(datos: datos),
    Seccion.respaldo => RespaldoPagina(datos: datos),
  };
}

/// Ancho mínimo (dp) para mostrar la barra lateral; igual que el inicio.
const double anchoMinimoBarra = 900;

/// true si la pantalla es lo bastante ancha para mostrar la barra lateral. Un
/// celular acostado no la lleva: usa el menú de abajo.
bool usaBarraLateral(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= anchoMinimoBarra && !esCelular(context);

/// Pone la [BarraLateral] a la izquierda de [child] en pantallas anchas; en
/// las angostas devuelve [child] tal cual.
class ConBarraLateral extends StatelessWidget {
  const ConBarraLateral({
    super.key,
    required this.datos,
    required this.seccion,
    required this.child,
  });

  final Datos datos;
  final Seccion seccion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!usaBarraLateral(context)) return child;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        right: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BarraLateral(datos: datos, actual: seccion),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

const _sombra = [
  BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 2)),
];

/// Barra fija con el logo (regresa al inicio), las secciones y Ajustes.
class BarraLateral extends StatelessWidget {
  const BarraLateral({super.key, required this.datos, required this.actual});

  final Datos datos;
  final Seccion actual;

  void _ir(BuildContext context, Seccion destino) {
    if (destino == actual) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => destino.pagina(datos)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: 100,
        decoration: BoxDecoration(
          color: e.surfaceContainerLow,
          borderRadius: BorderRadius.circular(28),
          boxShadow: _sombra,
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              _Logo(
                datos: datos,
                onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: 48,
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: e.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  children: [
                    for (final s in Seccion.visibles(datos))
                      _Destino(
                        seccion: s,
                        seleccionado: s == actual,
                        onTap: () => _ir(context, s),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _BotonAjustes(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AjustesPagina(datos: datos),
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

class _Logo extends StatefulWidget {
  const _Logo({required this.datos, required this.onTap});

  final Datos datos;
  final VoidCallback onTap;

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> {
  late final Stream<AjustesNegocio> _ajustes = widget.datos.ajustes
      .verAjustesNegocio();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return Tooltip(
      message: 'Inicio',
      child: Semantics(
        button: true,
        label: 'Inicio',
        excludeSemantics: true,
        child: Presionable(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StreamBuilder<AjustesNegocio>(
                    stream: _ajustes,
                    initialData: const AjustesNegocio(),
                    builder: (context, snap) => LogoNegocio(
                      datos: widget.datos,
                      nombre: snap.data?.nombre ?? nombreNegocioPorDefecto,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Inicio',
                    style: tema.textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: e.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Destino extends StatelessWidget {
  const _Destino({
    required this.seccion,
    required this.seleccionado,
    required this.onTap,
  });

  final Seccion seccion;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: seccion.etiqueta,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: seleccionado ? e.primaryContainer : null,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    seccion.icono,
                    size: 21,
                    color: seleccionado
                        ? e.onPrimaryContainer
                        : e.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  seccion.etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: seleccionado
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: seleccionado ? e.onSurface : e.onSurfaceVariant,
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

class _BotonAjustes extends StatelessWidget {
  const _BotonAjustes({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(16);
    return Tooltip(
      message: 'Ajustes',
      child: Presionable(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: forma,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: forma,
              onTap: onTap,
              child: const Icon(Icons.settings),
            ),
          ),
        ),
      ),
    );
  }
}
