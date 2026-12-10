import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/fidelidad_repo.dart';
import 'package:agenda_check/datos/promociones_repo.dart';
import 'package:agenda_check/datos/tablas.dart';

void main() {
  late BaseDeDatos bd;
  late int ana;
  late int bea;
  late int mani;

  final ahora = DateTime(2027, 6, 1);
  DateTime dia(int d) => DateTime(2027, 1, 1, 10).add(Duration(days: d));

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    ana = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    bea = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Bea'));
    mani = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
  });
  tearDown(() async => bd.close());

  // Crea una cita programada en el día [d].
  Future<int> cita(
    int cliente,
    int d, [
    EstadoCita estado = EstadoCita.programada,
  ]) {
    final inicio = dia(d);
    return bd
        .into(bd.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: cliente,
            servicioId: mani,
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 1)),
            estado: Value(estado),
          ),
        );
  }

  // Crea y completa una cita; devuelve el premio ganado.
  Future<Premio?> completar(
    int cliente,
    int d, {
    bool usarPremio = false,
  }) async {
    final id = await cita(cliente, d);
    return marcarEstado(
      bd,
      id,
      EstadoCita.completada,
      ahora: ahora,
      usarPremio: usarPremio,
    );
  }

  Future<int> promo({int visitas = 3}) => crearPromocion(
    bd,
    nombre: 'Frecuente',
    visitasNecesarias: visitas,
    tipoPremio: TipoPremio.servicioGratis,
  );

  Future<ResumenFidelidad> resumen(int c) => verFidelidad(bd, c).first;
  Future<List<Premio>> premios(int c) => verPremios(bd, c).first;

  test('CRUD de promociones y descripción', () async {
    final a = await promo();
    final b = await crearPromocion(
      bd,
      nombre: '  Descuento ',
      visitasNecesarias: 5,
      tipoPremio: TipoPremio.descuento,
      descuentoPorcentaje: 30,
    );
    var lista = await verPromociones(bd).first;
    expect(lista.map((p) => p.nombre), ['Descuento', 'Frecuente']);
    expect(descripcionPremio(lista[0]), '30% de descuento');
    expect(descripcionPremio(lista[1]), '1 servicio gratis');

    await editarPromocion(
      bd,
      b,
      nombre: 'Desc',
      visitasNecesarias: 6,
      tipoPremio: TipoPremio.servicioGratis,
      descuentoPorcentaje: 50,
    );
    final editada = (await verPromociones(
      bd,
    ).first).firstWhere((p) => p.id == b);
    expect(editada.visitasNecesarias, 6);
    expect(editada.descuentoPorcentaje, null);

    await quitarPromocion(bd, a);
    expect((await verPromociones(bd).first).length, 1);
    expect((await verPromociones(bd, soloActivas: false).first).length, 2);
  });

  test('validaciones de promociones', () async {
    expect(
      () => crearPromocion(
        bd,
        nombre: ' ',
        visitasNecesarias: 3,
        tipoPremio: TipoPremio.servicioGratis,
      ),
      throwsArgumentError,
    );
    expect(
      () => crearPromocion(
        bd,
        nombre: 'x',
        visitasNecesarias: 0,
        tipoPremio: TipoPremio.servicioGratis,
      ),
      throwsArgumentError,
    );
    for (final pct in [null, 0, 101]) {
      expect(
        () => crearPromocion(
          bd,
          nombre: 'x',
          visitasNecesarias: 3,
          tipoPremio: TipoPremio.descuento,
          descuentoPorcentaje: pct,
        ),
        throwsArgumentError,
      );
    }
  });

  test('suscribir reiniciando o conservando visitas', () async {
    final p = await promo(visitas: 5);
    await cita(ana, 1, EstadoCita.completada);
    await cita(ana, 2, EstadoCita.completada);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(10));
    var r = await resumen(ana);
    expect(r.visitas, 2);
    expect(r.meta, 5);
    expect(r.faltan, 3);
    expect(r.promocion?.id, p);

    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(10));
    r = await resumen(ana);
    expect(r.visitas, 0);
    expect(r.contandoDesde, dia(10));
  });

  test('suscribir exige promoción activa', () async {
    final p = await promo();
    await quitarPromocion(bd, p);
    expect(
      () => suscribir(bd, ana, p, conservarVisitas: true),
      throwsArgumentError,
    );
  });

  test('llegar a la meta da premio pendiente y reinicia el ciclo', () async {
    final p = await promo(visitas: 3);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    expect(await completar(ana, 1), null);
    expect(await completar(ana, 2), null);
    final ganado = await completar(ana, 3);
    expect(ganado, isA<Premio>());
    expect(ganado!.ganadoEl, dia(3));
    expect(ganado.reclamadoEl, null);
    var r = await resumen(ana);
    expect(r.visitas, 0);
    expect(r.premiosPendientes, 1);
    expect(r.faltan, 3);

    // La siguiente visita cuenta 1 en el ciclo nuevo.
    await completar(ana, 4);
    r = await resumen(ana);
    expect(r.visitas, 1);
    expect(r.premiosPendientes, 1);
  });

  test('usarPremio reclama el más antiguo y esa cita no cuenta', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    await completar(ana, 1);
    await completar(ana, 2);
    expect((await resumen(ana)).premiosPendientes, 2);

    final ganado = await completar(ana, 3, usarPremio: true);
    expect(ganado, null);
    final lista = await premios(ana);
    final reclamado = lista.where((x) => x.reclamadoEl != null).single;
    expect(reclamado.ganadoEl, dia(1));
    expect(reclamado.reclamadoEl, dia(3));
    final r = await resumen(ana);
    expect(r.visitas, 0);
    expect(r.premiosPendientes, 1);
    expect(r.ultimaVisita, dia(3));
  });

  test('usarPremio sin premios pendientes falla', () async {
    final id = await cita(ana, 1);
    await expectLater(
      marcarEstado(
        bd,
        id,
        EstadoCita.completada,
        ahora: ahora,
        usarPremio: true,
      ),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          'El cliente no tiene premios pendientes.',
        ),
      ),
    );
    // La transacción se revierte: la cita sigue programada.
    final c = await (bd.select(
      bd.citas,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(c.estado, EstadoCita.programada);
  });

  test('reclamarPremio después con citasParaReclamar', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    final ganadora = await cita(ana, 1);
    await marcarEstado(bd, ganadora, EstadoCita.completada, ahora: ahora);
    final otra = await cita(ana, 2);
    await marcarEstado(bd, otra, EstadoCita.completada, ahora: ahora);
    // La cita que ganó un premio no sirve para reclamar; la otra tampoco
    // ganó premio? Sí (meta 1), así que ninguna sirve.
    expect(await citasParaReclamar(bd, ana), isEmpty);

    await desuscribir(bd, ana);
    final libre = await cita(ana, 3);
    await marcarEstado(bd, libre, EstadoCita.completada, ahora: ahora);
    final validas = await citasParaReclamar(bd, ana);
    expect(validas.map((c) => c.id), [libre]);

    final pendientes = await premios(ana);
    expect(pendientes.length, 2);
    final bCita = await cita(bea, 3, EstadoCita.completada);
    expect(
      () => reclamarPremio(bd, pendientes.first.id, bCita),
      throwsArgumentError,
    );
    await reclamarPremio(bd, pendientes.first.id, libre);
    expect((await premios(ana)).last.reclamadoEl, isNotNull);
    expect(await citasParaReclamar(bd, ana), isEmpty);
    expect(
      () => reclamarPremio(bd, pendientes.first.id, libre),
      throwsArgumentError,
    );
  });

  test(
    'deshacer la cita que ganó el premio lo borra y restaura el ciclo',
    () async {
      final p = await promo(visitas: 2);
      await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
      await completar(ana, 1);
      final id = await cita(ana, 2);
      final ganado = await marcarEstado(
        bd,
        id,
        EstadoCita.completada,
        ahora: ahora,
      );
      expect(ganado, isNotNull);
      expect((await resumen(ana)).visitas, 0);

      await marcarEstado(bd, id, EstadoCita.noAsistio, ahora: ahora);
      expect(await premios(ana), isEmpty);
      final r = await resumen(ana);
      expect(r.contandoDesde, dia(0));
      expect(r.visitas, 1);
    },
  );

  test('deshacer la cita de reclamo devuelve el premio a pendiente', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    await completar(ana, 1);
    final id = await cita(ana, 2);
    await marcarEstado(
      bd,
      id,
      EstadoCita.completada,
      ahora: ahora,
      usarPremio: true,
    );
    expect((await resumen(ana)).premiosPendientes, 0);

    await marcarEstado(bd, id, EstadoCita.noAsistio, ahora: ahora);
    final lista = await premios(ana);
    expect(lista.single.reclamadoEl, null);
    expect(lista.single.citaReclamoId, null);
  });

  test('no se puede deshacer una cita cuyo premio ya se reclamó', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    final ganadora = await cita(ana, 1);
    await marcarEstado(bd, ganadora, EstadoCita.completada, ahora: ahora);
    await completar(ana, 2, usarPremio: true);
    await expectLater(
      marcarEstado(bd, ganadora, EstadoCita.noAsistio, ahora: ahora),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          'Esta cita dio un premio que ya se reclamó; no se puede cambiar.',
        ),
      ),
    );
  });

  test('marcar con el mismo estado no hace nada', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    final id = await cita(ana, 1);
    expect(
      await marcarEstado(bd, id, EstadoCita.completada, ahora: ahora),
      isNotNull,
    );
    expect(
      await marcarEstado(bd, id, EstadoCita.completada, ahora: ahora),
      null,
    );
    expect((await premios(ana)).length, 1);
  });

  test('desuscribir quita la promoción sin tocar visitas', () async {
    final p = await promo(visitas: 5);
    await suscribir(bd, ana, p, conservarVisitas: true);
    await completar(ana, 1);
    await desuscribir(bd, ana);
    final r = await resumen(ana);
    expect(r.promocion, null);
    expect(r.meta, null);
    expect(r.faltan, null);
    expect(r.visitas, 1);
  });

  test('suscribir conservando con visitas >= meta gana un premio', () async {
    await cita(ana, 1, EstadoCita.completada);
    await cita(ana, 2, EstadoCita.completada);
    await cita(ana, 3, EstadoCita.completada);
    final p = await promo(visitas: 2);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(10));
    // Cambio: antes el premio se ganaba "ahora" y el ciclo quedaba en 0; ahora
    // se gana en la cita N-ésima y la visita de sobra se conserva.
    final lista = await premios(ana);
    expect(lista.length, 1);
    expect(lista.single.citaGanadaId, isNotNull);
    expect(lista.single.ganadoEl, dia(2));
    expect((await resumen(ana)).visitas, 1);
  });

  Future<void> completadas(int cliente, int n) async {
    for (var i = 1; i <= n; i++) {
      await cita(cliente, i, EstadoCita.completada);
    }
  }

  test('editar la meta a las visitas actuales da el premio', () async {
    final p = await promo(visitas: 10);
    await completadas(ana, 5);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(20));
    expect(await premios(ana), isEmpty);
    await editarPromocion(
      bd,
      p,
      nombre: 'Frecuente',
      visitasNecesarias: 5,
      tipoPremio: TipoPremio.servicioGratis,
    );
    expect((await premios(ana)).length, 1);
    final r = await resumen(ana);
    expect(r.premiosPendientes, 1);
    expect(r.visitas, 0);
  });

  test('10 visitas y editar a meta 5 da 2 premios', () async {
    final p = await promo(visitas: 20);
    await completadas(ana, 10);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(20));
    await editarPromocion(
      bd,
      p,
      nombre: 'Frecuente',
      visitasNecesarias: 5,
      tipoPremio: TipoPremio.servicioGratis,
    );
    expect((await premios(ana)).length, 2);
    expect((await resumen(ana)).visitas, 0);
  });

  test('11 visitas y meta 5 dan 2 premios y 1 visita en el ciclo', () async {
    final p = await promo(visitas: 20);
    await completadas(ana, 11);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(20));
    await editarPromocion(
      bd,
      p,
      nombre: 'Frecuente',
      visitasNecesarias: 5,
      tipoPremio: TipoPremio.servicioGratis,
    );
    expect((await premios(ana)).length, 2);
    expect((await resumen(ana)).visitas, 1);
  });

  test('suscribir conservando 7 visitas con meta 3 da 2 premios', () async {
    await completadas(ana, 7);
    final p = await promo(visitas: 3);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(20));
    expect((await premios(ana)).length, 2);
    expect((await resumen(ana)).visitas, 1);
  });

  test('ganadoEl es el inicio de la cita N-ésima', () async {
    await completadas(ana, 7);
    final p = await promo(visitas: 3);
    await suscribir(bd, ana, p, conservarVisitas: true, ahora: dia(20));
    final fechas = (await premios(ana)).map((x) => x.ganadoEl).toList();
    expect(fechas, [dia(6), dia(3)]); // más reciente primero
  });

  test('editar a una meta mayor no quita premios ganados', () async {
    final p = await promo(visitas: 2);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    await completar(ana, 1);
    await completar(ana, 2);
    expect((await premios(ana)).length, 1);
    await editarPromocion(
      bd,
      p,
      nombre: 'Frecuente',
      visitasNecesarias: 10,
      tipoPremio: TipoPremio.servicioGratis,
    );
    expect((await premios(ana)).length, 1);
    expect((await resumen(ana)).visitas, 0);
  });

  test('no se deshace una cita si después se ganaron otros premios', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    final primera = await cita(ana, 1);
    await marcarEstado(bd, primera, EstadoCita.completada, ahora: ahora);
    await completar(ana, 2);
    await expectLater(
      marcarEstado(bd, primera, EstadoCita.noAsistio, ahora: ahora),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          'Esta cita dio un premio y después se ganaron otros; no se puede cambiar.',
        ),
      ),
    );
    expect((await premios(ana)).length, 2);
  });

  test('quitar una promoción la conserva en los clientes suscritos', () async {
    final p = await promo(visitas: 1);
    await suscribir(bd, ana, p, conservarVisitas: false, ahora: dia(0));
    await quitarPromocion(bd, p);
    expect(await completar(ana, 1), isNotNull);
    expect((await resumen(ana)).promocion?.id, p);
  });

  test('verVisitasPorCliente incluye la meta', () async {
    final p = await promo(visitas: 10);
    await suscribir(bd, ana, p, conservarVisitas: true);
    await completar(ana, 1);
    await completar(ana, 2);
    await cita(bea, 1, EstadoCita.completada);
    expect(await verVisitasPorCliente(bd).first, {
      ana: (visitas: 2, meta: 10),
      bea: (visitas: 1, meta: null),
    });
  });
}
