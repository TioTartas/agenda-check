import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logica/recordatorio.dart';

/// Notificaciones del sistema para el recordatorio de respaldo.
/// Todas las funciones son seguras: si el plugin no está disponible, no lanzan.
class Notificaciones {
  Notificaciones._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  static const int _idBase = 100;
  static const int _cantidad = 8;

  static Future<void> iniciar() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final zona = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zona.identifier));
      } catch (e) {
        debugPrint('Notificaciones: zona horaria no disponible: $e');
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _listo = true;
    } catch (e) {
      debugPrint('Notificaciones: no se pudo iniciar: $e');
    }
  }

  /// Pide el permiso de notificaciones (Android 13+). Devuelve si está concedido.
  static Future<bool> pedirPermiso() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (e) {
      debugPrint('Notificaciones: no se pudo pedir permiso: $e');
      return false;
    }
  }

  /// Cancela los recordatorios programados (también los que dejó una versión
  /// anterior de la app).
  static Future<void> cancelarRecordatorios() async {
    if (!_listo) return;
    try {
      for (var i = 0; i < _cantidad; i++) {
        await _plugin.cancel(id: _idBase + i);
      }
    } catch (e) {
      debugPrint('Notificaciones: no se pudo cancelar: $e');
    }
  }

  /// Cancela los recordatorios anteriores y programa los próximos.
  static Future<void> programarRecordatorios({
    required int dia,
    required int minutos,
    DateTime? ultimoRespaldo,
  }) async {
    if (!_listo) return;
    await cancelarRecordatorios();
    try {
      final fechas = proximosRecordatorios(
        dia: dia,
        minutos: minutos,
        ahora: DateTime.now(),
        ultimoRespaldo: ultimoRespaldo,
        cuantos: _cantidad,
      );
      const detalles = NotificationDetails(
        android: AndroidNotificationDetails(
          'respaldo',
          'Recordatorio de respaldo',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      for (var i = 0; i < fechas.length; i++) {
        final f = fechas[i];
        await _plugin.zonedSchedule(
          id: _idBase + i,
          title: 'Respaldo semanal',
          body: 'No has hecho tu respaldo de esta semana. Toca para respaldar.',
          scheduledDate: tz.TZDateTime(
            tz.local,
            f.year,
            f.month,
            f.day,
            f.hour,
            f.minute,
          ),
          notificationDetails: detalles,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Notificaciones: no se pudo programar: $e');
    }
  }
}
