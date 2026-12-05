import 'package:material_ui/material_ui.dart';

import 'datos/ajustes_repo.dart';
import 'datos/ajustes_respaldo.dart';
import 'datos/base_de_datos.dart';
import 'servicios/notificaciones.dart';
import 'pantallas/inicio_pagina.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bd = await abrirBaseDeDatos();
  try {
    await Notificaciones.iniciar();
    await reprogramarRecordatorio(bd);
  } catch (e) {
    debugPrint('No se pudo iniciar el recordatorio: $e');
  }
  runApp(NailsCheckApp(bd: bd));
}

class NailsCheckApp extends StatelessWidget {
  const NailsCheckApp({super.key, required this.bd});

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
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Color(a.colorPrimario),
              secondary: Color(a.colorSecundario),
            ),
            useMaterial3: true,
          ),
          home: InicioPagina(bd: bd),
        );
      },
    );
  }
}
