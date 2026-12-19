import 'dart:async';
import 'dart:io' show SocketException;

import 'package:agenda_check/datos/avisos_cambios.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/datos.dart';
import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/errores_datos.dart';
import 'package:agenda_check/main.dart';
import 'package:agenda_check/pantallas/bloqueos_pagina.dart';
import 'package:agenda_check/pantallas/cliente_detalle_pagina.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/pantallas/horario_pagina.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';
import 'package:agenda_check/widgets/error_carga.dart';
import 'package:agenda_check/widgets/franja_sin_conexion.dart';
import 'package:agenda_check/widgets/sesion_scope.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sesion_falsa.dart';

// Interruptores de la nube simulada.
class _Control {
  bool fallaLectura = false;
  bool fallaEscritura = false;
  // Si se pone, las escrituras esperan a que se complete.
  Completer<void>? retener;
  int escrituras = 0;

  void revisarLectura() {
    if (fallaLectura) throw const SocketException('sin red');
  }

  Future<void> alEscribir() async {
    escrituras++;
    final espera = retener;
    if (espera != null) await espera.future;
    if (fallaEscritura) throw ErrorDatos('Fallo de prueba al guardar.');
  }
}

// Datos locales que se comportan como la nube: las consultas vivas pasan por
// AvisosCambios (con sus fallos y reintentos) y las lecturas y escrituras
// pueden fallar a voluntad.
class _DatosInestables extends DatosLocales implements DatosConCierre {
  // ignore: use_super_parameters
  _DatosInestables(BaseDeDatos bd, this.control)
    : _base = DatosLocales(bd),
      super(bd);

  final _Control control;
  final DatosLocales _base;
  final avisos = AvisosCambios(espera: const Duration(milliseconds: 10));

  late final _Clientes _clientes = _Clientes(this);
  late final _Servicios _servicios = _Servicios(this);
  late final _Horarios _horarios = _Horarios(this);
  late final _Bloqueos _bloqueos = _Bloqueos(this);

  @override
  DatosClientes get clientes => _clientes;
  @override
  DatosServicios get servicios => _servicios;
  @override
  DatosHorarios get horarios => _horarios;
  @override
  DatosBloqueos get bloqueos => _bloqueos;

  @override
  ValueListenable<ErrorDatos?> get problema => avisos.problema;

  @override
  Future<void> refrescar() => avisos.refrescarTodo();

  @override
  void cerrar() => avisos.cerrar();
}

class _Clientes implements DatosClientes {
  _Clientes(this.d);
  final _DatosInestables d;
  DatosClientes get _b => d._base.clientes;

  @override
  Stream<List<Cliente>> verClientes() =>
      d.avisos.ver('clientes', {'clientes'}, leerClientes);

  @override
  Future<List<Cliente>> leerClientes() async {
    d.control.revisarLectura();
    return _b.leerClientes();
  }

  @override
  Future<Cliente?> leerCliente(int id) => _b.leerCliente(id);

  @override
  Future<int> crearCliente({
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) async {
    await d.control.alEscribir();
    final id = await _b.crearCliente(
      nombre: nombre,
      telefono: telefono,
      cumpleanos: cumpleanos,
      notas: notas,
    );
    d.avisos.avisar({'clientes'});
    return id;
  }

  @override
  Future<void> editarCliente(
    int id, {
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) async {
    await d.control.alEscribir();
    await _b.editarCliente(
      id,
      nombre: nombre,
      telefono: telefono,
      cumpleanos: cumpleanos,
      notas: notas,
    );
    d.avisos.avisar({'clientes'});
  }
}

class _Servicios implements DatosServicios {
  _Servicios(this.d);
  final _DatosInestables d;
  DatosServicios get _b => d._base.servicios;

  @override
  Stream<List<Servicio>> verServiciosActivos() =>
      d.avisos.ver('servicios', {'servicios'}, leerServiciosActivos);

  @override
  Future<List<Servicio>> leerServiciosActivos() async {
    d.control.revisarLectura();
    return _b.leerServiciosActivos();
  }

  @override
  Future<int> crearServicio({
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) async {
    await d.control.alEscribir();
    final id = await _b.crearServicio(
      nombre: nombre,
      duracionMinutos: duracionMinutos,
      precio: precio,
    );
    d.avisos.avisar({'servicios'});
    return id;
  }

  @override
  Future<void> editarServicio(
    int id, {
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) async {
    await d.control.alEscribir();
    await _b.editarServicio(
      id,
      nombre: nombre,
      duracionMinutos: duracionMinutos,
      precio: precio,
    );
    d.avisos.avisar({'servicios'});
  }

  @override
  Future<void> desactivarServicio(int id) async {
    await d.control.alEscribir();
    await _b.desactivarServicio(id);
    d.avisos.avisar({'servicios'});
  }
}

class _Horarios implements DatosHorarios {
  _Horarios(this.d);
  final _DatosInestables d;
  DatosHorarios get _b => d._base.horarios;

  @override
  Stream<List<HorarioDia>> verHorarios() =>
      d.avisos.ver('horarios', {'horarios_base'}, () async {
        d.control.revisarLectura();
        return _b.verHorarios().first;
      });

  @override
  Future<HorarioDia?> leerHorarioDia(int diaSemana) =>
      _b.leerHorarioDia(diaSemana);

  @override
  Future<void> guardarHorarioDia({
    required int diaSemana,
    required bool abierto,
    required int inicioMinutos,
    required int finMinutos,
  }) async {
    await d.control.alEscribir();
    await _b.guardarHorarioDia(
      diaSemana: diaSemana,
      abierto: abierto,
      inicioMinutos: inicioMinutos,
      finMinutos: finMinutos,
    );
    d.avisos.avisar({'horarios_base'});
  }

  @override
  Future<void> aplicarATodosLosDias({
    required int inicioMinutos,
    required int finMinutos,
  }) async {
    await d.control.alEscribir();
    await _b.aplicarATodosLosDias(
      inicioMinutos: inicioMinutos,
      finMinutos: finMinutos,
    );
    d.avisos.avisar({'horarios_base'});
  }
}

class _Bloqueos implements DatosBloqueos {
  _Bloqueos(this.d);
  final _DatosInestables d;
  DatosBloqueos get _b => d._base.bloqueos;

  @override
  Future<int> crearBloqueo({
    required DateTime inicio,
    required DateTime fin,
    String? motivo,
    bool todoElDia = false,
  }) async {
    await d.control.alEscribir();
    final id = await _b.crearBloqueo(
      inicio: inicio,
      fin: fin,
      motivo: motivo,
      todoElDia: todoElDia,
    );
    d.avisos.avisar({'bloqueos'});
    return id;
  }

  @override
  Future<int> crearSerieBloqueos({
    required DateTime desde,
    required DateTime hasta,
    required Set<int> diasSemana,
    required int inicioMinutos,
    required int finMinutos,
    String? motivo,
  }) async {
    await d.control.alEscribir();
    return _b.crearSerieBloqueos(
      desde: desde,
      hasta: hasta,
      diasSemana: diasSemana,
      inicioMinutos: inicioMinutos,
      finMinutos: finMinutos,
      motivo: motivo,
    );
  }

  @override
  Future<void> borrarBloqueo(int id) async {
    await d.control.alEscribir();
    await _b.borrarBloqueo(id);
    d.avisos.avisar({'bloqueos'});
  }

  @override
  Future<int> borrarSerieDesde(String serieId, DateTime desde) async {
    await d.control.alEscribir();
    return _b.borrarSerieDesde(serieId, desde);
  }

  @override
  Stream<List<Bloqueo>> verBloqueosDesde(DateTime desde) =>
      d.avisos.ver('bloqueos:$desde', {'bloqueos'}, () async {
        d.control.revisarLectura();
        return _b.verBloqueosDesde(desde).first;
      });

  @override
  Stream<List<Bloqueo>> verBloqueosEntre(DateTime desde, DateTime hasta) =>
      _b.verBloqueosEntre(desde, hasta);
}

Widget _app(Widget hijo) => MaterialApp(
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('es')],
  locale: const Locale('es'),
  home: hijo,
);

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

class _Entorno {
  _Entorno(this.bd, this.control, this.datos);
  final BaseDeDatos bd;
  final _Control control;
  final _DatosInestables datos;
}

_Entorno _entorno() {
  final bd = BaseDeDatos(NativeDatabase.memory());
  final control = _Control();
  return _Entorno(bd, control, _DatosInestables(bd, control));
}

Future<void> _cerrar(WidgetTester tester, _Entorno e) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  e.datos.cerrar();
  await tester.runAsync(() => e.bd.close());
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('clientes con error muestra Sin conexión (no el vacío) y '
      'Reintentar la recupera', (tester) async {
    final e = _entorno();
    await tester.runAsync(
      () => e.bd
          .into(e.bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana Pérez')),
    );
    e.control.fallaLectura = true;
    await tester.pumpWidget(_app(ClientesPagina(datos: e.datos)));
    await _esperar(tester);

    expect(find.byType(ErrorCarga), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);
    // El título ya dice "Sin conexión": el mensaje no lo repite.
    expect(find.text('Revisa tu red e inténtalo de nuevo.'), findsOneWidget);
    expect(find.textContaining('Sin conexión a internet'), findsNothing);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.text('Aún no tienes clientes'), findsNothing);
    expect(find.text('Ana Pérez'), findsNothing);

    e.control.fallaLectura = false;
    await tester.tap(find.text('Reintentar'));
    await _esperar(tester);

    expect(find.byType(ErrorCarga), findsNothing);
    expect(find.text('Ana Pérez'), findsOneWidget);

    await _cerrar(tester, e);
  });

  testWidgets('una relectura fallida no borra la lista que ya se veía', (
    tester,
  ) async {
    final e = _entorno();
    await tester.runAsync(
      () => e.bd
          .into(e.bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana Pérez')),
    );
    await tester.pumpWidget(_app(ClientesPagina(datos: e.datos)));
    await _esperar(tester);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(e.datos.problema.value, isNull);

    e.control.fallaLectura = true;
    e.datos.avisos.avisar({'clientes'});
    await _esperar(tester);

    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.byType(ErrorCarga), findsNothing);
    expect(e.datos.problema.value, isNotNull);

    await _cerrar(tester, e);
  });

  testWidgets('Reintentar queda deshabilitado mientras espera', (tester) async {
    final e = _entorno();
    final espera = Completer<void>();
    final datos = _DatosEsperando(e.bd, espera);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ErrorCarga(error: const SocketException('x'), datos: datos),
        ),
      ),
    );
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(datos.refrescos, 1);
    final boton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Reintentar'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(boton.onPressed, isNull);

    espera.complete();
    await tester.pump();
    final despues = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Reintentar'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(despues.onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
    e.datos.cerrar();
    await tester.runAsync(() => e.bd.close());
  });

  testWidgets('guardar un cliente con error conserva lo escrito y muestra el '
      'mensaje', (tester) async {
    final e = _entorno();
    await tester.pumpWidget(_app(ClienteDetallePagina(datos: e.datos)));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Beto Ruiz',
    );
    e.control.fallaEscritura = true;
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Fallo de prueba al guardar.'), findsOneWidget);
    expect(find.byType(ClienteDetallePagina), findsOneWidget);
    expect(find.text('Beto Ruiz'), findsOneWidget);
    // Y se puede volver a intentar.
    e.control.fallaEscritura = false;
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(e.control.escrituras, 2);

    await _cerrar(tester, e);
  });

  testWidgets('un doble toque en Guardar guarda una sola vez', (tester) async {
    final e = _entorno();
    final espera = Completer<void>();
    e.control.retener = espera;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ClienteDetallePagina(datos: e.datos),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Beto Ruiz',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.tap(find.text('Guardar'), warnIfMissed: false);
    await tester.pump();
    expect(e.control.escrituras, 1);
    final boton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar'),
    );
    expect(boton.onPressed, isNull);

    espera.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(e.control.escrituras, 1);
    expect(find.byType(ClienteDetallePagina), findsNothing);

    await _cerrar(tester, e);
  });

  testWidgets('borrar un bloqueo con error deja la fila visible', (
    tester,
  ) async {
    final e = _entorno();
    final manana = DateTime.now().add(const Duration(days: 2));
    final inicio = DateTime(manana.year, manana.month, manana.day, 10);
    await tester.runAsync(
      () => DatosLocales(e.bd).bloqueos.crearBloqueo(
        inicio: inicio,
        fin: inicio.add(const Duration(hours: 1)),
        motivo: 'Comida',
      ),
    );
    await tester.pumpWidget(_app(BloqueosPagina(datos: e.datos)));
    await _esperar(tester);
    expect(find.text('Comida'), findsOneWidget);
    final alto = tester.getSize(find.byType(Card).first).height;

    e.control.fallaEscritura = true;
    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    // La fila sale, falla el borrado y la fila vuelve (cada tramo anima).
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Fallo de prueba al guardar.'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);
    expect(tester.getSize(find.byType(Card).first).height, alto);

    await _cerrar(tester, e);
  });

  testWidgets('confirmar el borrado y salir durante la animación igual borra', (
    tester,
  ) async {
    final e = _entorno();
    final manana = DateTime.now().add(const Duration(days: 2));
    final inicio = DateTime(manana.year, manana.month, manana.day, 10);
    await tester.runAsync(
      () => DatosLocales(e.bd).bloqueos.crearBloqueo(
        inicio: inicio,
        fin: inicio.add(const Duration(hours: 1)),
        motivo: 'Comida',
      ),
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BloqueosPagina(datos: e.datos),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    await _esperar(tester);
    expect(find.text('Comida'), findsOneWidget);

    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    // La fila empieza a salir y la persona sale de la pantalla.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(BloqueosPagina), findsNothing);
    expect(e.control.escrituras, 1);
    final quedan = await tester.runAsync(
      () => DatosLocales(e.bd).bloqueos.verBloqueosDesde(DateTime(2000)).first,
    );
    expect(quedan, isEmpty);

    await _cerrar(tester, e);
  });

  testWidgets('horarios: guardar un día con error muestra el mensaje', (
    tester,
  ) async {
    final e = _entorno();
    await tester.pumpWidget(_app(HorarioPagina(datos: e.datos)));
    await _esperar(tester);

    e.control.fallaEscritura = true;
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fallo de prueba al guardar.'), findsOneWidget);
    // El interruptor sigue en el valor real (cerrado).
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);

    await _cerrar(tester, e);
  });

  testWidgets('servicios: guardar con error conserva el formulario', (
    tester,
  ) async {
    final e = _entorno();
    await tester.pumpWidget(_app(ServiciosPagina(datos: e.datos)));
    await _esperar(tester);
    await tester.tap(
      find.widgetWithText(FloatingActionButton, 'Nuevo servicio'),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del servicio'),
      'Corte',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duración (minutos)'),
      '30',
    );
    e.control.fallaEscritura = true;
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Fallo de prueba al guardar.'), findsOneWidget);
    expect(find.byType(ServicioFormulario), findsOneWidget);
    expect(find.text('Corte'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);

    await _cerrar(tester, e);
  });

  group('franja general', () {
    final negocio = negocioA;

    void tablet(WidgetTester tester) {
      tester.view.physicalSize = const Size(1152, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('aparece con un problema de conexión y desaparece al '
        'recuperarse', (tester) async {
      tablet(tester);
      final control = ControlSesion(
        SesionFalsa(usuario: usuarioPrueba, negocios: [negocio]),
      );
      final e = _entorno();
      await tester.runAsync(
        () => DatosLocales(e.bd).ajustes.guardarNombreNegocio(negocio.nombre),
      );
      await tester.pumpWidget(
        AgendaCheckApp(
          datos: DatosLocales(e.bd),
          control: control,
          datosDeNegocio: (_) => e.datos,
        ),
      );
      await _esperar(tester);
      expect(find.text(textoFranjaSinConexion), findsNothing);

      // El calendario del inicio escucha los horarios.
      e.control.fallaLectura = true;
      e.datos.avisos.avisar({'horarios_base'});
      await _esperar(tester);
      expect(find.text(textoFranjaSinConexion), findsOneWidget);

      e.control.fallaLectura = false;
      await tester.tap(find.text('Reintentar'));
      await _esperar(tester);
      expect(find.text(textoFranjaSinConexion), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => e.bd.close());
    });

    testWidgets('sin datos de la nube el árbol no cambia', (tester) async {
      tablet(tester);
      final e = _entorno();
      await tester.runAsync(
        () => DatosLocales(e.bd).ajustes.guardarNombreNegocio('Mi negocio'),
      );
      await tester.pumpWidget(AgendaCheckApp(datos: DatosLocales(e.bd)));
      await _esperar(tester);
      expect(find.byType(ConFranjaSinConexion), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      e.datos.cerrar();
      await tester.runAsync(() => e.bd.close());
    });
  });
}

// Datos cuyo refrescar espera a que se complete [espera].
class _DatosEsperando extends DatosLocales {
  _DatosEsperando(super.bd, this.espera);

  final Completer<void> espera;
  int refrescos = 0;

  @override
  Future<void> refrescar() {
    refrescos++;
    return espera.future;
  }
}
