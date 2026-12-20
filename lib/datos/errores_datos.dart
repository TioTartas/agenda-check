import 'dart:io' show SocketException;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'sesion.dart';

// Error de los datos en la nube, con el mensaje en español listo para mostrarse.
// Extiende ArgumentError a propósito: las pantallas ya hacen
// `on ArgumentError catch (e)` y muestran `e.message`.
class ErrorDatos extends ArgumentError {
  ErrorDatos(String super.mensaje, {this.esProblemaDeRed = false});

  // Sin red o con la conexión segura fallida: no se llegó al servidor.
  final bool esProblemaDeRed;

  @override
  String get message => super.message as String;

  @override
  String toString() => 'ErrorDatos: $message';
}

// La cita quedó guardada, pero no todas sus imágenes: no hay que repetirla.
class ErrorImagenesCita extends ErrorDatos {
  ErrorImagenesCita(String motivo, {super.esProblemaDeRed})
    : super(
        'La cita se guardó, pero faltaron imágenes. $motivo Puedes agregarlas '
        'desde el detalle de la cita.',
      );
}

const _textoDatoInvalido = 'Algún dato no es válido o es demasiado largo.';
const textoSinPermisoDatos = 'No tienes permiso para hacer este cambio.';
const _textoGenerico = 'Ocurrió un error inesperado. Inténtalo de nuevo.';

// Convierte cualquier error de Supabase o de red en [ErrorDatos].
ErrorDatos traducirErrorDatos(Object e) {
  if (e is ErrorDatos) return e;
  if (e is PostgrestException) {
    switch (e.code) {
      case 'P0001':
        // Las funciones del servidor ponen el texto en español en `details`.
        final detalle = e.details;
        if (detalle is String && detalle.trim().isNotEmpty) {
          return ErrorDatos(detalle.trim());
        }
        return ErrorDatos(_textoGenerico);
      case '23514' || '22001':
        return ErrorDatos(_textoDatoInvalido);
      case '42501':
        return ErrorDatos(textoSinPermisoDatos);
    }
  }
  if (e is StorageException) {
    switch (e.statusCode) {
      case '413':
        return ErrorDatos('La imagen es demasiado grande.');
      case '403':
        return ErrorDatos(textoSinPermisoDatos);
    }
    // Sin código HTTP no hubo respuesta: es un fallo de red envuelto.
    if (int.tryParse(e.statusCode ?? '') == null) {
      return traducirErrorDatos(SocketException(e.message));
    }
  }
  final sesion = traducirErrorSesion(e);
  return ErrorDatos(sesion.mensaje, esProblemaDeRed: sesion.esProblemaDeRed);
}
