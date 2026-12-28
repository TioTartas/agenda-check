import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../datos/datos.dart';
import '../datos/ajustes_repo.dart';
import '../datos/citas_repo.dart';
import '../datos/tablero_repo.dart';
import '../logica/formato.dart';
import '../logica/tema.dart';
import '../widgets/forma_pantalla.dart';
import '../widgets/icono_redondeado.dart';
import '../widgets/logo_negocio.dart';
import '../widgets/observador_rutas.dart';
import '../widgets/presionable.dart';
import 'agenda_pagina.dart';
import 'ajustes_pagina.dart';
import 'bloqueos_pagina.dart';
import 'calendario_inicio.dart';
import 'cita_detalle_pagina.dart';
import 'clientes_pagina.dart';
import 'disponibilidad_pagina.dart';
import 'horario_pagina.dart';
import 'inicio_celular.dart';
import 'premios_pendientes_pagina.dart';
import 'promociones_pagina.dart';
import 'respaldo_pagina.dart';
import 'servicios_pagina.dart';

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

// "Miércoles 9 de diciembre".
String _fechaSinAnio(DateTime d) {
  final dia = diaSemanaNombre(d.weekday);
  return '${dia[0].toUpperCase()}${dia.substring(1)} ${d.day} de ${_meses[d.month - 1]}';
}

class InicioPagina extends StatefulWidget {
  const InicioPagina({super.key, required this.datos, this.reloj});

  final Datos datos;
  // Reloj del tablero (por defecto la hora real); útil para pruebas.
  final DateTime Function()? reloj;

  @override
  State<InicioPagina> createState() => _InicioPaginaState();
}

class _InicioPaginaState extends State<InicioPagina>
    with WidgetsBindingObserver, RouteAware {
  DateTime _hora() => (widget.reloj ?? DateTime.now)();
  late final Stream<AjustesNegocio> _ajustes = widget.datos.ajustes
      .verAjustesNegocio();
  StreamSubscription<ResumenTablero>? _sub;
  Timer? _reloj;
  ResumenTablero? _resumen;
  EstadoRespaldo? _respaldo;
  late DateTime _ahora = _hora();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = widget.datos.tablero.verTablero(reloj: _hora).listen((r) {
      if (mounted) {
        setState(() {
          _resumen = r;
          _ahora = _hora();
        });
      }
    }, onError: (_) {});
    _reloj = Timer.periodic(const Duration(minutes: 1), (_) => _refrescar());
    _refrescar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ruta = ModalRoute.of(context);
    if (ruta != null) observadorRutas.subscribe(this, ruta);
  }

  // Al volver al inicio (también tras saltar entre secciones con la barra
  // lateral, que reemplaza páginas) se relee el tablero.
  @override
  void didPopNext() => _refrescar();

  @override
  void dispose() {
    observadorRutas.unsubscribe(this);
    _reloj?.cancel();
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refrescar();
  }

  // Relee tablero y respaldo con la hora actual.
  Future<void> _refrescar() async {
    final ahora = _hora();
    try {
      final r = await widget.datos.tablero.leerTablero(ahora);
      if (mounted) {
        setState(() {
          _resumen = r;
          _ahora = ahora;
        });
      }
    } catch (_) {
      // Se conserva lo último que se mostró.
    }
    if (widget.datos.enNube) return;
    try {
      final e = await leerEstadoRespaldo(widget.datos.baseLocal, ahora);
      if (mounted) setState(() => _respaldo = e);
    } catch (_) {
      // Sin aviso si no se pueden leer los ajustes.
    }
  }

  Future<void> _abrir(WidgetBuilder builder) async {
    await Navigator.push(context, MaterialPageRoute(builder: builder));
    if (mounted) await _refrescar();
  }

  String _subRespaldo() {
    final e = _respaldo;
    if (e == null) return '…';
    final base = haceDias(e.ultimo, _ahora);
    return e.tocaRespaldar ? '$base · toca respaldar' : base;
  }

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final r = _resumen;
    final ahora = _ahora;
    final toca = _respaldo?.tocaRespaldar ?? false;

    String sub(String Function(ResumenTablero r) f) => r == null ? '…' : f(r);
    String plural(int n, String uno, String varios) =>
        n == 1 ? '$n $uno' : '$n $varios';

    final citas = _Tarjeta(
      icono: Icons.event_note,
      heroTag: 'seccion-citas',
      titulo: 'Citas',
      subtitulo: sub((r) => '${r.citasHoy} hoy · ${r.citasSemana} esta semana'),
      principal: true,
      onTap: () => _abrir((_) => AgendaPagina(datos: datos)),
    );
    final fidelidad = _Tarjeta(
      icono: Icons.loyalty,
      heroTag: 'seccion-fidelidad',
      titulo: 'Fidelidad',
      subtitulo: sub(
        (r) => r.premiosPendientes == 0
            ? 'Sin premios pendientes'
            : plural(
                r.premiosPendientes,
                'premio pendiente',
                'premios pendientes',
              ),
      ),
      principal: true,
      onTap: () => _abrir((_) => PromocionesPagina(datos: datos)),
    );
    final servicios = _Tarjeta(
      icono: Icons.design_services,
      heroTag: 'seccion-servicios',
      titulo: 'Servicios',
      subtitulo: sub((r) => plural(r.serviciosActivos, 'activo', 'activos')),
      principal: true,
      onTap: () => _abrir((_) => ServiciosPagina(datos: datos)),
    );
    final clientes = _Tarjeta(
      icono: Icons.people,
      heroTag: 'seccion-clientes',
      titulo: 'Clientes',
      subtitulo: sub((r) => plural(r.clientes, 'registrado', 'registrados')),
      principal: true,
      onTap: () => _abrir((_) => ClientesPagina(datos: datos)),
    );
    final disponibilidad = _Tarjeta(
      icono: Icons.event_available,
      heroTag: 'seccion-disponibilidad',
      titulo: 'Disponibilidad',
      subtitulo: sub(
        (r) => r.huecosHoy == 0
            ? 'Sin huecos hoy'
            : r.huecosHoy == 1
            ? '1 hueco libre hoy'
            : '${r.huecosHoy} huecos libres hoy',
      ),
      onTap: () => _abrir((_) => DisponibilidadPagina(datos: datos)),
    );
    final jornada = _Tarjeta(
      icono: Icons.schedule,
      heroTag: 'seccion-jornada',
      titulo: 'Jornada laboral',
      subtitulo: sub((r) {
        final j = r.jornadaHoy;
        if (j == null || !j.abierto) return 'Hoy cerrado';
        return 'Hoy ${horaMinutos(j.horaInicioMinutos)} – ${horaMinutos(j.horaFinMinutos)}';
      }),
      onTap: () => _abrir((_) => HorarioPagina(datos: datos)),
    );
    final bloqueos = _Tarjeta(
      icono: Icons.block,
      heroTag: 'seccion-bloqueos',
      titulo: 'Bloqueos',
      subtitulo: sub((r) {
        final b = r.proximoBloqueo;
        if (b == null) return 'Sin bloqueos próximos';
        if (!b.inicio.isAfter(ahora)) return 'Ahora: hasta ${hora(b.fin)}';
        return 'Próximo: ${diaRelativo(b.inicio, ahora)}';
      }),
      onTap: () => _abrir((_) => BloqueosPagina(datos: datos)),
    );
    // En la nube no hay respaldo local.
    final respaldo = datos.enNube
        ? null
        : _Tarjeta(
            icono: Icons.backup,
            heroTag: 'seccion-respaldo',
            titulo: 'Respaldo',
            subtitulo: _subRespaldo(),
            alerta: toca,
            tooltip: toca ? 'No has hecho tu respaldo de esta semana.' : null,
            onTap: () => _abrir((_) => RespaldoPagina(datos: datos)),
          );
    if (esCelular(context)) {
      OpcionMas opcion(_Tarjeta t) => OpcionMas(
        icono: t.icono,
        titulo: t.titulo,
        subtitulo: t.subtitulo,
        alerta: t.alerta,
        onTap: t.onTap,
      );
      return StreamBuilder<AjustesNegocio>(
        stream: _ajustes,
        initialData: const AjustesNegocio(),
        builder: (context, snap) => InicioCelular(
          datos: datos,
          nombre: snap.data?.nombre ?? nombreNegocioPorDefecto,
          resumen: r,
          negocio: [
            opcion(servicios),
            opcion(disponibilidad),
            opcion(jornada),
            opcion(bloqueos),
            if (respaldo != null) opcion(respaldo),
          ],
          ajustes: OpcionMas(
            icono: Icons.settings,
            titulo: 'Ajustes',
            subtitulo: 'Nombre, logo, colores y cuenta',
            onTap: () => _abrir((_) => AjustesPagina(datos: datos)),
          ),
          onPremios: () => _abrir((_) => PremiosPendientesPagina(datos: datos)),
          alCambiarPestana: _refrescar,
          reloj: widget.reloj,
        ),
      );
    }
    final calendario = CalendarioInicio(datos: datos);

    const sep = 12.0;
    const margen = 24.0;
    Widget fila(List<Widget> hijos) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < hijos.length; i++) ...[
          if (i > 0) const SizedBox(width: sep),
          Expanded(child: hijos[i]),
        ],
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final ancho = c.maxWidth >= 900;
            final encabezado = StreamBuilder<AjustesNegocio>(
              stream: _ajustes,
              initialData: const AjustesNegocio(),
              builder: (context, snap) => _Encabezado(
                datos: datos,
                nombre: snap.data?.nombre ?? nombreNegocioPorDefecto,
                ahora: ahora,
                resumen: r,
                ancho: ancho,
                onCita: (d) => _abrir(
                  (_) => CitaDetallePagina(
                    datos: datos,
                    citaId: d.cita.id,
                    inicial: d,
                  ),
                ),
                onPremios: () =>
                    _abrir((_) => PremiosPendientesPagina(datos: datos)),
                onAjustes: () => _abrir((_) => AjustesPagina(datos: datos)),
              ),
            );
            if (ancho) {
              final anchoCol = (c.maxWidth - 2 * margen - 3 * sep) / 4;
              return Padding(
                padding: const EdgeInsets.all(margen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 64, child: encabezado),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: calendario),
                          const SizedBox(width: sep),
                          SizedBox(
                            width: anchoCol,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: citas),
                                const SizedBox(height: sep),
                                Expanded(child: fidelidad),
                                const SizedBox(height: sep),
                                Expanded(child: servicios),
                                const SizedBox(height: sep),
                                Expanded(child: clientes),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: sep),
                    SizedBox(
                      height: 76,
                      child: fila([
                        disponibilidad,
                        jornada,
                        bloqueos,
                        ?respaldo,
                      ]),
                    ),
                  ],
                ),
              );
            }
            // Tablet en vertical: el calendario ocupa lo que sobra.
            if (c.maxHeight >= 900) {
              return Padding(
                padding: const EdgeInsets.all(margen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    encabezado,
                    const SizedBox(height: 16),
                    Expanded(child: calendario),
                    const SizedBox(height: sep),
                    SizedBox(
                      height: 116,
                      child: fila([citas, fidelidad, servicios, clientes]),
                    ),
                    const SizedBox(height: sep),
                    SizedBox(
                      height: 116,
                      child: fila([
                        disponibilidad,
                        jornada,
                        bloqueos,
                        ?respaldo,
                      ]),
                    ),
                  ],
                ),
              );
            }
            // Ventana mediana: encabezado, calendario y tarjetas con scroll.
            return SingleChildScrollView(
              padding: const EdgeInsets.all(sep),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  encabezado,
                  const SizedBox(height: sep),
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
                      clientes,
                      disponibilidad,
                      jornada,
                      bloqueos,
                      ?respaldo,
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

const _sombra = [
  BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 2)),
];

// Contenedor tipo píldora/botón con fondo de tarjeta y sombra suave.
class _Flotante extends StatelessWidget {
  const _Flotante({
    required this.alto,
    required this.radio,
    required this.onTap,
    required this.child,
    this.ancho,
    this.tooltip,
  });

  final double alto;
  final double? ancho;
  final double radio;
  final VoidCallback onTap;
  final String? tooltip;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(radio);
    Widget w = Container(
      height: alto,
      width: ancho,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: forma,
        boxShadow: _sombra,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: forma, onTap: onTap, child: child),
      ),
    );
    w = Presionable(child: w);
    if (tooltip != null) w = Tooltip(message: tooltip!, child: w);
    return w;
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.datos,
    required this.nombre,
    required this.ahora,
    required this.resumen,
    required this.ancho,
    required this.onCita,
    required this.onPremios,
    required this.onAjustes,
  });

  final Datos datos;
  final String nombre;
  final DateTime ahora;
  final ResumenTablero? resumen;
  final bool ancho;
  final void Function(CitaDetalle) onCita;
  final VoidCallback onPremios;
  final VoidCallback onAjustes;

  String _resumenTexto() {
    final r = resumen;
    final fecha = _fechaSinAnio(ahora);
    if (r == null) return fecha;
    if (r.citasHoy == 0) return '$fecha · Sin citas hoy';
    final citas = r.citasHoy == 1 ? '1 cita hoy' : '${r.citasHoy} citas hoy';
    final comp = r.completadasHoy == 0
        ? ''
        : r.completadasHoy == 1
        ? ' · 1 completada'
        : ' · ${r.completadasHoy} completadas';
    return '$fecha · $citas$comp';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    final r = resumen;

    final logo = LogoNegocio(datos: datos, nombre: nombre);
    final textos = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${saludo(ahora)}, $nombre',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tema.textTheme.headlineSmall?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          _resumenTexto(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tema.textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: e.onSurfaceVariant,
          ),
        ),
      ],
    );
    final ajustes = _Flotante(
      alto: 48,
      ancho: 48,
      radio: 16,
      tooltip: 'Ajustes',
      onTap: onAjustes,
      child: const Icon(Icons.settings),
    );

    final siguiente = r?.siguienteCita;
    final pastillas = <Widget>[
      if (siguiente != null)
        _Flotante(
          alto: 44,
          radio: 22,
          onTap: () => onCita(siguiente),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: e.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    hora(siguiente.cita.inicio),
                    style: tema.textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: e.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    siguiente.esInvitado
                        ? 'Siguiente: ${siguiente.nombre} · Invitado'
                        : 'Siguiente: ${siguiente.nombre}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      if (r != null && r.premiosPendientes > 0)
        _Flotante(
          alto: 44,
          radio: 22,
          onTap: onPremios,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.card_giftcard,
                  size: 18,
                  color: e.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    r.premiosPendientes == 1
                        ? '1 premio por entregar'
                        : '${r.premiosPendientes} premios por entregar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];

    if (ancho) {
      return Row(
        children: [
          logo,
          const SizedBox(width: 16),
          Expanded(child: textos),
          for (final p in pastillas) ...[
            const SizedBox(width: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: IntrinsicWidth(child: p),
            ),
          ],
          const SizedBox(width: 16),
          ajustes,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            logo,
            const SizedBox(width: 16),
            Expanded(child: textos),
            const SizedBox(width: 12),
            ajustes,
          ],
        ),
        if (pastillas.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 8, children: pastillas),
        ],
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    required this.heroTag,
    this.principal = false,
    this.alerta = false,
    this.tooltip,
  });

  // true: tarjeta principal (tono tenue y cuadro de ícono blanco).
  final bool principal;
  final String heroTag;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final bool alerta; // subtítulo en color de error
  final String? tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = tema.colorScheme;
    Widget tarjeta = Card(
      margin: EdgeInsets.zero,
      color: principal ? tonoSuaveDe(e, 0.07) : null,
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, c) {
            // Celdas estrechas: ícono arriba y texto centrado debajo.
            final vertical = c.maxWidth < 200;
            final grande = principal && !vertical;
            final icon = Hero(
              tag: heroTag,
              child: IconoRedondeado(
                icono: icono,
                tamano: grande ? 52 : 44,
                blanco: principal,
                suave: !principal,
              ),
            );
            final colorSub = alerta ? e.error : e.onSurfaceVariant;
            final alineacion = vertical
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start;
            final textos = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: alineacion,
              children: [
                Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: vertical ? TextAlign.center : TextAlign.start,
                  style: tema.textTheme.titleLarge?.copyWith(
                    fontSize: grande ? 18 : 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: vertical ? TextAlign.center : TextAlign.start,
                  style: tema.textTheme.bodySmall?.copyWith(
                    fontSize: grande ? 13 : 12,
                    fontWeight: FontWeight.w700,
                    color: colorSub,
                  ),
                ),
              ],
            );
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: vertical ? 8 : 16,
                vertical: 8,
              ),
              child: vertical
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          icon,
                          const SizedBox(height: 8),
                          SizedBox(width: 160, child: textos),
                        ],
                      ),
                    )
                  : Row(
                      children: [
                        icon,
                        const SizedBox(width: 14),
                        Expanded(child: textos),
                      ],
                    ),
            );
          },
        ),
      ),
    );
    tarjeta = Presionable(child: tarjeta);
    if (tooltip != null) tarjeta = Tooltip(message: tooltip!, child: tarjeta);
    return tarjeta;
  }
}
