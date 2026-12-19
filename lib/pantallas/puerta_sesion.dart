import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datos/sesion.dart';
import '../widgets/marco_acceso.dart';
import '../widgets/sesion_scope.dart';
import 'elegir_negocio_pagina.dart';
import 'elige_contrasena_pagina.dart';
import 'entrar_pagina.dart';
import 'sin_negocio_pagina.dart';

const claveNegocioGuardado = 'negocio_activo';

enum _Fase { cargando, contrasena, entrar, sinNegocio, elegir, app, error }

// Decide qué se ve al abrir la app: Entrar (sin sesión), la elección de
// negocio, el aviso de que no hay negocio, o la app de siempre
// ([construirApp]) con el negocio activo. Escucha la sesión, así que entrar o
// salir cambia la pantalla sin navegar a mano.
class PuertaSesion extends StatefulWidget {
  const PuertaSesion({
    super.key,
    required this.control,
    required this.construirApp,
  });

  final ControlSesion control;
  final Widget Function(BuildContext context, NegocioActivo negocio)
  construirApp;

  @override
  State<PuertaSesion> createState() => _PuertaSesionState();
}

class _PuertaSesionState extends State<PuertaSesion> {
  ServicioSesion get _sesion => widget.control.servicio;

  _Fase _fase = _Fase.cargando;
  StreamSubscription<UsuarioSesion?>? _sub;
  String? _usuarioId;
  int _turno = 0;
  List<NegocioActivo> _negocios = const [];
  int? _ultimoId;
  NegocioActivo? _negocio;
  ErrorSesion? _error;

  @override
  void initState() {
    super.initState();
    _usuarioId = _sesion.usuarioActual?.id;
    _sub = _sesion.cambios.listen((u) {
      if (u?.id == _usuarioId) return;
      _usuarioId = u?.id;
      _resolver();
    });
    _resolver();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<Map<String, Object?>?> _leerGuardado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(claveNegocioGuardado);
      if (texto == null) return null;
      final json = jsonDecode(texto);
      return json is Map<String, Object?> ? json : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _guardar(NegocioActivo n) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        claveNegocioGuardado,
        jsonEncode({'usuarioId': _usuarioId, 'negocio': n.aJson()}),
      );
    } catch (_) {
      // Sin esto solo se pierde la comodidad de recordar el negocio.
    }
  }

  Future<void> _olvidar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(claveNegocioGuardado);
    } catch (_) {}
  }

  void _entrarAlNegocio(NegocioActivo n) {
    unawaited(_guardar(n));
    widget.control.fijarNegocio(n);
    setState(() {
      _negocio = n;
      _fase = _Fase.app;
    });
  }

  Future<void> _resolver() async {
    final turno = ++_turno;
    if (_usuarioId == null) {
      widget.control.fijarNegocio(null);
      unawaited(_olvidar());
      if (mounted) setState(() => _fase = _Fase.entrar);
      return;
    }
    if (_sesion.debeCambiarContrasena) {
      widget.control.fijarNegocio(null);
      if (mounted) setState(() => _fase = _Fase.contrasena);
      return;
    }
    final guardado = await _leerGuardado();
    if (!mounted || turno != _turno) return;
    final guardadoId = guardado?['usuarioId'];
    final ultimo = guardadoId == _usuarioId
        ? NegocioActivo.deJson(guardado?['negocio'])
        : null;
    setState(() {
      _fase = _Fase.cargando;
      _error = null;
      _ultimoId = ultimo?.id;
    });
    try {
      final lista = await _sesion.misNegocios();
      if (!mounted || turno != _turno) return;
      _negocios = lista;
      if (lista.isEmpty) {
        widget.control.fijarNegocio(null);
        setState(() => _fase = _Fase.sinNegocio);
      } else if (lista.length == 1) {
        _entrarAlNegocio(lista.first);
      } else {
        widget.control.fijarNegocio(null);
        setState(() => _fase = _Fase.elegir);
      }
    } catch (e) {
      if (!mounted || turno != _turno) return;
      final error = traducirErrorSesion(e);
      if (error.esProblemaDeRed && ultimo != null) {
        // Los datos aún son locales: se entra con el último negocio conocido.
        _entrarAlNegocio(ultimo);
        return;
      }
      setState(() {
        _error = error;
        _fase = _Fase.error;
      });
    }
  }

  Future<void> _salir() async {
    try {
      await _sesion.salir();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = traducirErrorSesion(e));
    }
  }

  Widget _contenido(BuildContext context) {
    switch (_fase) {
      case _Fase.cargando:
        return const Scaffold(
          key: ValueKey('cargando'),
          body: Center(child: CircularProgressIndicator()),
        );
      case _Fase.contrasena:
        return EligeContrasenaPagina(
          key: const ValueKey('contrasena'),
          sesion: _sesion,
          obligatorio: true,
          onListo: _resolver,
          onSalir: _salir,
        );
      case _Fase.entrar:
        return EntrarPagina(key: const ValueKey('entrar'), sesion: _sesion);
      case _Fase.sinNegocio:
        return SinNegocioPagina(
          key: const ValueKey('sinNegocio'),
          correo: _sesion.usuarioActual?.correo ?? '',
          onSalir: _salir,
        );
      case _Fase.elegir:
        return ElegirNegocioPagina(
          key: const ValueKey('elegir'),
          negocios: _negocios,
          ultimoId: _ultimoId,
          onElegir: _entrarAlNegocio,
          onSalir: _salir,
        );
      case _Fase.app:
        return KeyedSubtree(
          key: ValueKey('app-${_negocio!.id}'),
          child: widget.construirApp(context, _negocio!),
        );
      case _Fase.error:
        final sinRed = _error?.esProblemaDeRed ?? false;
        return MarcoAcceso(
          key: const ValueKey('error'),
          icono: sinRed ? Icons.cloud_off : Icons.error_outline,
          titulo: sinRed ? 'Sin conexión' : 'No se pudo cargar tu cuenta',
          subtitulo: _error?.mensaje,
          children: [
            FilledButton.icon(
              onPressed: _resolver,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _salir, child: const Text('Cerrar sesión')),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: _contenido(context),
    );
  }
}
