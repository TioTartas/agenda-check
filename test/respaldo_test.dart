import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agenda_check/datos/ajustes_respaldo.dart';
import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/bloqueos_repo.dart';
import 'package:agenda_check/datos/citas_repo.dart';
import 'package:agenda_check/datos/promociones_repo.dart';
import 'package:agenda_check/datos/respaldo_repo.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayuda_citas.dart';

Future<void> _llenar(BaseDeDatos bd) async {
  final s1 = await bd
      .into(bd.servicios)
      .insert(
        ServiciosCompanion.insert(
          nombre: 'Manicure',
          duracionMinutos: 60,
          precio: const Value(250.5),
        ),
      );
  final s2 = await bd
      .into(bd.servicios)
      .insert(ServiciosCompanion.insert(nombre: 'Gel', duracionMinutos: 90));
  for (var d = 1; d <= 7; d++) {
    await bd
        .into(bd.horariosBase)
        .insert(
          HorariosBaseCompanion.insert(
            diaSemana: d,
            horaInicioMinutos: 540,
            horaFinMinutos: 1080,
            abierto: Value(d != 7),
          ),
        );
  }
  await crearBloqueo(
    bd,
    inicio: DateTime(2026, 12, 24),
    fin: DateTime(2026, 12, 24),
    motivo: 'Navidad',
    todoElDia: true,
  );
  await crearSerieBloqueos(
    bd,
    desde: DateTime(2026, 12, 7),
    hasta: DateTime(2026, 12, 28),
    diasSemana: {1},
    inicioMinutos: 780,
    finMinutos: 840,
    motivo: 'Comida',
  );
  final p1 = await crearPromocion(
    bd,
    nombre: 'Descuento',
    visitasNecesarias: 2,
    tipoPremio: TipoPremio.descuento,
    descuentoPorcentaje: 20,
  );
  await crearPromocion(
    bd,
    nombre: 'Gratis',
    visitasNecesarias: 5,
    tipoPremio: TipoPremio.servicioGratis,
  );
  final c1 = await bd
      .into(bd.clientes)
      .insert(
        ClientesCompanion.insert(
          nombre: 'Ana',
          telefono: const Value('555'),
          cumpleanos: Value(DateTime(1990, 5, 3)),
          promocionId: Value(p1),
        ),
      );
  final c2 = await bd
      .into(bd.clientes)
      .insert(ClientesCompanion.insert(nombre: 'Bea'));
  Future<int> cita(int c, int s, int dia, EstadoCita e) => insertarCitaDirecta(
    bd,
    clienteId: c,
    servicioId: s,
    inicio: DateTime(2026, 11, dia, 10),
    fin: DateTime(2026, 11, dia, 11),
    estado: Value(e),
    notas: Value(dia == 1 ? 'nota' : null),
  );
  final k1 = await cita(c1, s1, 1, EstadoCita.completada);
  final k2 = await cita(c1, s2, 2, EstadoCita.completada);
  await cita(c2, s1, 3, EstadoCita.cancelada);
  await cita(c2, s2, 4, EstadoCita.noAsistio);
  final k5 = await cita(c1, s1, 5, EstadoCita.programada);
  await bd
      .into(bd.premios)
      .insert(
        PremiosCompanion.insert(
          clienteId: c1,
          promocionId: p1,
          ganadoEl: DateTime(2026, 11, 2, 11),
          citaGanadaId: Value(k2),
          cicloDesdeAnterior: Value(DateTime(2026, 1, 1)),
          reclamadoEl: Value(DateTime(2026, 11, 5, 10)),
          citaReclamoId: Value(k5),
        ),
      );
  await bd
      .into(bd.premios)
      .insert(
        PremiosCompanion.insert(
          clienteId: c1,
          promocionId: p1,
          ganadoEl: DateTime(2026, 11, 1, 11),
          citaGanadaId: Value(k1),
        ),
      );
}

Future<Map<String, List<Map<String, dynamic>>>> _foto(BaseDeDatos bd) async {
  final r = await exportarRespaldo(bd, versionApp: 'x');
  return (r['tablas'] as Map<String, dynamic>).map(
    (k, v) =>
        MapEntry(k, [for (final f in v as List) f as Map<String, dynamic>]),
  );
}

void main() {
  late BaseDeDatos a;
  late BaseDeDatos b;
  setUp(() {
    a = BaseDeDatos(NativeDatabase.memory());
    b = BaseDeDatos(NativeDatabase.memory());
  });
  tearDown(() async {
    await a.close();
    await b.close();
  });

  test('exportar e importar en otra BD conserva todo', () async {
    await _llenar(a);
    final texto = respaldoATexto(await exportarRespaldo(a, versionApp: '1.0'));
    expect(texto, contains('2026-'));
    await importarRespaldo(b, texto);
    final fa = await _foto(a);
    final fb = await _foto(b);
    expect(fa['citas']!.length, 5);
    expect(fa['premios']!.length, 2);
    expect(fb, fa);
    final res = leerResumen(texto, versionBaseDeDatosActual: 10);
    expect(res.clientes, 2);
    expect(res.citas, 5);
    expect(res.servicios, 2);
    expect(res.promociones, 2);
    expect(res.premios, 2);
    expect(res.bloqueos, 5);
    expect(res.versionApp, '1.0');
  });

  test('importa un respaldo viejo con clientas y clientaId', () async {
    await _llenar(a);
    final r = await exportarRespaldo(a, versionApp: '1.0');
    final tablas = Map<String, dynamic>.of(r['tablas'] as Map<String, dynamic>);
    // Reconstruye el formato anterior (versión 6).
    tablas['clientas'] = tablas.remove('clientes');
    for (final n in ['citas', 'premios']) {
      tablas[n] = [
        for (final f in tablas[n] as List)
          {
            for (final e in (f as Map<String, dynamic>).entries)
              (e.key == 'clienteId' ? 'clientaId' : e.key): e.value,
          },
      ];
    }
    final viejo = jsonEncode({...r, 'versionBaseDeDatos': 6, 'tablas': tablas});
    expect(viejo, contains('clientaId'));
    expect(viejo, isNot(contains('clienteId')));

    final res = leerResumen(viejo, versionBaseDeDatosActual: 7);
    expect(res.clientes, 2);
    expect(res.citas, 5);
    expect(res.premios, 2);

    await importarRespaldo(b, viejo);
    expect(await _foto(b), await _foto(a));
    expect((await _foto(b))['clientes']!.length, 2);
    expect((await _foto(b))['premios']!.length, 2);
  });

  test('ida y vuelta conserva citas con varios servicios en orden', () async {
    await _llenar(a);
    final servicios = await a.select(a.servicios).get();
    final inicio = DateTime(2026, 11, 20, 10);
    final citaId = await a
        .into(a.citas)
        .insert(
          CitasCompanion.insert(
            clienteId: Value((await a.select(a.clientes).get()).first.id),
            inicio: inicio,
            fin: inicio.add(const Duration(minutes: 150)),
          ),
        );
    await agregarServiciosACita(a, citaId, servicios.reversed.toList());
    final texto = respaldoATexto(await exportarRespaldo(a, versionApp: '1'));
    expect(jsonDecode(texto)['versionBaseDeDatos'], a.schemaVersion);
    await importarRespaldo(b, texto);
    final fa = await _foto(a);
    expect(fa['citaServicios']!.length, 7);
    expect(await _foto(b), fa);
    final d = (await leerCita(b, citaId))!;
    expect(d.nombresServicios, ['Gel', 'Manicure']);
  });

  test('importa un respaldo formato 1.0 con citas.servicioId', () async {
    await _llenar(a);
    final r = await exportarRespaldo(a, versionApp: '1.0');
    final tablas = Map<String, dynamic>.of(r['tablas'] as Map<String, dynamic>);
    final porCita = {
      for (final f in tablas.remove('citaServicios') as List)
        (f as Map<String, dynamic>)['citaId']: f['servicioId'],
    };
    tablas['citas'] = [
      for (final f in tablas['citas'] as List)
        {...(f as Map<String, dynamic>), 'servicioId': porCita[f['id']]},
    ];
    final viejo = jsonEncode({...r, 'versionBaseDeDatos': 7, 'tablas': tablas});
    expect(viejo, isNot(contains('citaServicios')));

    expect(leerResumen(viejo, versionBaseDeDatosActual: 8).citas, 5);
    await importarRespaldo(b, viejo);
    final fb = await _foto(b);
    expect(fb['citaServicios']!.length, 5);
    expect(fb['citaServicios']!.every((f) => f['orden'] == 0), isTrue);
    expect(fb['citas']!.every((f) => !f.containsKey('servicioId')), isTrue);
    expect(fb, await _foto(a));
  });

  group('citas de invitado', () {
    Future<void> llenarConInvitados(BaseDeDatos bd) async {
      await _llenar(bd);
      final servicios = await bd.select(bd.servicios).get();
      final cliente = (await bd.select(bd.clientes).get()).first;
      await insertarCitaDirecta(
        bd,
        invitadoNombre: 'Luz',
        servicioId: servicios.first.id,
        inicio: DateTime(2026, 12, 1, 10),
        fin: DateTime(2026, 12, 1, 11),
      );
      await insertarCitaDirecta(
        bd,
        invitadoNombre: 'Mía',
        servicioId: servicios.last.id,
        inicio: DateTime(2026, 12, 2, 10),
        fin: DateTime(2026, 12, 2, 11, 30),
        estado: const Value(EstadoCita.completada),
      );
      await insertarCitaDirecta(
        bd,
        clienteId: cliente.id,
        servicioId: servicios.first.id,
        inicio: DateTime(2026, 12, 3, 10),
        fin: DateTime(2026, 12, 3, 11),
      );
    }

    test('se exportan sin cliente y se restauran iguales', () async {
      await llenarConInvitados(a);
      final r = await exportarRespaldo(a, versionApp: '1');
      final citas = [
        for (final f in (r['tablas'] as Map)['citas'] as List)
          f as Map<String, dynamic>,
      ];
      final invitadas = citas.where((f) => f['invitadoNombre'] != null);
      expect(invitadas.length, 2);
      expect(invitadas.every((f) => f['clienteId'] == null), isTrue);
      expect(
        citas.where(
          (f) => f['invitadoNombre'] == null && f['clienteId'] != null,
        ),
        hasLength(6),
      );

      await importarRespaldo(b, respaldoATexto(r));
      expect(await _foto(b), await _foto(a));
      final lista = await b.select(b.citas).get();
      final luz = lista.singleWhere((c) => c.invitadoNombre == 'Luz');
      final mia = lista.singleWhere((c) => c.invitadoNombre == 'Mía');
      expect(luz.clienteId, equals(null));
      expect(luz.estado, EstadoCita.programada);
      expect(mia.clienteId, equals(null));
      expect(mia.estado, EstadoCita.completada);
      expect((await leerCita(b, luz.id))!.nombresServicios, ['Manicure']);
      expect((await leerCita(b, mia.id))!.nombresServicios, ['Gel']);
      final normal = lista.singleWhere(
        (c) => c.inicio == DateTime(2026, 12, 3, 10),
      );
      expect(normal.clienteId != null, isTrue);
      expect(normal.invitadoNombre, equals(null));
    });

    test('un respaldo v9 sin invitadoNombre se sigue importando', () async {
      await _llenar(a);
      final r = await exportarRespaldo(a, versionApp: '1');
      final tablas = Map<String, dynamic>.of(
        r['tablas'] as Map<String, dynamic>,
      );
      tablas['citas'] = [
        for (final f in tablas['citas'] as List)
          {
            for (final e in (f as Map<String, dynamic>).entries)
              if (e.key != 'invitadoNombre') e.key: e.value,
          },
      ];
      final viejo = jsonEncode({
        ...r,
        'versionBaseDeDatos': 9,
        'tablas': tablas,
      });
      expect(viejo, isNot(contains('invitadoNombre')));
      await importarRespaldo(b, viejo);
      expect(await _foto(b), await _foto(a));
    });

    test('una cita sin cliente ni nombre revierte todo', () async {
      await llenarConInvitados(b);
      final antes = await _foto(b);
      await llenarConInvitados(a);
      final r = await exportarRespaldo(a, versionApp: '1');
      final cita = ((r['tablas'] as Map)['citas'] as List).firstWhere(
        (f) => f['invitadoNombre'] == 'Luz',
      );
      cita['invitadoNombre'] = null;
      await expectLater(
        importarRespaldo(b, respaldoATexto(r)),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('Tus datos actuales no se modificaron'),
          ),
        ),
      );
      expect(await _foto(b), antes);
    });
  });

  test('importar reemplaza los datos existentes', () async {
    await _llenar(a);
    await b
        .into(b.servicios)
        .insert(ServiciosCompanion.insert(nombre: 'Viejo', duracionMinutos: 5));
    await importarRespaldo(
      b,
      respaldoATexto(await exportarRespaldo(a, versionApp: '1')),
    );
    expect(await _foto(b), await _foto(a));
  });

  test('textos inválidos lanzan ArgumentError y no tocan la BD', () async {
    await _llenar(b);
    final antes = await _foto(b);
    final bueno = await exportarRespaldo(a, versionApp: '1');
    final otraApp = {...bueno, 'app': 'otra'};
    final nueva = {...bueno, 'versionBaseDeDatos': 99};
    final formato = {...bueno, 'formato': 2};
    for (final t in [
      'no es json',
      '[]',
      jsonEncode({'app': 'nailsCheck'}),
      jsonEncode(otraApp),
      jsonEncode(nueva),
      jsonEncode(formato),
    ]) {
      await expectLater(importarRespaldo(b, t), throwsArgumentError);
    }
    expect(await _foto(b), antes);
    expect(
      () => leerResumen(jsonEncode(nueva), versionBaseDeDatosActual: 5),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('versión más nueva'),
        ),
      ),
    );
  });

  test('respaldo corrupto a mitad revierte y conserva datos previos', () async {
    await _llenar(b);
    final antes = await _foto(b);
    await _llenar(a);
    final r = await exportarRespaldo(a, versionApp: '1');
    ((r['tablas'] as Map)['citas'] as List).last['clienteId'] = 999;
    await expectLater(
      importarRespaldo(b, respaldoATexto(r)),
      throwsArgumentError,
    );
    expect(await _foto(b), antes);
  });

  test(
    'exporta con app AgendaCheck y acepta respaldos viejos nailsCheck',
    () async {
      final r = await exportarRespaldo(a, versionApp: '1');
      expect(r['app'], 'AgendaCheck');
      for (final app in ['AgendaCheck', 'nailsCheck']) {
        await importarRespaldo(b, jsonEncode({...r, 'app': app}));
      }
    },
  );

  test('tablas ausentes se tratan como vacías', () async {
    await _llenar(b);
    await importarRespaldo(
      b,
      jsonEncode({
        'app': 'nailsCheck',
        'formato': 1,
        'versionBaseDeDatos': 5,
        'tablas': <String, dynamic>{},
      }),
    );
    final f = await _foto(b);
    expect(f.values.every((l) => l.isEmpty), true);
  });

  test('borrarTodosLosDatos vacía las tablas y no toca los ajustes', () async {
    SharedPreferences.setMockInitialValues({
      'respaldo_ultimo': 1000,
      'respaldo_dia': 3,
    });
    await _llenar(a);
    final res = await resumenActual(a);
    expect(res.clientes, 2);
    expect(res.citas, 5);
    await borrarTodosLosDatos(a);
    final f = await _foto(a);
    expect(f.values.every((l) => l.isEmpty), true);
    final ajustes = await AjustesRespaldo.cargar();
    expect(ajustes.diaRecordatorio, 3);
    expect(ajustes.ultimoRespaldo, DateTime.fromMillisecondsSinceEpoch(1000));
  });

  test('horaEfectiva distingue fin de jornada y hora por defecto', () async {
    SharedPreferences.setMockInitialValues({'respaldo_dia': 1});
    await _llenar(a);
    var ajustes = await AjustesRespaldo.cargar();
    var h = await ajustes.horaEfectiva(a);
    expect((h.minutos, h.esFinDeJornada), (1080, true));

    // Domingo (día 7) cerrado: hora por defecto.
    SharedPreferences.setMockInitialValues({'respaldo_dia': 7});
    ajustes = await AjustesRespaldo.cargar();
    h = await ajustes.horaEfectiva(a);
    expect((h.minutos, h.esFinDeJornada), (minutosPorDefecto, false));

    // Sin jornada guardada: hora por defecto.
    await borrarTodosLosDatos(a);
    SharedPreferences.setMockInitialValues({'respaldo_dia': 1});
    ajustes = await AjustesRespaldo.cargar();
    h = await ajustes.horaEfectiva(a);
    expect((h.minutos, h.esFinDeJornada), (minutosPorDefecto, false));

    // Hora elegida a mano.
    SharedPreferences.setMockInitialValues({
      'respaldo_dia': 1,
      'respaldo_minutos': 600,
    });
    ajustes = await AjustesRespaldo.cargar();
    h = await ajustes.horaEfectiva(a);
    expect((h.minutos, h.esFinDeJornada), (600, false));
  });

  test('guardarUltimoSiMasReciente solo avanza la fecha', () async {
    SharedPreferences.setMockInitialValues({});
    final ajustes = await AjustesRespaldo.cargar();
    await ajustes.guardarUltimoSiMasReciente(DateTime(2026, 12, 1));
    expect(ajustes.ultimoRespaldo, DateTime(2026, 12, 1));
    await ajustes.guardarUltimoSiMasReciente(DateTime(2026, 11, 1));
    expect(ajustes.ultimoRespaldo, DateTime(2026, 12, 1));
    await ajustes.guardarUltimoSiMasReciente(DateTime(2026, 12, 3));
    expect(ajustes.ultimoRespaldo, DateTime(2026, 12, 3));
  });
}
