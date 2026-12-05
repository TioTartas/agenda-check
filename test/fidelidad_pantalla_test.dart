import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/datos/tablas.dart' show EstadoCita;
import 'package:nails_check/pantallas/clienta_detalle_pagina.dart';
import 'package:nails_check/pantallas/clientas_pagina.dart';

Future<Clienta> _preparar(BaseDeDatos bd) async {
  final clientaId = await bd
      .into(bd.clientas)
      .insert(ClientasCompanion.insert(nombre: 'Ana'));
  final servicioId = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
      );
  final ahora = DateTime.now();
  for (final dias in [-10, -5]) {
    final inicio = ahora.add(Duration(days: dias));
    await bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clientaId: clientaId,
            servicioId: servicioId,
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 1)),
            estado: const Value(EstadoCita.completada),
          ),
        );
  }
  return bd.select(bd.clientas).getSingle();
}

Future<void> _cerrar(WidgetTester tester, BaseDeDatos bd) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => bd.close());
}

void main() {
  testWidgets('La ficha muestra visitas y favorito, y reinicia el contador', (
    tester,
  ) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    final clienta = (await tester.runAsync(() => _preparar(bd)))!;

    await tester.pumpWidget(
      MaterialApp(
        home: ClientaDetallePagina(bd: bd, clienta: clienta),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('2 visitas'), findsOneWidget);
    expect(find.textContaining('Manicure (2)'), findsOneWidget);

    await tester.ensureVisible(find.text('Reiniciar contador'));
    await tester.pump();
    await tester.tap(find.text('Reiniciar contador'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Reiniciar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('0 visitas'), findsOneWidget);

    await _cerrar(tester, bd);
  });

  testWidgets('La lista de clientas muestra las visitas', (tester) async {
    final bd = BaseDeDatos(NativeDatabase.memory());
    await tester.runAsync(() => _preparar(bd));

    await tester.pumpWidget(MaterialApp(home: ClientasPagina(bd: bd)));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));
    // La segunda consulta (visitas) se abre al llegar la primera (clientas).
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('2 visitas'), findsOneWidget);

    await _cerrar(tester, bd);
  });
}
