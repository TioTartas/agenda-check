import 'dart:async' show StreamSubscription, unawaited;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'datos/adjuntos_almacen.dart';
import 'datos/adjuntos_repo.dart';
import 'datos/ajustes_repo.dart';
import 'datos/ajustes_respaldo.dart';
import 'logica/tema.dart';
import 'datos/base_de_datos.dart';
import 'datos/datos.dart';
import 'datos/datos_locales.dart';
import 'datos/datos_nube.dart';
import 'datos/cache_imagenes.dart';
import 'datos/sesion.dart';
import 'servicios/notificaciones.dart';
import 'pantallas/inicio_pagina.dart';
import 'pantallas/puerta_sesion.dart';
import 'widgets/escala_web.dart';
import 'widgets/franja_zona.dart';
import 'widgets/franja_sin_conexion.dart';
import 'widgets/marco_acceso.dart';
import 'widgets/sesion_scope.dart';
import 'widgets/logo_negocio.dart';
import 'widgets/observador_rutas.dart';

// Se reciben al compilar: --dart-define-from-file=config/supabase.dev.json
const _urlServidor = String.fromEnvironment('SUPABASE_URL');
const _llaveServidor = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
// De dónde salen los datos del negocio: 'local' (por defecto, base en el
// equipo) o 'nube' (Supabase). Se pone al compilar con
// --dart-define=FUENTE_DATOS=nube.
const _fuenteDatos = String.fromEnvironment(
  'FUENTE_DATOS',
  defaultValue: 'local',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_urlServidor.isEmpty || _llaveServidor.isEmpty) {
    runApp(const FaltaConfiguracionApp());
    return;
  }
  // En la web no hay base en el equipo: solo funciona con los datos de la nube.
  if (kIsWeb && _fuenteDatos != 'nube') {
    runApp(
      const FaltaConfiguracionApp(
        detalle:
            'La versión web solo funciona con los datos de la nube. Compila '
            'con --dart-define=FUENTE_DATOS=nube.',
      ),
    );
    return;
  }
  await Supabase.initialize(
    url: _urlServidor,
    publishableKey: _llaveServidor,
    // No se usan enlaces profundos: las cuentas se confirman con códigos.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  final control = ControlSesion(SesionSupabase(Supabase.instance.client));
  // En web: sin carpetas, Drift, logo local, notificaciones ni limpieza.
  if (kIsWeb) {
    // Nunca se abre: si algo la usa, lanza un error (abrir_base_web.dart).
    final bd = await abrirBaseDeDatos();
    runApp(
      AgendaCheckApp(
        datos: DatosLocales(bd),
        control: control,
        datosDeNegocio: (negocio) => DatosNube(
          cliente: Supabase.instance.client,
          negocio: negocio,
          baseLocal: bd,
          cache: CacheEnMemoria(),
        ),
      ),
    );
    return;
  }
  almacenAdjuntos = AdjuntosAlmacen(await getApplicationDocumentsDirectory());
  final carpetaCache = await getApplicationCacheDirectory();
  final bd = await abrirBaseDeDatos();
  final datos = DatosLocales(bd);
  // El logo se lee antes del primer frame para no pasar de iniciales a logo.
  await precargarLogo(datos);
  try {
    await Notificaciones.iniciar();
    // En la nube no hay respaldo local: se quitan los avisos que dejó la v1.
    if (_fuenteDatos == 'nube') {
      await Notificaciones.cancelarRecordatorios();
    } else {
      await reprogramarRecordatorio(bd);
    }
  } catch (e) {
    debugPrint('No se pudo iniciar el recordatorio: $e');
  }
  runApp(
    AgendaCheckApp(
      datos: datos,
      control: control,
      datosDeNegocio: _fuenteDatos == 'nube'
          ? (negocio) => DatosNube(
              cliente: Supabase.instance.client,
              negocio: negocio,
              baseLocal: bd,
              cache: CacheEnDisco(carpetaCache),
            )
          : null,
    ),
  );
  // Limpieza de imágenes viejas: sin esperar y sin lanzar errores.
  unawaited(limpiarAdjuntos(bd, almacenAdjuntos));
  unawaited(CacheEnDisco.limpiar(carpetaCache));
}

class AgendaCheckApp extends StatefulWidget {
  const AgendaCheckApp({
    super.key,
    required this.datos,
    this.control,
    this.datosDeNegocio,
  });

  // Datos locales: los de siempre, y los que usa la app cuando no hay
  // [datosDeNegocio].
  final Datos datos;
  // Cuenta y negocio activo. Sin él (pruebas) la app abre sin puerta.
  final ControlSesion? control;
  // Si se da (y hay [control]), los datos del negocio activo salen de aquí y no
  // de [datos]: se crea una sola instancia por negocio y se cierra (si es un
  // [DatosConCierre]) al salir o cambiar de negocio. Sin negocio activo (por
  // ejemplo en el inicio de sesión) se usan los ajustes por defecto.
  final Datos Function(NegocioActivo negocio)? datosDeNegocio;

  @override
  State<AgendaCheckApp> createState() => _AgendaCheckAppState();
}

class _AgendaCheckAppState extends State<AgendaCheckApp> {
  bool get _conNube => widget.datosDeNegocio != null && widget.control != null;

  // Datos del negocio activo (solo con [datosDeNegocio]).
  Datos? _datosNegocio;
  int? _idNegocio;
  late Stream<AjustesNegocio> _flujoAjustes;
  StreamSubscription<AjustesNegocio>? _subNombre;
  AppLifecycleListener? _visibilidad;
  DateTime? _ocultaDesde;

  @override
  void initState() {
    super.initState();
    // Sin fábrica: los ajustes de siempre. Con fábrica, hasta que haya negocio
    // activo se usan los ajustes por defecto (nunca los locales).
    _flujoAjustes = _conNube
        ? const Stream<AjustesNegocio>.empty()
        : widget.datos.ajustes.verAjustesNegocio();
    widget.control?.addListener(_alCambiarNegocio);
    _sincronizar();
    // El navegador frena las pestañas ocultas y los avisos en vivo se pueden
    // perder: al volver se relee todo.
    if (kIsWeb) {
      _visibilidad = AppLifecycleListener(
        onHide: () => _ocultaDesde = DateTime.now(),
        onShow: _alVolver,
      );
    }
  }

  void _alVolver() {
    final desde = _ocultaDesde;
    _ocultaDesde = null;
    final datos = _datosNegocio;
    if (desde == null || datos is! DatosConCierre) return;
    if (DateTime.now().difference(desde) < const Duration(minutes: 1)) return;
    unawaited(datos.refrescar().catchError((Object _) {}));
  }

  @override
  void didUpdateWidget(AgendaCheckApp anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.control != widget.control) {
      anterior.control?.removeListener(_alCambiarNegocio);
      widget.control?.addListener(_alCambiarNegocio);
    }
  }

  @override
  void dispose() {
    widget.control?.removeListener(_alCambiarNegocio);
    _visibilidad?.dispose();
    _subNombre?.cancel();
    _cerrarDatos(_datosNegocio);
    super.dispose();
  }

  void _cerrarDatos(Datos? datos) {
    if (datos is DatosConCierre) datos.cerrar();
  }

  void _alCambiarNegocio() {
    if (_sincronizar() && mounted) setState(() {});
  }

  // Deja los datos del negocio activo al día: una sola instancia por id (que
  // cambie el nombre no la recrea). Devuelve si cambió algo.
  bool _sincronizar() {
    if (!_conNube) return false;
    final negocio = widget.control!.negocio;
    if (negocio?.id == _idNegocio) return false;
    final anteriores = _datosNegocio;
    _subNombre?.cancel();
    _subNombre = null;
    _idNegocio = negocio?.id;
    if (negocio == null) {
      _datosNegocio = null;
      _flujoAjustes = const Stream<AjustesNegocio>.empty();
    } else {
      final datos = widget.datosDeNegocio!(negocio);
      _datosNegocio = datos;
      _flujoAjustes = datos.ajustes.verAjustesNegocio();
      _subNombre = _flujoAjustes.listen(
        _alLlegarAjustes,
        onError: (Object _) {},
      );
    }
    // El cierre va después del cuadro, cuando ya no hay pantallas escuchando.
    if (anteriores != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _cerrarDatos(anteriores),
      );
    }
    return true;
  }

  // Si el nombre del negocio cambió en la nube, Ajustes → Cuenta debe verlo.
  void _alLlegarAjustes(AjustesNegocio ajustes) {
    final control = widget.control;
    final negocio = control?.negocio;
    if (control == null || negocio == null || negocio.id != _idNegocio) return;
    if (ajustes.nombre == negocio.nombre) return;
    control.fijarNegocio(
      NegocioActivo(
        id: negocio.id,
        nombre: ajustes.nombre,
        zonaHoraria: negocio.zonaHoraria,
        rol: negocio.rol,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final control = widget.control;
    return StreamBuilder<AjustesNegocio>(
      stream: _flujoAjustes,
      initialData: const AjustesNegocio(),
      builder: (context, snap) {
        final a = snap.data ?? const AjustesNegocio();
        return MaterialApp(
          title: a.nombre,
          debugShowCheckedModeBanner: false,
          locale: const Locale('es', 'MX'),
          supportedLocales: const [Locale('es', 'MX'), Locale('es')],
          // Cupertino + Material + Widgets (los delegados propios de material_ui).
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // CLDR marca es_MX con semana en domingo; aqui se quiere en lunes.
          // Se usa el idioma 'es' (semana en lunes) para los textos de Material.
          builder: (context, child) {
            final app = Localizations.override(
              context: context,
              locale: const Locale('es'),
              child: child,
            );
            // Sobre el Navigator, para que lo vean también las rutas apiladas.
            final conSesion = control == null
                ? app
                : SesionScope(control: control, child: app);
            // Con datos de la nube, una franja de conexión debajo del
            // Navigator; sin ella el árbol queda igual que siempre.
            final completa = _conNube
                ? ConFranjaSinConexion(datos: _datosNegocio, child: conSesion)
                : conSesion;
            if (!kIsWeb) return completa;
            return EscalaWeb(
              child: control == null
                  ? completa
                  : ConFranjaZona(control: control, child: completa),
            );
          },
          theme: temaDe(a),
          navigatorObservers: [observadorRutas],
          home: control == null
              ? InicioPagina(datos: widget.datos)
              : PuertaSesion(
                  control: control,
                  construirApp: (_, negocio) => _construirInicio(negocio),
                ),
        );
      },
    );
  }

  Widget _construirInicio(NegocioActivo negocio) {
    if (!_conNube) return InicioPagina(datos: widget.datos);
    final datos = _datosNegocio;
    // Sin datos del negocio no hay nada que mostrar (nunca se cae a los locales).
    if (datos == null) return const SizedBox.shrink();
    return InicioPagina(key: ValueKey(_idNegocio), datos: datos);
  }
}

// Una compilación sin la configuración del servidor falla de forma visible.
class FaltaConfiguracionApp extends StatelessWidget {
  const FaltaConfiguracionApp({
    super.key,
    this.detalle =
        'Esta compilación no incluye la dirección ni la llave del '
        'servidor. Compila con '
        '--dart-define-from-file=config/supabase.dev.json.',
  });

  final String detalle;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaDe(const AjustesNegocio()),
      home: MarcoAcceso(
        icono: Icons.settings_suggest_outlined,
        titulo: 'Falta la configuración del servidor',
        subtitulo: detalle,
        children: const [],
      ),
    );
  }
}
