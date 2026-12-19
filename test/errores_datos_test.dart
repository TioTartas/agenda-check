import 'dart:io' show SocketException;

import 'package:agenda_check/datos/errores_datos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('P0001 muestra el texto de details', () {
    final e = traducirErrorDatos(
      const PostgrestException(
        message: 'cliente_no_existe',
        code: 'P0001',
        details: 'El cliente no existe.',
      ),
    );
    expect(e.message, 'El cliente no existe.');
    expect(e.esProblemaDeRed, isFalse);
  });

  test('P0001 sin details da el texto genérico (no el código)', () {
    final e = traducirErrorDatos(
      const PostgrestException(message: 'cliente_no_existe', code: 'P0001'),
    );
    expect(e.message, contains('error inesperado'));
  });

  test('datos no válidos y permisos', () {
    for (final codigo in ['23514', '22001']) {
      expect(
        traducirErrorDatos(PostgrestException(message: 'x', code: codigo))
            .message,
        'Algún dato no es válido o es demasiado largo.',
      );
    }
    expect(
      traducirErrorDatos(const PostgrestException(message: 'x', code: '42501'))
          .message,
      'No tienes permiso para hacer este cambio.',
    );
  });

  test('red, conexión segura y sesión vencida', () {
    final red = traducirErrorDatos(const SocketException('sin red'));
    expect(red.esProblemaDeRed, isTrue);
    expect(red.message, contains('Sin conexión'));

    final tls = traducirErrorDatos(
      Exception('HandshakeException: certificate'),
    );
    expect(tls.esProblemaDeRed, isTrue);
    expect(tls.message, contains('conexión segura'));

    final vencida = traducirErrorDatos(
      const PostgrestException(message: 'JWT expired', code: 'PGRST301'),
    );
    expect(vencida.message, 'Tu sesión venció. Vuelve a entrar.');
    expect(vencida.esProblemaDeRed, isFalse);
  });

  test('lo demás da el texto genérico y es un ArgumentError', () {
    final e = traducirErrorDatos(StateError('raro'));
    expect(e.message, contains('error inesperado'));
    expect(e, isA<ArgumentError>());
    // Un ErrorDatos pasa igual.
    expect(identical(traducirErrorDatos(e), e), isTrue);
  });
}
