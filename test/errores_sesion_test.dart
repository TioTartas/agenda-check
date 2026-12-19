import 'dart:async';
import 'dart:io';

import 'package:agenda_check/datos/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Imita a ClientException de package:http (se detecta por nombre de tipo).
class ClientException implements Exception {
  ClientException(this.message);
  final String message;
  @override
  String toString() => 'ClientException: $message';
}

void main() {
  TipoErrorSesion tipo(Object e) => traducirErrorSesion(e).tipo;

  test('credenciales incorrectas', () {
    final e = traducirErrorSesion(
      const AuthApiException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      ),
    );
    expect(e.tipo, TipoErrorSesion.credenciales);
    expect(e.mensaje, 'El correo o la contraseña son incorrectos.');
  });

  test('correo sin confirmar', () {
    expect(
      tipo(
        const AuthApiException(
          'Email not confirmed',
          statusCode: '400',
          code: 'email_not_confirmed',
        ),
      ),
      TipoErrorSesion.correoSinConfirmar,
    );
  });

  test('contraseña nueva igual a la temporal (same_password)', () {
    final e = traducirErrorSesion(
      const AuthApiException(
        'New password should be different from the old password.',
        statusCode: '422',
        code: 'same_password',
      ),
    );
    expect(e.tipo, TipoErrorSesion.contrasenaIgual);
    expect(e.mensaje, 'La contraseña nueva debe ser distinta de la temporal.');
  });

  test('demasiados intentos o correos', () {
    for (final codigo in [
      'over_email_send_rate_limit',
      'over_request_rate_limit',
    ]) {
      expect(
        tipo(AuthApiException('x', statusCode: '429', code: codigo)),
        TipoErrorSesion.demasiadosIntentos,
      );
    }
  });

  test('contraseña débil', () {
    expect(
      tipo(
        AuthWeakPasswordException(
          message: 'Password is too weak',
          statusCode: '422',
          reasons: const ['length'],
        ),
      ),
      TipoErrorSesion.contrasenaDebil,
    );
    expect(
      tipo(
        const AuthApiException(
          'Password should be at least 6 characters.',
          code: 'weak_password',
        ),
      ),
      TipoErrorSesion.contrasenaDebil,
    );
  });

  test('sin conexión', () {
    expect(
      tipo(const SocketException('Failed host lookup')),
      TipoErrorSesion.sinConexion,
    );
    expect(tipo(TimeoutException('lento')), TipoErrorSesion.sinConexion);
    expect(
      tipo(AuthRetryableFetchException(message: 'sin red')),
      TipoErrorSesion.sinConexion,
    );
  });

  test('conexión insegura (TLS) no se confunde con sin conexión', () {
    const mensaje =
        'No se pudo establecer una conexión segura. Revisa la fecha y hora '
        'del dispositivo o la red.';
    final e = traducirErrorSesion(const HandshakeException('fallo'));
    expect(e.tipo, TipoErrorSesion.conexionInsegura);
    expect(e.mensaje, mensaje);
    expect(e.esSinConexion, isFalse);
    expect(e.esProblemaDeRed, isTrue);
    expect(
      tipo(const CertificateException('mal')),
      TipoErrorSesion.conexionInsegura,
    );
    expect(
      tipo(
        ClientException(
          'HandshakeException: CERTIFICATE_VERIFY_FAILED: certificate has '
          'expired',
        ),
      ),
      TipoErrorSesion.conexionInsegura,
    );
    expect(
      tipo(
        AuthRetryableFetchException(
          message:
              'ClientException: Connection failed (OS Error: '
              'CERTIFICATE_VERIFY_FAILED), uri=https://x.supabase.co',
        ),
      ),
      TipoErrorSesion.conexionInsegura,
    );
    expect(
      tipo(const SocketException('Connection refused')),
      TipoErrorSesion.sinConexion,
    );
    expect(traducirErrorSesion(StateError('raro')).esProblemaDeRed, isFalse);
  });

  test('error desconocido y mensajes siempre en español', () {
    final e = traducirErrorSesion(StateError('raro'));
    expect(e.tipo, TipoErrorSesion.desconocido);
    expect(e.mensaje, contains('error inesperado'));
    expect(traducirErrorSesion(e), same(e));
  });
}
