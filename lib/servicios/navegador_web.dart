import 'dart:js_interop';

@JS('Date')
extension type _Fecha._(JSObject _) implements JSObject {
  external _Fecha(int milisegundos);
  external String toLocaleString(String idioma, _Opciones opciones);
}

extension type _Opciones._(JSObject _) implements JSObject {
  external factory _Opciones({String timeZone});
}

extension type _Evento._(JSObject _) implements JSObject {
  external void preventDefault();
  external set returnValue(String valor);
}

@JS('addEventListener')
external void _escuchar(String evento, JSFunction funcion);

@JS('removeEventListener')
external void _dejarDeEscuchar(String evento, JSFunction funcion);

// Hora de pared en [zona] en ese instante, en un DateTime UTC. Null si el
// navegador no conoce la zona.
DateTime? horaEnZona(String zona, DateTime instante) {
  try {
    // El sueco escribe la fecha como ISO: 2026-12-20 00:12:51.
    final texto = _Fecha(instante.millisecondsSinceEpoch)
        .toLocaleString('sv-SE', _Opciones(timeZone: zona));
    return DateTime.tryParse('${texto.replaceFirst(' ', 'T')}Z');
  } catch (_) {
    return null;
  }
}

final JSFunction _preguntar = ((_Evento e) {
  e.preventDefault();
  // Lo piden los navegadores más viejos.
  e.returnValue = '1';
}).toJS;

// Con true, el navegador pide confirmación antes de recargar o cerrar. El texto
// lo pone el navegador.
void avisarAlSalir(bool avisar) => avisar
    ? _escuchar('beforeunload', _preguntar)
    : _dejarDeEscuchar('beforeunload', _preguntar);
