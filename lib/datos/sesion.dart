import 'dart:async';
import 'dart:io' show SocketException, TlsException;

import 'package:supabase_flutter/supabase_flutter.dart';

// Sesión de la cuenta. Solo este archivo (y main.dart) conoce a Supabase: las
// pantallas hablan con [ServicioSesion].

class UsuarioSesion {
  const UsuarioSesion({required this.id, required this.correo});

  final String id;
  final String correo;
}

// Negocio con el que se trabaja. Las fases siguientes lo usarán para leer y
// escribir los datos del negocio en el servidor.
class NegocioActivo {
  const NegocioActivo({
    required this.id,
    required this.nombre,
    required this.zonaHoraria,
    required this.rol,
  });

  final int id;
  final String nombre;
  final String zonaHoraria;
  // 'dueno' o 'empleado'.
  final String rol;

  bool get esDueno => rol == 'dueno';

  Map<String, Object?> aJson() => {
    'id': id,
    'nombre': nombre,
    'zonaHoraria': zonaHoraria,
    'rol': rol,
  };

  static NegocioActivo? deJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final nombre = json['nombre'];
    if (id is! int || nombre is! String) return null;
    return NegocioActivo(
      id: id,
      nombre: nombre,
      zonaHoraria: '${json['zonaHoraria'] ?? 'UTC'}',
      rol: '${json['rol'] ?? 'empleado'}',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NegocioActivo &&
      other.id == id &&
      other.nombre == nombre &&
      other.zonaHoraria == zonaHoraria &&
      other.rol == rol;

  @override
  int get hashCode => Object.hash(id, nombre, zonaHoraria, rol);
}

enum TipoErrorSesion {
  credenciales,
  correoSinConfirmar,
  contrasenaIgual,
  demasiadosIntentos,
  contrasenaDebil,
  sinConexion,
  conexionInsegura,
  sesionVencida,
  desconocido,
}

// Error con mensaje en español listo para mostrarse.
class ErrorSesion implements Exception {
  const ErrorSesion(this.tipo, this.mensaje);

  final TipoErrorSesion tipo;
  final String mensaje;

  bool get esSinConexion => tipo == TipoErrorSesion.sinConexion;

  // Sin red o con la conexión segura fallida: en ambos casos no se llegó al
  // servidor y los datos locales siguen siendo válidos.
  bool get esProblemaDeRed =>
      tipo == TipoErrorSesion.sinConexion ||
      tipo == TipoErrorSesion.conexionInsegura;

  @override
  String toString() => 'ErrorSesion($tipo): $mensaje';
}

abstract class ServicioSesion {
  // Usuario con sesión iniciada (null si no hay).
  UsuarioSesion? get usuarioActual;

  // Emite cada vez que alguien entra o sale.
  Stream<UsuarioSesion?> get cambios;

  Future<void> entrar(String correo, String contrasena);

  // El administrador dio una contraseña temporal: hay que cambiarla antes de
  // usar la app.
  bool get debeCambiarContrasena;

  Future<void> cambiarContrasena(String nueva);

  Future<List<NegocioActivo>> misNegocios();

  Future<void> salir();
}

// Convierte cualquier error (de Supabase, de red...) en [ErrorSesion].
ErrorSesion traducirErrorSesion(Object e) {
  if (e is ErrorSesion) return e;
  if (_esConexionInsegura(e)) return _conexionInsegura;
  if (e is AuthWeakPasswordException) {
    return const ErrorSesion(
      TipoErrorSesion.contrasenaDebil,
      'La contraseña es muy débil. Usa al menos 8 caracteres y combina '
      'letras y números.',
    );
  }
  if (e is AuthRetryableFetchException) return _sinConexion;
  if (e is AuthException) {
    final codigo = e.code ?? '';
    final texto = e.message.toLowerCase();
    final estado = e.statusCode;
    if (codigo == 'invalid_credentials' ||
        texto.contains('invalid login credentials')) {
      return const ErrorSesion(
        TipoErrorSesion.credenciales,
        'El correo o la contraseña son incorrectos.',
      );
    }
    if (codigo == 'email_not_confirmed' ||
        texto.contains('email not confirmed')) {
      return const ErrorSesion(
        TipoErrorSesion.correoSinConfirmar,
        'Tu correo aún no está confirmado. Pide a quien te dio de alta que '
        'confirme tu cuenta.',
      );
    }
    if (codigo == 'same_password' ||
        texto.contains('different from the old password')) {
      return const ErrorSesion(
        TipoErrorSesion.contrasenaIgual,
        'La contraseña nueva debe ser distinta de la temporal.',
      );
    }
    if (codigo == 'weak_password' ||
        texto.contains('password should be') ||
        texto.contains('weak password')) {
      return const ErrorSesion(
        TipoErrorSesion.contrasenaDebil,
        'La contraseña es muy débil. Usa al menos 8 caracteres y combina '
        'letras y números.',
      );
    }
    if (codigo.contains('rate_limit') ||
        estado == '429' ||
        texto.contains('rate limit') ||
        texto.contains('too many')) {
      return const ErrorSesion(
        TipoErrorSesion.demasiadosIntentos,
        'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.',
      );
    }
    if (codigo == 'session_not_found' ||
        codigo == 'session_expired' ||
        codigo == 'bad_jwt' ||
        e is AuthSessionMissingException) {
      return const ErrorSesion(
        TipoErrorSesion.sesionVencida,
        'Tu sesión venció. Vuelve a entrar.',
      );
    }
    return _desconocido;
  }
  if (e is PostgrestException) {
    if (e.code == 'PGRST301' || e.code == 'PGRST303') {
      return const ErrorSesion(
        TipoErrorSesion.sesionVencida,
        'Tu sesión venció. Vuelve a entrar.',
      );
    }
    return _desconocido;
  }
  if (e is SocketException || e is TimeoutException) return _sinConexion;
  final tipo = e.runtimeType.toString();
  final texto = e.toString();
  if (tipo == 'ClientException' ||
      texto.contains('SocketException') ||
      texto.contains('Failed host lookup')) {
    return _sinConexion;
  }
  return _desconocido;
}

// Fallos de certificado o handshake TLS, directos o envueltos (Supabase y
// http los traen dentro del mensaje de otra excepción).
bool _esConexionInsegura(Object e) {
  if (e is TlsException) return true;
  final texto = e.toString().toLowerCase();
  return texto.contains('certificate') ||
      texto.contains('handshakeexception') ||
      texto.contains('tlsexception') ||
      texto.contains('handshake error');
}

const _conexionInsegura = ErrorSesion(
  TipoErrorSesion.conexionInsegura,
  'No se pudo establecer una conexión segura. Revisa la fecha y hora del '
  'dispositivo o la red.',
);

const _sinConexion = ErrorSesion(
  TipoErrorSesion.sinConexion,
  'Sin conexión a internet. Revisa tu red e inténtalo de nuevo.',
);

const _desconocido = ErrorSesion(
  TipoErrorSesion.desconocido,
  'Ocurrió un error inesperado. Inténtalo de nuevo.',
);

class SesionSupabase implements ServicioSesion {
  SesionSupabase(this._cliente);

  final SupabaseClient _cliente;

  UsuarioSesion? _deUsuario(User? u) =>
      u == null ? null : UsuarioSesion(id: u.id, correo: u.email ?? '');

  @override
  UsuarioSesion? get usuarioActual => _deUsuario(_cliente.auth.currentUser);

  @override
  Stream<UsuarioSesion?> get cambios => _cliente.auth.onAuthStateChange
      .map((e) => _deUsuario(e.session?.user))
      .distinct((a, b) => a?.id == b?.id);

  Future<T> _proteger<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } catch (e) {
      throw traducirErrorSesion(e);
    }
  }

  @override
  Future<void> entrar(String correo, String contrasena) => _proteger(
    () => _cliente.auth.signInWithPassword(
      email: correo.trim(),
      password: contrasena,
    ),
  );

  @override
  bool get debeCambiarContrasena =>
      _cliente.auth.currentUser?.userMetadata?['debe_cambiar_contrasena'] ==
      true;

  @override
  Future<void> cambiarContrasena(String nueva) => _proteger(
    () => _cliente.auth.updateUser(
      UserAttributes(password: nueva, data: {'debe_cambiar_contrasena': false}),
    ),
  );

  @override
  Future<List<NegocioActivo>> misNegocios() => _proteger(() async {
    final usuario = _cliente.auth.currentUser;
    if (usuario == null) return const <NegocioActivo>[];
    final miembros = await _cliente
        .from('miembros')
        .select('negocio_id, rol')
        .eq('usuario_id', usuario.id);
    if (miembros.isEmpty) return const <NegocioActivo>[];
    final roles = {
      for (final m in miembros) (m['negocio_id'] as num).toInt(): '${m['rol']}',
    };
    final negocios = await _cliente
        .from('negocios')
        .select('id, nombre, zona_horaria')
        .inFilter('id', roles.keys.toList())
        .order('nombre', ascending: true);
    return [
      for (final n in negocios)
        NegocioActivo(
          id: (n['id'] as num).toInt(),
          nombre: '${n['nombre']}',
          zonaHoraria: '${n['zona_horaria'] ?? 'UTC'}',
          rol: roles[(n['id'] as num).toInt()] ?? 'empleado',
        ),
    ];
  });

  @override
  Future<void> salir() => _proteger(() async {
    try {
      await _cliente.auth.signOut();
    } catch (_) {
      // Sin red no se puede avisar al servidor: se cierra solo en el equipo.
      await _cliente.auth.signOut(scope: SignOutScope.local);
    }
  });
}
