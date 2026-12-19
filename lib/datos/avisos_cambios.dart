import 'dart:async';

import 'package:flutter/foundation.dart';

import 'errores_datos.dart';

// Consultas vivas sobre datos remotos. No conoce Supabase: recibe avisos de
// "esta tabla cambió" (de una escritura propia o de Realtime) y vuelve a leer.
//
// Las pantallas piden el stream dentro de build() y se reconstruyen a menudo,
// así que para la misma clave se devuelve SIEMPRE la misma instancia de
// Stream: un oyente nuevo recibe enseguida el último valor y no se vuelve a
// consultar.
class AvisosCambios {
  AvisosCambios({
    this.espera = const Duration(milliseconds: 150),
    this.descarteSinOyentes = const Duration(seconds: 30),
  });

  // Los avisos seguidos se agrupan en una sola lectura.
  final Duration espera;
  // Sin oyentes durante este tiempo, la consulta se descarta.
  final Duration descarteSinOyentes;

  final _consultas = <String, _Consulta<Object?>>{};
  bool _cerrado = false;

  // Consultas con oyentes cuya última lectura falló por la red.
  final _fallando = <_Consulta<Object?>, ErrorDatos>{};
  final _problema = ValueNotifier<ErrorDatos?>(null);

  // Se llena cuando falla por la red una lectura viva (con o sin valor previo)
  // y vuelve a null cuando las lecturas fallidas se recuperan.
  ValueListenable<ErrorDatos?> get problema => _problema;

  // Número de consultas guardadas (para pruebas).
  int get consultasActivas => _consultas.length;

  // Consulta viva: [clave] debe incluir los parámetros de [leer]; [tablas] son
  // las que, al cambiar, hacen volver a leer.
  Stream<T> ver<T>(
    String clave,
    Set<String> tablas,
    Future<T> Function() leer,
  ) {
    if (_cerrado) return Stream<T>.empty();
    final previa = _consultas[clave];
    if (previa != null) return (previa as _Consulta<T>).flujo;
    final nueva = _Consulta<T>(this, clave, tablas, leer);
    _consultas[clave] = nueva;
    return nueva.flujo;
  }

  // Avisa que [tablas] cambiaron (escritura propia o evento del servidor).
  void avisar(Iterable<String> tablas) {
    if (_cerrado) return;
    final cambiadas = tablas.toSet();
    for (final c in _consultas.values.toList()) {
      if (c.tablas.any(cambiadas.contains)) c.programar();
    }
  }

  // Vuelve a leer todas las consultas con oyentes (las demás quedan marcadas
  // para releer cuando alguien las escuche). Con [omitirEnCurso] no repite las
  // lecturas que ya van en camino. Termina cuando acaban las lecturas.
  Future<void> refrescarTodo({bool omitirEnCurso = false}) {
    if (_cerrado) return Future<void>.value();
    final pendientes = <Future<void>>[];
    for (final c in _consultas.values.toList()) {
      final f = c.refrescar(omitirEnCurso: omitirEnCurso);
      if (f != null) pendientes.add(f);
    }
    return Future.wait(pendientes).then((_) {});
  }

  // Cancela temporizadores y cierra todos los streams.
  void cerrar() {
    if (_cerrado) return;
    _cerrado = true;
    for (final c in _consultas.values.toList()) {
      c.cerrar();
    }
    _consultas.clear();
    _fallando.clear();
  }

  void _marcarFallo(_Consulta<Object?> c, ErrorDatos error) {
    if (_cerrado) return;
    _fallando[c] = error;
    _problema.value = error;
  }

  // [diferido]: se llama desde la baja de un oyente (posible desmontaje de
  // widgets), donde no se debe notificar de forma síncrona.
  void _marcarRecuperada(_Consulta<Object?> c, {bool diferido = false}) {
    if (_cerrado || _fallando.remove(c) == null) return;
    void publicar() {
      if (_cerrado) return;
      _problema.value = _fallando.isEmpty ? null : _fallando.values.last;
    }

    if (diferido) {
      scheduleMicrotask(publicar);
    } else {
      publicar();
    }
  }

  void _quitar(_Consulta<Object?> c) {
    if (identical(_consultas[c.clave], c)) _consultas.remove(c.clave);
  }

  void _revivir(_Consulta<Object?> c) {
    if (_cerrado) return;
    _consultas.putIfAbsent(c.clave, () => c);
  }
}

class _Consulta<T> {
  _Consulta(this._avisos, this.clave, this.tablas, this._leer) {
    flujo = Stream<T>.multi(_alEscuchar, isBroadcast: true);
  }

  final AvisosCambios _avisos;
  final String clave;
  final Set<String> tablas;
  final Future<T> Function() _leer;

  late final Stream<T> flujo;
  final _oyentes = <MultiStreamController<T>>{};

  bool _tieneValor = false;
  T? _valor;
  // La tabla cambió mientras nadie escuchaba: hay que releer al volver.
  bool _sucio = false;
  bool _enCurso = false;
  bool _descartada = false;
  int _ultimaLanzada = 0;
  int _ultimaAplicada = 0;
  Timer? _temporizadorLectura;
  Timer? _temporizadorDescarte;

  void _alEscuchar(MultiStreamController<T> oyente) {
    if (_descartada) {
      _descartada = false;
      _avisos._revivir(this);
    }
    _temporizadorDescarte?.cancel();
    _temporizadorDescarte = null;
    _oyentes.add(oyente);
    oyente.onCancel = () {
      _oyentes.remove(oyente);
      if (_oyentes.isEmpty) {
        // Sin quien la vea, su fallo ya no cuenta como problema vivo.
        _avisos._marcarRecuperada(this, diferido: true);
        _empezarDescarte();
      }
    };
    if (_tieneValor) oyente.add(_valor as T);
    // Sin valor y con un intento fallido, el oyente nuevo no recibe el error
    // viejo: la lectura se intenta de nuevo.
    if (_sucio || (!_tieneValor && !_enCurso)) {
      _sucio = false;
      unawaited(_cargar());
    }
  }

  void _empezarDescarte() {
    if (_descartada) return;
    _temporizadorDescarte?.cancel();
    _temporizadorDescarte = Timer(_avisos.descarteSinOyentes, () {
      _temporizadorDescarte = null;
      if (_oyentes.isNotEmpty) return;
      _temporizadorLectura?.cancel();
      _temporizadorLectura = null;
      _descartada = true;
      _avisos._quitar(this);
    });
  }

  // Un cambio de tabla: con oyentes se relee (agrupando avisos seguidos); sin
  // oyentes solo se marca para releer cuando vuelvan.
  void programar() {
    if (_oyentes.isEmpty) {
      _sucio = true;
      return;
    }
    if (_temporizadorLectura != null) return;
    _temporizadorLectura = Timer(_avisos.espera, () {
      _temporizadorLectura = null;
      if (_oyentes.isEmpty) {
        _sucio = true;
        return;
      }
      unawaited(_cargar());
    });
  }

  Future<void>? refrescar({required bool omitirEnCurso}) {
    if (_oyentes.isEmpty) {
      _sucio = true;
      return null;
    }
    if (omitirEnCurso && _enCurso) return null;
    _temporizadorLectura?.cancel();
    _temporizadorLectura = null;
    return _cargar();
  }

  Future<void> _cargar() async {
    final numero = ++_ultimaLanzada;
    _enCurso = true;
    try {
      final resultado = await _leer();
      _terminar(numero, () {
        _valor = resultado;
        _tieneValor = true;
        _sucio = false;
        _avisos._marcarRecuperada(this);
        for (final o in _oyentes.toList()) {
          o.add(resultado);
        }
      });
    } catch (e, pila) {
      final error = traducirErrorDatos(e);
      _terminar(numero, () {
        if (error.esProblemaDeRed && _oyentes.isNotEmpty) {
          _avisos._marcarFallo(this, error);
        }
        if (_tieneValor) {
          // Con valor previo el fallo no llega a los oyentes (perderían lo que
          // ya ven): se conserva el valor y queda marcada para releer.
          _sucio = true;
          return;
        }
        for (final o in _oyentes.toList()) {
          o.addError(error, pila);
        }
      });
    }
  }

  // Una respuesta vieja nunca pisa a una más nueva.
  void _terminar(int numero, void Function() aplicar) {
    if (numero == _ultimaLanzada) _enCurso = false;
    if (_descartada && _oyentes.isEmpty) return;
    if (numero < _ultimaAplicada) return;
    _ultimaAplicada = numero;
    aplicar();
  }

  void cerrar() {
    _temporizadorLectura?.cancel();
    _temporizadorDescarte?.cancel();
    _temporizadorLectura = null;
    _temporizadorDescarte = null;
    _descartada = true;
    for (final o in _oyentes.toList()) {
      o.close();
    }
    _oyentes.clear();
  }
}
