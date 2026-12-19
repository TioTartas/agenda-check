import 'dart:io';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/adjuntos_almacen.dart';
import 'package:agenda_check/datos/adjuntos_repo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/datos.dart' show DatosAdjuntos;
import 'package:agenda_check/pantallas/cita_detalle_pagina.dart';
import 'package:agenda_check/pantallas/cita_formulario_pagina.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'ayuda_citas.dart';

Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}

// Datos como los de la nube: sin imágenes de citas.
class _DatosSinImagenes extends DatosLocales {
  _DatosSinImagenes(super.bd);

  @override
  DatosAdjuntos? get adjuntos => null;
}

void main() {
  late Directory tmp;
  late AdjuntosAlmacen almacen;
  late BaseDeDatos bd;
  final n = DateTime.now();
  final manana = DateTime(n.year, n.month, n.day + 1);

  // Crea archivos de prueba y devuelve una ElegirImagenes falsa que entrega
  // [cuantas] rutas cada vez.
  Future<List<String>> crearOrigenes(WidgetTester t, int total) async {
    return (await t.runAsync(() async {
      final o = await Directory(p.join(tmp.path, 'origen')).create();
      return [
        for (var i = 0; i < total; i++)
          (await File(p.join(o.path, 'f$i.jpg')).writeAsBytes([i, 1, 2])).path,
      ];
    }))!;
  }

  ElegirImagenes falsa(List<String> rutas, {int cuantas = 2}) {
    var sig = 0;
    return (maximo) async {
      final r = rutas.skip(sig).take(cuantas).take(maximo).toList();
      sig += r.length;
      return r;
    };
  }

  List<String> enAlmacen() => almacen.carpeta.existsSync()
      ? [for (final f in almacen.carpeta.listSync()) f.path]
      : [];

  Future<void> preparar(WidgetTester t) async {
    t.view.physicalSize = const Size(1000, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('imagenes_ui');
      almacen = AdjuntosAlmacen(Directory(p.join(tmp.path, 'base')));
      almacenAdjuntos = almacen;
      bd = BaseDeDatos(NativeDatabase.memory());
      for (var d = 1; d <= 7; d++) {
        await bd
            .into(bd.horariosBase)
            .insert(
              HorariosBaseCompanion.insert(
                diaSemana: d,
                horaInicioMinutos: 9 * 60,
                horaFinMinutos: 19 * 60,
              ),
            );
      }
      await bd
          .into(bd.servicios)
          .insert(
            ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
          );
      await bd
          .into(bd.clientes)
          .insert(ClientesCompanion.insert(nombre: 'Ana'));
    });
  }

  Future<void> cerrar(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await t.runAsync(() async {
      await bd.close();
      await tmp.delete(recursive: true);
    });
  }

  Future<void> hastaHora(WidgetTester t) async {
    await t.tap(find.text('Ana'));
    await t.pump(const Duration(seconds: 1));
    await _esperar(t);
    await t.tap(find.text('Manicure'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Continuar'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Siguiente'));
    await t.pump(const Duration(seconds: 1));
    await _esperar(t);
  }

  Future<void> abrirForm(WidgetTester t, ElegirImagenes e) async {
    await t.pumpWidget(
      MaterialApp(
        home: CitaFormularioPagina(
          datos: DatosLocales(bd),
          fechaInicial: manana,
          horaInicial: DateTime(manana.year, manana.month, manana.day, 9),
          elegirImagenes: e,
        ),
      ),
    );
    await _esperar(t);
    await hastaHora(t);
  }

  group('formulario', () {
    testWidgets('agregar, quitar y guardar crea la cita con 1 imagen', (
      tester,
    ) async {
      await preparar(tester);
      final rutas = await crearOrigenes(tester, 2);
      await abrirForm(tester, falsa(rutas));
      expect(find.text('Imágenes (0/5)'), findsOneWidget);
      await tester.tap(find.text('Agregar'));
      await _esperar(tester);
      expect(find.text('Imágenes (2/5)'), findsOneWidget);
      await tester.tap(find.byTooltip('Quitar imagen').first);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Imágenes (1/5)'), findsOneWidget);

      await tester.tap(find.text('Guardar cita'));
      await _esperar(tester);
      await _esperar(tester);
      await _esperar(tester);
      final filas = (await tester.runAsync(
        () => bd.select(bd.citaAdjuntos).get(),
      ))!;
      expect(filas, hasLength(1));
      expect(enAlmacen(), hasLength(1));
      expect(p.basename(enAlmacen().first), filas.first.archivo);
      await cerrar(tester);
    });

    testWidgets('si la hora ya no está libre no quedan archivos', (
      tester,
    ) async {
      await preparar(tester);
      final rutas = await crearOrigenes(tester, 2);
      await abrirForm(tester, falsa(rutas));
      await tester.tap(find.text('Agregar'));
      await _esperar(tester);
      // Alguien ocupa las 9:00 mientras tanto.
      await tester.runAsync(() async {
        final inicio = DateTime(manana.year, manana.month, manana.day, 9);
        await insertarCitaDirecta(
          bd,
          clienteId: 1,
          servicioId: 1,
          inicio: inicio,
          fin: inicio.add(const Duration(hours: 1)),
        );
      });
      await tester.tap(find.text('Guardar cita'));
      await _esperar(tester);
      await _esperar(tester);
      await _esperar(tester);
      expect(
        (await tester.runAsync(() => bd.select(bd.citaAdjuntos).get()))!,
        isEmpty,
      );
      expect(enAlmacen(), isEmpty);
      await cerrar(tester);
    });

    testWidgets('si falla la copia muestra un mensaje y se puede reintentar', (
      tester,
    ) async {
      await preparar(tester);
      final rutas = await crearOrigenes(tester, 2);
      almacenAdjuntos = _AlmacenQueFalla(almacen.base);
      await abrirForm(tester, falsa(rutas));
      await tester.tap(find.text('Agregar'));
      await _esperar(tester);
      await tester.tap(find.text('Guardar cita'));
      await _esperar(tester);
      expect(
        find.text('No se pudo guardar la cita. Intenta de nuevo.'),
        findsOneWidget,
      );
      expect(
        (await tester.runAsync(() => bd.select(bd.citas).get()))!,
        isEmpty,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Guardar cita'),
            )
            .onPressed,
        isNotNull,
      );
      await cerrar(tester);
    });

    testWidgets('sin imágenes disponibles (nube) no se ofrecen', (
      tester,
    ) async {
      await preparar(tester);
      final rutas = await crearOrigenes(tester, 2);
      await tester.pumpWidget(
        MaterialApp(
          home: CitaFormularioPagina(
            datos: _DatosSinImagenes(bd),
            fechaInicial: manana,
            horaInicial: DateTime(manana.year, manana.month, manana.day, 9),
            elegirImagenes: falsa(rutas),
          ),
        ),
      );
      await _esperar(tester);
      await hastaHora(tester);
      expect(find.text('Notas (opcional)'), findsOneWidget);
      expect(find.textContaining('Imágenes'), findsNothing);
      expect(find.text('Agregar'), findsNothing);
      await cerrar(tester);
    });

    testWidgets('al reprogramar no aparece la sección', (tester) async {
      await preparar(tester);
      final d = (await tester.runAsync(() async {
        final inicio = DateTime(manana.year, manana.month, manana.day, 15);
        final id = await insertarCitaDirecta(
          bd,
          clienteId: 1,
          servicioId: 1,
          inicio: inicio,
          fin: inicio.add(const Duration(hours: 1)),
        );
        return leerCita(bd, id);
      }))!;
      await tester.pumpWidget(
        MaterialApp(
          home: CitaFormularioPagina(datos: DatosLocales(bd), reprogramar: d),
        ),
      );
      await _esperar(tester);
      await _esperar(tester);
      expect(find.textContaining('Imágenes'), findsNothing);
      await cerrar(tester);
    });
  });

  group('detalle', () {
    Future<int> citaConDetalle(WidgetTester t) async {
      return (await t.runAsync(() async {
        final inicio = DateTime.now().subtract(const Duration(hours: 2));
        return insertarCitaDirecta(
          bd,
          clienteId: 1,
          servicioId: 1,
          inicio: inicio,
          fin: inicio.add(const Duration(hours: 1)),
        );
      }))!;
    }

    Future<void> abrir(WidgetTester t, int id, ElegirImagenes e) async {
      await t.pumpWidget(
        MaterialApp(
          home: CitaDetallePagina(
            datos: DatosLocales(bd),
            citaId: id,
            elegirImagenes: e,
          ),
        ),
      );
      await _esperar(t);
      await _esperar(t);
      await _esperar(t);
    }

    testWidgets('sin imágenes disponibles (nube) no hay sección', (
      tester,
    ) async {
      await preparar(tester);
      final id = await citaConDetalle(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: CitaDetallePagina(
            datos: _DatosSinImagenes(bd),
            citaId: id,
            elegirImagenes: falsa(const []),
          ),
        ),
      );
      await _esperar(tester);
      await _esperar(tester);
      expect(find.text('Estado'), findsOneWidget);
      expect(find.textContaining('Imágenes'), findsNothing);
      await cerrar(tester);
    });

    testWidgets('agregar muestra miniaturas y contador; con 5 no hay Agregar', (
      tester,
    ) async {
      await preparar(tester);
      final id = await citaConDetalle(tester);
      final rutas = await crearOrigenes(tester, 5);
      await abrir(tester, id, falsa(rutas, cuantas: 3));
      expect(find.text('Imágenes (0/5)'), findsOneWidget);
      await tester.tap(find.text('Agregar'));
      await _esperar(tester);
      await _esperar(tester);
      expect(find.text('Imágenes (3/5)'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(3));
      await tester.tap(find.text('Agregar'));
      await _esperar(tester);
      await _esperar(tester);
      expect(find.text('Imágenes (5/5)'), findsOneWidget);
      expect(find.text('Agregar'), findsNothing);
      await cerrar(tester);
    });

    testWidgets('el visor muestra "1 de 2" y quitar con confirmación borra', (
      tester,
    ) async {
      await preparar(tester);
      final id = await citaConDetalle(tester);
      final rutas = await crearOrigenes(tester, 2);
      await tester.runAsync(() => agregarAdjuntos(bd, almacen, id, rutas));
      await abrir(tester, id, falsa(const []));
      expect(find.text('Imágenes (2/5)'), findsOneWidget);
      await tester.tap(find.byType(Image).first);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1 de 2'), findsOneWidget);
      // El título se ve claro sobre el fondo negro.
      final titulo = tester.widget<DefaultTextStyle>(
        find
            .ancestor(
              of: find.text('1 de 2'),
              matching: find.byType(DefaultTextStyle),
            )
            .first,
      );
      expect(titulo.style.color, Colors.white);
      // Deslizar cambia de imagen.
      await tester.fling(find.byType(PageView), const Offset(-500, 0), 2000);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2 de 2'), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(500, 0), 2000);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1 de 2'), findsOneWidget);

      await tester.tap(find.text('Quitar'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('¿Quitar esta imagen?'), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pump(const Duration(seconds: 1));
      expect(
        (await tester.runAsync(() => bd.select(bd.citaAdjuntos).get()))!,
        hasLength(2),
      );

      await tester.tap(find.text('Quitar'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Sí, quitar'));
      await _esperar(tester);
      await _esperar(tester);
      expect(find.text('1 de 1'), findsOneWidget);
      expect(
        (await tester.runAsync(() => bd.select(bd.citaAdjuntos).get()))!,
        hasLength(1),
      );
      expect(enAlmacen(), hasLength(1));
      await cerrar(tester);
    });
  });
}

class _AlmacenQueFalla extends AdjuntosAlmacen {
  _AlmacenQueFalla(super.base);

  @override
  Future<String> guardar(String rutaOrigen) =>
      throw const FileSystemException('sin espacio');
}
