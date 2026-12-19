import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/datos_locales.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/pantallas/clientes_pagina.dart';
import 'package:agenda_check/pantallas/servicios_pagina.dart';
import 'package:agenda_check/widgets/barra_lateral.dart';
import 'package:agenda_check/widgets/observador_rutas.dart';

Future<BaseDeDatos> _crearBd(WidgetTester tester) async =>
    (await tester.runAsync(() async => BaseDeDatos(NativeDatabase.memory())))!;

Future<void> _datos(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

// Home simple que no tiene barra; abre ClientesPagina con un botón.
class _Home extends StatelessWidget {
  const _Home({required this.bd});
  final BaseDeDatos bd;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ClientesPagina(datos: DatosLocales(bd)),
          ),
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
}

Finder _enBarra(Finder f) =>
    find.descendant(of: find.byType(BarraLateral), matching: f);

Future<BaseDeDatos> _abrirClientes(WidgetTester tester, Size tam) async {
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bd = await _crearBd(tester);
  await tester.pumpWidget(MaterialApp(home: _Home(bd: bd)));
  await tester.tap(find.text('Abrir'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await _datos(tester);
  return bd;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('A 1152x720 se ve la barra con sus destinos y sin flecha', (
    tester,
  ) async {
    final bd = await _abrirClientes(tester, const Size(1152, 720));
    expect(find.byType(BarraLateral), findsOneWidget);
    for (final s in Seccion.values) {
      expect(_enBarra(find.text(s.etiqueta)), findsOneWidget);
    }
    expect(_enBarra(find.text('Inicio')), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(tester.takeException(), isNull);

    // 'Clientes' es el destino marcado.
    final marcado = tester.widgetList<Semantics>(
      find.descendant(
        of: find.byType(BarraLateral),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.selected == true,
        ),
      ),
    );
    expect(marcado.length, 1);
    expect(marcado.single.properties.label, 'Clientes');
    await _cerrar(tester, bd);
  });

  testWidgets('A 1152x600 no hay overflow', (tester) async {
    final bd = await _abrirClientes(tester, const Size(1152, 600));
    expect(find.byType(BarraLateral), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _cerrar(tester, bd);
  });

  testWidgets('Tocar otra sección reemplaza la página sin apilar', (
    tester,
  ) async {
    final bd = await _abrirClientes(tester, const Size(1152, 720));
    // Tocar la sección actual no hace nada.
    await tester.tap(_enBarra(find.text('Clientes')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ClientesPagina), findsOneWidget);

    await tester.tap(_enBarra(find.text('Servicios')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _datos(tester);
    expect(find.byType(ServiciosPagina), findsOneWidget);
    expect(find.byType(ClientesPagina), findsNothing);

    // Un solo atrás regresa al home.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Abrir'), findsOneWidget);
    expect(find.byType(ServiciosPagina), findsNothing);
    await _cerrar(tester, bd);
  });

  testWidgets('Tocar Inicio regresa al home', (tester) async {
    final bd = await _abrirClientes(tester, const Size(1152, 720));
    await tester.tap(_enBarra(find.text('Inicio')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Abrir'), findsOneWidget);
    expect(find.byType(ClientesPagina), findsNothing);
    await _cerrar(tester, bd);
  });

  testWidgets('A 800x600 no hay barra y sí hay flecha de atrás', (
    tester,
  ) async {
    final bd = await _abrirClientes(tester, const Size(800, 600));
    expect(find.byType(BarraLateral), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await _cerrar(tester, bd);
  });

  testWidgets('El observador avisa al volver con didPopNext', (tester) async {
    final bd = await _crearBd(tester);
    var avisos = 0;
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observadorRutas],
        home: _Aviso(onVuelve: () => avisos++),
      ),
    );
    await tester.tap(find.text('Ir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(avisos, 0);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(avisos, 1);
    await _cerrar(tester, bd);
  });
}

class _Aviso extends StatefulWidget {
  const _Aviso({required this.onVuelve});
  final VoidCallback onVuelve;

  @override
  State<_Aviso> createState() => _AvisoState();
}

class _AvisoState extends State<_Aviso> with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    observadorRutas.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() => widget.onVuelve();

  @override
  void dispose() {
    observadorRutas.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const Scaffold()),
      ),
      child: const Text('Ir'),
    ),
  );
}
