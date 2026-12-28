import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/fidelidad_repo.dart';
import 'package:agenda_check/datos/horarios_repo.dart';
import 'package:agenda_check/datos/promociones_repo.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:agenda_check/datos/tablero_repo.dart';

import 'ayuda_citas.dart';

void main() {
  late BaseDeDatos bd;
  late int ana;
  late int servicio;
  // Lunes 7 de diciembre de 2026, jornada 9:00-12:00; "ahora" es después.
  final antes = DateTime(2026, 12, 1);
  final ahora = DateTime(2026, 12, 20);
  DateTime lun(int h) => DateTime(2026, 12, 7, h);

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    await guardarHorarioDia(
      bd,
      diaSemana: 1,
      abierto: true,
      inicioMinutos: 540,
      finMinutos: 720,
    );
    ana = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
  });
  tearDown(() async => bd.close());

  Future<int> invitada(DateTime inicio, {String nombre = 'Juan'}) => crearCita(
    bd,
    invitadoNombre: nombre,
    servicioIds: [servicio],
    inicio: inicio,
    ahora: antes,
  );

  // Cita de invitado ya completada (insertada directo, en el pasado).
  Future<int> completadaInvitada(int d, {String nombre = 'Juan'}) {
    final inicio = DateTime(2026, 11, d, 10);
    return insertarCitaDirecta(
      bd,
      invitadoNombre: nombre,
      servicioId: servicio,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
      estado: const Value(EstadoCita.completada),
    );
  }

  Future<void> completadaDe(int cliente, int d) async {
    final inicio = DateTime(2026, 10, d, 10);
    await insertarCitaDirecta(
      bd,
      clienteId: cliente,
      servicioId: servicio,
      inicio: inicio,
      fin: inicio.add(const Duration(hours: 1)),
      estado: const Value(EstadoCita.completada),
    );
  }

  group('crear', () {
    test('cita de invitado: sin cliente y con nombre recortado', () async {
      final id = await invitada(lun(9), nombre: '  Juan Pérez ');
      final d = (await leerCita(bd, id))!;
      expect(d.cliente, isNull);
      expect(d.esInvitado, isTrue);
      expect(d.cita.clienteId, isNull);
      expect(d.cita.invitadoNombre, 'Juan Pérez');
      expect(d.nombre, 'Juan Pérez');
    });

    test('cita normal: no es invitado', () async {
      final id = await crearCita(
        bd,
        clienteId: ana,
        servicioIds: [servicio],
        inicio: lun(9),
        ahora: antes,
      );
      final d = (await leerCita(bd, id))!;
      expect(d.esInvitado, isFalse);
      expect(d.nombre, 'Ana');
      expect(d.cita.invitadoNombre, isNull);
    });

    test('rechaza ambos nulos, ambos presentes y nombre vacío', () async {
      Future<int> con({int? c, String? n}) => crearCita(
        bd,
        clienteId: c,
        invitadoNombre: n,
        servicioIds: [servicio],
        inicio: lun(9),
        ahora: antes,
      );
      expect(con(), throwsArgumentError);
      expect(con(c: ana, n: 'Juan'), throwsArgumentError);
      expect(con(n: ''), throwsArgumentError);
      expect(con(n: '   '), throwsArgumentError);
      expect(await bd.select(bd.citas).get(), isEmpty);
    });
  });

  group('lectura', () {
    test('agenda y cita individual devuelven la cita de invitado', () async {
      final id = await invitada(lun(9));
      final ana1 = await crearCita(
        bd,
        clienteId: ana,
        servicioIds: [servicio],
        inicio: lun(10),
        ahora: antes,
      );
      final lista = await verCitasEntre(bd, lun(0), lun(23)).first;
      expect(lista.map((d) => d.cita.id), [id, ana1]);
      expect(lista.first.cliente, isNull);
      expect(lista.first.esInvitado, isTrue);
      expect(lista.first.nombre, 'Juan');
      expect(lista.first.nombresServicios, ['Manicure']);
      final una = (await verCita(bd, id).first)!;
      expect(una.cliente, isNull);
      expect(una.nombre, 'Juan');
      // No aparece entre las citas de un cliente.
      expect(await verCitasDeCliente(bd, ana).first, hasLength(1));
    });

    test('el tablero cuenta y muestra la cita de invitado', () async {
      await invitada(lun(11));
      final r = await leerTablero(bd, DateTime(2026, 12, 7, 10));
      expect(r.citasHoy, 1);
      expect(r.siguienteCita!.esInvitado, isTrue);
      expect(r.siguienteCita!.nombre, 'Juan');
    });
  });

  group('marcarEstado', () {
    test('completar una cita de invitado no da premios', () async {
      final id = await invitada(lun(9));
      expect(
        await marcarEstado(bd, id, EstadoCita.completada, ahora: ahora),
        isNull,
      );
      expect(await bd.select(bd.premios).get(), isEmpty);
      expect((await leerCita(bd, id))!.cita.estado, EstadoCita.completada);
      // Y se puede corregir a no asistió sin tocar premios.
      await marcarEstado(bd, id, EstadoCita.noAsistio, ahora: ahora);
      expect((await leerCita(bd, id))!.cita.estado, EstadoCita.noAsistio);
    });

    test('con usarPremio falla', () async {
      final id = await invitada(lun(9));
      expect(
        marcarEstado(
          bd,
          id,
          EstadoCita.completada,
          ahora: ahora,
          usarPremio: true,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ligarCitaInvitado', () {
    test(
      'liga solo la cita indicada aunque haya otras con el mismo nombre',
      () async {
        final a = await completadaInvitada(1);
        final b = await completadaInvitada(2);
        final c = await completadaInvitada(3);
        expect(await ligarCitaInvitado(bd, b, ana), isNull);
        final lb = (await leerCita(bd, b))!;
        expect(lb.cita.clienteId, ana);
        expect(lb.cita.invitadoNombre, isNull);
        expect(lb.nombre, 'Ana');
        for (final id in [a, c]) {
          final l = (await leerCita(bd, id))!;
          expect(l.cita.clienteId, isNull);
          expect(l.cita.invitadoNombre, 'Juan');
        }
      },
    );

    test(
      'rechaza cita programada, ya ligada, cancelada e inexistentes',
      () async {
        final programada = await invitada(lun(9));
        expect(ligarCitaInvitado(bd, programada, ana), throwsArgumentError);
        final lista = await completadaInvitada(1);
        expect(ligarCitaInvitado(bd, lista, 9999), throwsArgumentError);
        expect(ligarCitaInvitado(bd, 9999, ana), throwsArgumentError);
        await ligarCitaInvitado(bd, lista, ana);
        expect(ligarCitaInvitado(bd, lista, ana), throwsArgumentError);
        // Una cita normal tampoco se puede ligar.
        await completadaDe(ana, 1);
        final normal = (await bd.select(bd.citas).get()).last.id;
        expect(ligarCitaInvitado(bd, normal, ana), throwsArgumentError);
      },
    );

    test('cliente nuevo: la cita cuenta como su primera visita', () async {
      final id = await completadaInvitada(1);
      await ligarCitaInvitado(bd, id, ana);
      expect(await contarVisitas(bd, ana), 1);
      // Al suscribirlo conservando visitas sigue contando esa 1 visita.
      final promo = await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 5,
        tipoPremio: TipoPremio.servicioGratis,
      );
      await suscribir(bd, ana, promo, conservarVisitas: true, ahora: ahora);
      expect(await contarVisitas(bd, ana), 1);
      expect(await bd.select(bd.premios).get(), isEmpty);
    });

    test('cliente con 4 visitas y meta 5: ligar otorga el premio', () async {
      final promo = await crearPromocion(
        bd,
        nombre: 'Frecuente',
        visitasNecesarias: 5,
        tipoPremio: TipoPremio.servicioGratis,
      );
      for (var d = 1; d <= 4; d++) {
        await completadaDe(ana, d);
      }
      await suscribir(bd, ana, promo, conservarVisitas: true, ahora: ahora);
      expect(await bd.select(bd.premios).get(), isEmpty);
      final id = await completadaInvitada(1);
      final premio = await ligarCitaInvitado(bd, id, ana);
      expect(premio, isNotNull);
      expect(premio!.clienteId, ana);
      expect(await bd.select(bd.premios).get(), hasLength(1));
    });
  });
}
