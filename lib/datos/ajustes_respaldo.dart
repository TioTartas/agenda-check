import 'package:shared_preferences/shared_preferences.dart';

import '../servicios/notificaciones.dart';
import 'base_de_datos.dart';

enum DestinoRespaldo { local, nube }

const int minutosPorDefecto = 18 * 60;

/// Ajustes del respaldo guardados en SharedPreferences.
class AjustesRespaldo {
  AjustesRespaldo._(this._prefs);

  final SharedPreferences _prefs;

  static const _kUltimo = 'respaldo_ultimo';
  static const _kDia = 'respaldo_dia';
  static const _kMinutos = 'respaldo_minutos';
  static const _kDestino = 'respaldo_destino';

  static Future<AjustesRespaldo> cargar() async =>
      AjustesRespaldo._(await SharedPreferences.getInstance());

  DateTime? get ultimoRespaldo {
    final ms = _prefs.getInt(_kUltimo);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  int get diaRecordatorio => _prefs.getInt(_kDia) ?? 5;

  /// null = usar el fin de la jornada de ese día.
  int? get minutosRecordatorio => _prefs.getInt(_kMinutos);

  DestinoRespaldo get destino {
    final nombre = _prefs.getString(_kDestino);
    return DestinoRespaldo.values.firstWhere(
      (d) => d.name == nombre,
      orElse: () => DestinoRespaldo.nube,
    );
  }

  Future<void> guardarUltimoRespaldo(DateTime fecha) =>
      _prefs.setInt(_kUltimo, fecha.millisecondsSinceEpoch);

  /// [minutos] null = usar el fin de la jornada.
  Future<void> guardarRecordatorio(int dia, int? minutos) async {
    await _prefs.setInt(_kDia, dia);
    if (minutos == null) {
      await _prefs.remove(_kMinutos);
    } else {
      await _prefs.setInt(_kMinutos, minutos);
    }
  }

  Future<void> guardarDestino(DestinoRespaldo destino) =>
      _prefs.setString(_kDestino, destino.name);

  /// Los minutos guardados, o el fin de jornada del día, o 18:00.
  /// [esFinDeJornada] es true solo cuando se usa el fin de una jornada abierta.
  Future<({int minutos, bool esFinDeJornada})> horaEfectiva(
    BaseDeDatos bd,
  ) async {
    final guardados = minutosRecordatorio;
    if (guardados != null) return (minutos: guardados, esFinDeJornada: false);
    final fila = await (bd.select(
      bd.horariosBase,
    )..where((t) => t.diaSemana.equals(diaRecordatorio))).getSingleOrNull();
    if (fila == null || !fila.abierto) {
      return (minutos: minutosPorDefecto, esFinDeJornada: false);
    }
    return (minutos: fila.horaFinMinutos, esFinDeJornada: true);
  }

  Future<int> minutosEfectivos(BaseDeDatos bd) async =>
      (await horaEfectiva(bd)).minutos;

  /// Guarda [fecha] como último respaldo solo si no hay uno o es más reciente.
  Future<void> guardarUltimoSiMasReciente(DateTime fecha) async {
    final actual = ultimoRespaldo;
    if (actual == null || fecha.isAfter(actual)) {
      await guardarUltimoRespaldo(fecha);
    }
  }
}

/// Lee los ajustes y reprograma las notificaciones del recordatorio.
/// No lanza: si algo falla solo lo registra.
Future<void> reprogramarRecordatorio(BaseDeDatos bd) async {
  try {
    final ajustes = await AjustesRespaldo.cargar();
    final minutos = await ajustes.minutosEfectivos(bd);
    await Notificaciones.programarRecordatorios(
      dia: ajustes.diaRecordatorio,
      minutos: minutos,
      ultimoRespaldo: ajustes.ultimoRespaldo,
    );
  } catch (e) {
    // ignore: avoid_print
    print('No se pudo reprogramar el recordatorio: $e');
  }
}
