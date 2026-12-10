import 'package:material_ui/material_ui.dart';

import 'datos/ajustes_repo.dart';
import 'datos/ajustes_respaldo.dart';
import 'logica/tema.dart';
import 'datos/base_de_datos.dart';
import 'servicios/notificaciones.dart';
import 'pantallas/inicio_pagina.dart';
import 'widgets/observador_rutas.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bd = await abrirBaseDeDatos();
  try {
    await Notificaciones.iniciar();
    await reprogramarRecordatorio(bd);
  } catch (e) {
    debugPrint('No se pudo iniciar el recordatorio: $e');
  }
  runApp(AgendaCheckApp(bd: bd));
}

class AgendaCheckApp extends StatelessWidget {
  const AgendaCheckApp({super.key, required this.bd});

  final BaseDeDatos bd;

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
          builder: (context, child) => Localizations.override(
            context: context,
            locale: const Locale('es'),
            child: child,
          ),
          theme: temaDe(a),
          navigatorObservers: [observadorRutas],
          home: InicioPagina(bd: bd),
        );
      },
    );
  }
}
