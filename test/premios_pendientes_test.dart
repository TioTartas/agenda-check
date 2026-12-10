import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nails_check/datos/base_de_datos.dart';
import 'package:nails_check/datos/promociones_repo.dart';
import 'package:nails_check/datos/tablas.dart';
import 'package:nails_check/pantallas/clienta_detalle_pagina.dart';
import 'package:nails_check/pantallas/premios_pendientes_pagina.dart';

Future<void> _esperar(WidgetTester tester) async {
  await tester.runAsync(
    () => Future.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<int> _clienta(BaseDeDatos bd, String n) =>
    bd.into(bd.clientas).insert(ClientasCompanion.insert(nombre: n));

Future<int> _promo(BaseDeDatos bd, String n, TipoPremio t, {int? pct}) => bd
    .into(bd.promociones)
    .insert(
      PromocionesCompanion.insert(
        nombre: n,
        visitasNecesarias: 3,
        tipoPremio: t,
        descuentoPorcentaje: Value(pct),
      ),
    );

Future<void> _premio(
  BaseDeDatos bd,
  int clienta,
  int promo,
  DateTime ganado, {
  bool reclamado = false,
}) => bd
    .into(bd.premios)
    .insert(
      PremiosCompanion.insert(
        clientaId: clienta,
        promocionId: promo,
        ganadoEl: ganado,
        reclamadoEl: Value(reclamado ? ganado : null),
      ),
    );

void main() {
  test(
    'verPremiosPendientes agrupa por clienta y ordena por antigüedad',
    () async {
      final bd = BaseDeDatos(NativeDatabase.memory());
      addTearDown(bd.close);
      final ana = await _clienta(bd, 'Ana');
      final bea = await _clienta(bd, 'Bea');
      final cris = await _clienta(bd, 'Cris');
      final gratis = await _promo(bd, 'G', TipoPremio.servicioGratis);
      final desc = await _promo(bd, 'D', TipoPremio.descuento, pct: 30);
      await _premio(bd, ana, gratis, DateTime(2026, 12, 5));
      await _premio(bd, bea, gratis, DateTime(2026, 12, 1));
      await _premio(bd, ana, desc, DateTime(2026, 12, 2));
      await _premio(bd, cris, gratis, DateTime(2026, 11, 1), reclamado: true);

      final r = await verPremiosPendientes(bd).first;
      expect(r.map((x) => x.clienta.nombre), ['Bea', 'Ana']);
      expect(r[0].pendientes, 1);
      expect(r[0].descripcion, '1 servicio gratis');
      expect(r[1].pendientes, 2);
      expect(r[1].ganadoDesde, DateTime(2026, 12, 2));
      expect(r[1].descripcion, '30% de descuento · 1 servicio gratis');
    },
  );

  testWidgets('Lista clientas con premios, y abre la ficha al tocar', (
    tester,
  ) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.runAsync(() async {
      final ana = await _clienta(bd, 'Ana Pérez');
      final bea = await _clienta(bd, 'Bea Soto');
      final g = await _promo(bd, 'G', TipoPremio.servicioGratis);
      await _premio(bd, ana, g, DateTime(2026, 12, 1));
      await _premio(bd, ana, g, DateTime(2026, 12, 3));
      await _premio(bd, bea, g, DateTime(2026, 12, 6));
    });
    await tester.pumpWidget(
      MaterialApp(
        home: PremiosPendientesPagina(
          bd: bd,
          reloj: () => DateTime(2026, 12, 9),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Premios por entregar'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('Bea Soto'), findsOneWidget);
    expect(find.text('2 premios'), findsOneWidget);
    expect(find.textContaining('Lo ganó hace 8 días'), findsOneWidget);

    await tester.tap(find.text('Bea Soto'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ClientaDetallePagina), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });

  testWidgets('Sin premios pendientes muestra el mensaje vacío', (
    tester,
  ) async {
    final bd = (await tester.runAsync(
      () async => BaseDeDatos(NativeDatabase.memory()),
    ))!;
    await tester.pumpWidget(MaterialApp(home: PremiosPendientesPagina(bd: bd)));
    await _esperar(tester);
    expect(find.text('No hay premios por entregar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => bd.close());
  });
}
