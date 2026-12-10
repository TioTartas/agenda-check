import 'package:material_ui/material_ui.dart';

// Muestra un aviso breve reemplazando el que hubiera. Con [error] usa los
// colores de error del tema.
void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  final e = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto, style: error ? TextStyle(color: e.onError) : null),
        backgroundColor: error ? e.error : null,
      ),
    );
}
