import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'mensajes.dart';

const textoErrorGuardadoGenerico =
    'No se pudo guardar el cambio. Inténtalo de nuevo.';

// Texto de un error al guardar: los ArgumentError (validaciones y errores de
// los datos) traen su mensaje en español; cualquier otro, uno genérico.
String textoErrorGuardado(
  Object e, {
  String generico = textoErrorGuardadoGenerico,
}) => e is ArgumentError ? '${e.message}' : generico;

// Enter en un campo de una línea guarda el formulario. Solo en web: en Android
// esa tecla cierra el teclado.
ValueChanged<String>? alEnter(VoidCallback guardar) =>
    kIsWeb ? (_) => guardar() : null;

// Para formularios y acciones que guardan: ignora los toques mientras hay un
// guardado en curso ([guardando] sirve para deshabilitar el botón) y, si falla,
// muestra el mensaje sin perder lo escrito.
mixin GuardadoEnCurso<T extends StatefulWidget> on State<T> {
  bool guardando = false;

  // Ejecuta [accion]. Devuelve true si terminó bien; false si falló o si ya
  // había otro guardado en curso. Con [alError] el texto del error se entrega
  // ahí (por ejemplo, para mostrarlo dentro del formulario) y no como aviso.
  Future<bool> guardarSeguro(
    Future<void> Function() accion, {
    String generico = textoErrorGuardadoGenerico,
    void Function(String texto)? alError,
  }) async {
    if (guardando) return false;
    if (mounted) {
      setState(() => guardando = true);
    } else {
      guardando = true;
    }
    try {
      await accion();
      return true;
    } catch (e) {
      if (mounted) {
        final texto = textoErrorGuardado(e, generico: generico);
        if (alError != null) {
          alError(texto);
        } else {
          mostrarMensaje(context, texto, error: true);
        }
      }
      return false;
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }
}

// Ejecuta [accion] y, si falla, muestra el mensaje del error. Devuelve true si
// terminó bien. Para acciones sin formulario (interruptores, botones sueltos).
Future<bool> intentarGuardar(
  BuildContext context,
  Future<void> Function() accion, {
  String generico = textoErrorGuardadoGenerico,
}) async {
  try {
    await accion();
    return true;
  } catch (e) {
    if (context.mounted) {
      mostrarMensaje(
        context,
        textoErrorGuardado(e, generico: generico),
        error: true,
      );
    }
    return false;
  }
}

// Ejecuta una lectura puntual y, si falla, muestra el mensaje y devuelve null.
Future<T?> intentarObtener<T>(
  BuildContext context,
  Future<T> Function() lectura, {
  String generico = 'No se pudo cargar la información. Inténtalo de nuevo.',
}) async {
  try {
    return await lectura();
  } catch (e) {
    if (context.mounted) {
      mostrarMensaje(
        context,
        textoErrorGuardado(e, generico: generico),
        error: true,
      );
    }
    return null;
  }
}
