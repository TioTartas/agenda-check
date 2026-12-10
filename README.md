# Agenda Check

Agenda de citas para negocios de servicios. Pensada para tablets Android, con
todos los datos guardados en el dispositivo (sin nube ni cuentas).

Incluye:

- Clientes con su historial de citas.
- Catálogo de servicios con duración y precio.
- Agenda con vistas de día y calendario.
- Jornada laboral y bloqueos de horario.
- Fidelidad: promociones y premios pendientes.
- Respaldos en JSON para guardar y restaurar los datos, con recordatorio semanal.
- Nombre del negocio y colores personalizables.

## Cómo correrla

```
flutter pub get
flutter run
```

## Pruebas

```
flutter test
```

## Íconos

Para regenerar los íconos de la app:

```
flutter test tool/generar_iconos_test.dart
```

## Base de datos

El código de la base de datos (drift) es generado. Si cambias las tablas,
regéneralo con:

```
dart run build_runner build --delete-conflicting-outputs
```
