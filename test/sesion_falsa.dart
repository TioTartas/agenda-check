import 'dart:async';

import 'package:agenda_check/datos/sesion.dart';

// Servicio de sesión en memoria, sin red, para las pruebas.
class SesionFalsa implements ServicioSesion {
  SesionFalsa({
    this.debeCambiar = false,
    this.usuario,
    this.negocios = const [],
    this.errorNegocios,
  });

  UsuarioSesion? usuario;
  List<NegocioActivo> negocios;
  Object? errorNegocios;
  bool debeCambiar;
  Object? errorEntrar;
  Object? errorContrasena;

  final llamadas = <String>[];
  final _controlador = StreamController<UsuarioSesion?>.broadcast();

  static const codigoBueno = '123456';

  void _emitir(UsuarioSesion? u) {
    usuario = u;
    _controlador.add(u);
  }

  @override
  UsuarioSesion? get usuarioActual => usuario;

  @override
  Stream<UsuarioSesion?> get cambios => _controlador.stream;

  @override
  Future<void> entrar(String correo, String contrasena) async {
    llamadas.add('entrar:$correo:$contrasena');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (errorEntrar != null) throw errorEntrar!;
    _emitir(UsuarioSesion(id: 'u1', correo: correo));
  }

  @override
  bool get debeCambiarContrasena => debeCambiar;

  @override
  Future<void> cambiarContrasena(String nueva) async {
    llamadas.add('cambiar:$nueva');
    if (errorContrasena != null) throw errorContrasena!;
    debeCambiar = false;
  }

  @override
  Future<List<NegocioActivo>> misNegocios() async {
    llamadas.add('negocios');
    if (errorNegocios != null) throw errorNegocios!;
    return negocios;
  }

  @override
  Future<void> salir() async {
    llamadas.add('salir');
    _emitir(null);
  }
}

const negocioA = NegocioActivo(
  id: 1,
  nombre: 'Negocio A',
  zonaHoraria: 'America/Mexico_City',
  rol: 'dueno',
);
const negocioB = NegocioActivo(
  id: 2,
  nombre: 'Negocio B',
  zonaHoraria: 'America/Mexico_City',
  rol: 'empleado',
);
const usuarioPrueba = UsuarioSesion(id: 'u1', correo: 'ana@ejemplo.com');
