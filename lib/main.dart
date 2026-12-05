import 'package:material_ui/material_ui.dart';

import 'datos/base_de_datos.dart';
import 'pantallas/inicio_pagina.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bd = await abrirBaseDeDatos();
  runApp(NailsCheckApp(bd: bd));
}

class NailsCheckApp extends StatelessWidget {
  const NailsCheckApp({super.key, required this.bd});

  final BaseDeDatos bd;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'nailsCheck',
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
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink),
        useMaterial3: true,
      ),
      home: InicioPagina(bd: bd),
    );
  }
}
