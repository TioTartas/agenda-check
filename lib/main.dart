import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'datos/adjuntos_almacen.dart';
import 'datos/adjuntos_repo.dart';
import 'datos/ajustes_repo.dart';
import 'datos/ajustes_respaldo.dart';
import 'logica/tema.dart';
import 'datos/base_de_datos.dart';
import 'datos/sesion.dart';
import 'servicios/notificaciones.dart';
import 'pantallas/inicio_pagina.dart';
import 'pantallas/puerta_sesion.dart';
import 'widgets/marco_acceso.dart';
import 'widgets/sesion_scope.dart';
import 'widgets/logo_negocio.dart';
import 'widgets/observador_rutas.dart';

// Se reciben al compilar: --dart-define-from-file=config/supabase.dev.json
const _urlServidor = String.fromEnvironment('SUPABASE_URL');
const _llaveServidor = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_urlServidor.isEmpty || _llaveServidor.isEmpty) {
    runApp(const FaltaConfiguracionApp());
    return;
  }
  await Supabase.initialize(
    url: _urlServidor,
    publishableKey: _llaveServidor,
    // No se usan enlaces profundos: las cuentas se confirman con códigos.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  final control = ControlSesion(SesionSupabase(Supabase.instance.client));
  almacenAdjuntos = AdjuntosAlmacen(await getApplicationDocumentsDirectory());
  final bd = await abrirBaseDeDatos();
  // El logo se lee antes del primer frame para no pasar de iniciales a logo.
  await precargarLogo(bd);
  try {
    await Notificaciones.iniciar();
    await reprogramarRecordatorio(bd);
  } catch (e) {
    debugPrint('No se pudo iniciar el recordatorio: $e');
  }
  runApp(AgendaCheckApp(bd: bd, control: control));
  // Limpieza de imágenes viejas: sin esperar y sin lanzar errores.
  unawaited(limpiarAdjuntos(bd, almacenAdjuntos));
}

class AgendaCheckApp extends StatelessWidget {
  const AgendaCheckApp({super.key, required this.bd, this.control});

  final BaseDeDatos bd;
  // Cuenta y negocio activo. Sin él (pruebas) la app abre sin puerta.
  final ControlSesion? control;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AjustesNegocio>(
      stream: verAjustesNegocio(bd),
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
            return control == null
                ? app
                : SesionScope(control: control!, child: app);
          },
          theme: temaDe(a),
          navigatorObservers: [observadorRutas],
          home: control == null
              ? InicioPagina(bd: bd)
              : PuertaSesion(
                  control: control!,
                  construirApp: (_, _) => InicioPagina(bd: bd),
                ),
        );
      },
    );
  }
}

// Una compilación sin la configuración del servidor falla de forma visible.
class FaltaConfiguracionApp extends StatelessWidget {
  const FaltaConfiguracionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaDe(const AjustesNegocio()),
      home: const MarcoAcceso(
        icono: Icons.settings_suggest_outlined,
        titulo: 'Falta la configuración del servidor',
        subtitulo:
            'Esta compilación no incluye la dirección ni la llave del '
            'servidor. Compila con '
            '--dart-define-from-file=config/supabase.dev.json.',
        children: [],
      ),
    );
  }
}
