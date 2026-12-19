import 'dart:async';
import 'dart:convert';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/datos/sesion.dart';
import 'package:agenda_check/datos/subida_respaldo.dart';
import 'package:agenda_check/pantallas/ajustes_pagina.dart';
import 'package:agenda_check/widgets/sesion_scope.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sesion_falsa.dart';

// Datos locales que ofrecen una subida (como los de la nube).
class _DatosConSubida extends DatosLocales {
  _DatosConSubida(super.bd, this._subida);
  final DatosSubida? _subida;

  @override
  DatosSubida? get subida => _subida;
}

class _SubidaFalsa implements DatosSubida {
  final subidas = <SubidaPreparada>[];
  Completer<void>? espera;
  Object? error;

  @override
  Future<void> subir(SubidaPreparada s) async {
    subidas.add(s);
    await espera?.future;
    if (error != null) throw error!;
  }
}

Map<String, dynamic> _cita(int id, String inicio, String fin) => {
  'id': id,
  'clienteId': 1,
  'inicio': inicio,
  'fin': fin,
  'estado': 'programada',
  'notas': null,
};

String _respaldo(List<Map<String, dynamic>> citas) => jsonEncode({
  'app': 'AgendaCheck',
  'formato': 1,
  'versionApp': '1.0',
  'versionBaseDeDatos': 8,
  'creadoEl': '2026-03-11T11:00:00.000',
  'tablas': {
    'ajustes': [
      {'clave': 'nombre_negocio', 'valor': 'Estudio Luna'},
    ],
    'clientes': [
      {
        'id': 1,
        'nombre': 'Ana',
        'telefono': null,
        'cumpleanos': null,
        'notas': null,
        'fidelidadDesde': null,
        'promocionId': null,
        'creadaEn': '2026-01-01T10:00:00.000',
      },
    ],
    'citas': citas,
  },
});

final _bueno = _respaldo([
  _cita(1, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
  _cita(2, '2026-03-11T11:00:00.000', '2026-03-11T12:00:00.000'),
]);

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final boton = find.widgetWithText(OutlinedButton, 'Subir respaldo a la nube');
  final botonSubir = find.widgetWithText(FilledButton, 'Subir');

  Future<BaseDeDatos> montar(
    WidgetTester tester, {
    DatosSubida? subida,
    String? rol = 'dueno',
    Future<String?> Function()? elegir,
    Size tamano = const Size(400, 900),
    String nombreNegocio = 'Negocio A',
  }) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    final control = ControlSesion(
      SesionFalsa(usuario: usuarioPrueba, negocios: const [negocioA]),
    );
    if (rol != null) {
      control.fijarNegocio(
        NegocioActivo(
          id: 1,
          nombre: nombreNegocio,
          zonaHoraria: 'America/Mexico_City',
          rol: rol,
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: SesionScope(
          control: control,
          child: AjustesPagina(
            datos: _DatosConSubida(bd, subida),
            elegirRespaldo: elegir ?? () async => _bueno,
          ),
        ),
      ),
    );
    await _esperar(tester);
    return bd;
  }

  Future<void> tocarBoton(WidgetTester tester) async {
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  group('visibilidad', () {
    testWidgets('el dueño con datos de la nube ve el botón', (tester) async {
      final bd = await montar(tester, subida: _SubidaFalsa());
      expect(boton, findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
      await _cerrar(tester, bd);
    });

    testWidgets('un empleado no lo ve', (tester) async {
      final bd = await montar(tester, subida: _SubidaFalsa(), rol: 'empleado');
      expect(boton, findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      await _cerrar(tester, bd);
    });

    testWidgets('con datos locales no lo ve', (tester) async {
      final bd = await montar(tester, subida: null);
      expect(boton, findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      await _cerrar(tester, bd);
    });

    testWidgets('sin negocio activo no lo ve', (tester) async {
      final bd = await montar(tester, subida: _SubidaFalsa(), rol: null);
      expect(boton, findsNothing);
      await _cerrar(tester, bd);
    });
  });

  group('flujo', () {
    testWidgets('el resumen informa y cancelar no sube nada', (tester) async {
      final falsa = _SubidaFalsa();
      final bd = await montar(tester, subida: falsa);
      await tocarBoton(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.textContaining('Respaldo del 11/03/2026 11:00'),
        findsOneWidget,
      );
      expect(find.textContaining('1 clientes, 2 citas'), findsOneWidget);
      expect(
        find.textContaining('Negocio de destino: Negocio A'),
        findsOneWidget,
      );
      expect(find.textContaining('"Estudio Luna"'), findsOneWidget);
      expect(
        find.text('Solo funciona si el negocio de la nube está vacío.'),
        findsOneWidget,
      );
      expect(
        find.text('El logo y las imágenes de las citas no se suben todavía.'),
        findsOneWidget,
      );
      expect(
        find.text('Tus datos de este dispositivo no se modifican.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(falsa.subidas, isEmpty);
      // El botón vuelve a estar disponible.
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNotNull);
      await _cerrar(tester, bd);
    });

    testWidgets('no repite el nombre si es igual al del negocio', (
      tester,
    ) async {
      final bd = await montar(
        tester,
        subida: _SubidaFalsa(),
        nombreNegocio: 'Estudio Luna',
      );
      await tocarBoton(tester);
      expect(
        find.textContaining('Negocio de destino: Estudio Luna'),
        findsOneWidget,
      );
      expect(find.textContaining('se llamará'), findsNothing);
      await _cerrar(tester, bd);
    });

    testWidgets('cancelar el selector no hace nada', (tester) async {
      final falsa = _SubidaFalsa();
      final bd = await montar(tester, subida: falsa, elegir: () async => null);
      await tocarBoton(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(falsa.subidas, isEmpty);
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNotNull);
      await _cerrar(tester, bd);
    });

    testWidgets('con citas encimadas las lista y no deja subir', (
      tester,
    ) async {
      final falsa = _SubidaFalsa();
      final bd = await montar(
        tester,
        subida: falsa,
        elegir: () async => _respaldo([
          for (var i = 1; i <= 30; i++)
            _cita(i, '2026-03-11T10:00:00.000', '2026-03-11T11:00:00.000'),
        ]),
      );
      await tocarBoton(tester);

      expect(find.text('El respaldo tiene citas encimadas'), findsOneWidget);
      expect(botonSubir, findsNothing);
      expect(find.text('Entendido'), findsOneWidget);
      // 435 pares: se muestran 20 y el resto se resume.
      expect(
        find.textContaining('Ana, 11/03/2026 10:00 a 11:00'),
        findsWidgets,
      );
      expect(find.text('y 415 más'), findsOneWidget);

      await tester.tap(find.text('Entendido'));
      await tester.pump(const Duration(seconds: 1));
      expect(falsa.subidas, isEmpty);
      await _cerrar(tester, bd);
    });

    testWidgets('un archivo que no es un respaldo muestra el error', (
      tester,
    ) async {
      final falsa = _SubidaFalsa();
      final bd = await montar(
        tester,
        subida: falsa,
        elegir: () async => 'esto no es json',
      );
      await tocarBoton(tester);
      expect(
        find.text('El archivo no es un respaldo de Agenda Check.'),
        findsOneWidget,
      );
      expect(falsa.subidas, isEmpty);
      await _cerrar(tester, bd);
    });

    testWidgets('subir: progreso bloqueado, mensaje y nombre nuevo', (
      tester,
    ) async {
      final falsa = _SubidaFalsa()..espera = Completer<void>();
      final bd = await montar(tester, subida: falsa);
      await tocarBoton(tester);
      await tester.tap(botonSubir);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Subiendo: progreso a la vista y el botón bloqueado.
      expect(falsa.subidas, hasLength(1));
      expect(find.text('Subiendo el respaldo…'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNull);
      // No se puede descartar tocando fuera.
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Subiendo el respaldo…'), findsOneWidget);

      falsa.espera!.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Subiendo el respaldo…'), findsNothing);
      expect(
        find.text(
          'Respaldo subido: 1 clientes, 2 citas, 0 servicios, '
          '0 promociones, 0 premios, 0 bloqueos.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNotNull);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Estudio Luna',
      );
      expect(falsa.subidas.single.conteos['citas'], 2);
      await _cerrar(tester, bd);
    });

    testWidgets('si falla, muestra el error y cierra el progreso', (
      tester,
    ) async {
      final falsa = _SubidaFalsa()
        ..error = ErrorDatos(
          'Este negocio ya tiene datos. El respaldo solo se puede subir a un '
          'negocio vacío.',
        );
      final bd = await montar(tester, subida: falsa);
      await tocarBoton(tester);
      await tester.tap(botonSubir);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Subiendo el respaldo…'), findsNothing);
      expect(
        find.textContaining('Este negocio ya tiene datos.'),
        findsOneWidget,
      );
      expect(find.textContaining('Respaldo subido'), findsNothing);
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNotNull);
      // El nombre no cambia si no se subió.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isNot('Estudio Luna'),
      );
      await _cerrar(tester, bd);
    });

    testWidgets('un error inesperado muestra un texto genérico', (
      tester,
    ) async {
      final falsa = _SubidaFalsa()..error = StateError('x');
      final bd = await montar(tester, subida: falsa);
      await tocarBoton(tester);
      await tester.tap(botonSubir);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('No se pudo subir el respaldo. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      await _cerrar(tester, bd);
    });

    testWidgets('un doble toque no abre dos selectores ni sube dos veces', (
      tester,
    ) async {
      final falsa = _SubidaFalsa();
      final selector = Completer<String?>();
      var abiertos = 0;
      final bd = await montar(
        tester,
        subida: falsa,
        elegir: () {
          abiertos++;
          return selector.future;
        },
      );
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pump();
      // Con el selector abierto el botón ya está bloqueado.
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNull);
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      expect(abiertos, 1);

      selector.complete(_bueno);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(botonSubir);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(falsa.subidas, hasLength(1));
      await _cerrar(tester, bd);
    });

    testWidgets('también cabe en una tablet', (tester) async {
      final bd = await montar(
        tester,
        subida: _SubidaFalsa(),
        tamano: const Size(1152, 720),
      );
      await tocarBoton(tester);
      expect(find.text('Cancelar'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pump(const Duration(seconds: 1));
      await _cerrar(tester, bd);
    });
  });
}
