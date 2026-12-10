import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agenda_check/datos/base_de_datos.dart';
import 'package:agenda_check/datos/fidelidad_repo.dart';
import 'package:agenda_check/datos/horarios_repo.dart';
import 'package:agenda_check/datos/tablas.dart';
import 'package:agenda_check/datos/tablero_repo.dart';

void main() {
  late BaseDeDatos bd;
  late int cliente;
  late int servicio;
  // Miércoles 9 de diciembre de 2026, 12:00.
  final ahora = DateTime(2026, 12, 9, 12);

  setUp(() async {
    bd = BaseDeDatos(NativeDatabase.memory());
    cliente = await bd
        .into(bd.clientes)
        .insert(ClientesCompanion.insert(nombre: 'Ana'));
    servicio = await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(nombre: 'Manicure', duracionMinutos: 60),
        );
  });
  tearDown(() async => bd.close());

  Future<int> cita(
    DateTime inicio,
    int minutos, [
    EstadoCita estado = EstadoCita.programada,
  ]) => bd
      .into(bd.citas)
      .insert(
        CitasCompanion.insert(
          clienteId: cliente,
          servicioId: servicio,
          inicio: inicio,
          fin: inicio.add(Duration(minutes: minutos)),
          estado: Value(estado),
        ),
      );

  Future<ResumenTablero> leer() => leerTablero(bd, ahora);

  test('base vacía', () async {
    final r = await leer();
    expect(r.citasHoy, 0);
    expect(r.citasSemana, 0);
    expect(r.siguienteCita, isNull);
    expect(r.clientes, 1);
    expect(r.serviciosActivos, 1);
    expect(r.premiosPendientes, 0);
    expect(r.proximoBloqueo, isNull);
    expect(r.huecosHoy, 0); // sin horario
  });

  test('conteos excluyen canceladas y respetan la semana', () async {
    await cita(DateTime(2026, 12, 9, 9), 60, EstadoCita.completada);
    await cita(DateTime(2026, 12, 9, 13), 60);
    await cita(DateTime(2026, 12, 9, 15), 60, EstadoCita.cancelada);
    await cita(DateTime(2026, 12, 7, 10), 60); // lunes
    await cita(DateTime(2026, 12, 13, 10), 60); // domingo
    await cita(DateTime(2026, 12, 14, 10), 60); // otra semana
    await cita(DateTime(2026, 12, 6, 10), 60); // semana anterior
    final r = await leer();
    expect(r.citasHoy, 2);
    expect(r.completadasHoy, 1);
    expect(r.citasSemana, 4);
  });

  test('siguiente cita: primera programada cuyo fin es posterior', () async {
    await cita(DateTime(2026, 12, 9, 9), 60); // ya terminó
    await cita(DateTime(2026, 12, 9, 11, 30), 60); // en curso
    await cita(DateTime(2026, 12, 9, 14), 60);
    final r = await leer();
    expect(r.siguienteCita!.cita.inicio, DateTime(2026, 12, 9, 11, 30));
    expect(r.siguienteCita!.cliente.nombre, 'Ana');
  });

  test('premios pendientes y servicios activos', () async {
    final promo = await bd
        .into(bd.promociones)
        .insert(
          PromocionesCompanion.insert(
            nombre: 'P',
            visitasNecesarias: 3,
            tipoPremio: TipoPremio.servicioGratis,
          ),
        );
    await bd
        .into(bd.premios)
        .insert(
          PremiosCompanion.insert(
            clienteId: cliente,
            promocionId: promo,
            ganadoEl: ahora,
          ),
        );
    await bd
        .into(bd.premios)
        .insert(
          PremiosCompanion.insert(
            clienteId: cliente,
            promocionId: promo,
            ganadoEl: ahora,
            reclamadoEl: Value(ahora),
          ),
        );
    await bd
        .into(bd.servicios)
        .insert(
          ServiciosCompanion.insert(
            nombre: 'Viejo',
            duracionMinutos: 30,
            activo: const Value(false),
          ),
        );
    final r = await leer();
    expect(r.premiosPendientes, 1);
    expect(r.serviciosActivos, 1);
  });

  test('huecos y jornada', () async {
    await guardarHorarioDia(
      bd,
      diaSemana: 3,
      abierto: true,
      inicioMinutos: 540,
      finMinutos: 1080,
    );
    // Libre 12:00-14:00 y 15:00-18:00 -> 2 huecos desde las 12.
    await cita(DateTime(2026, 12, 9, 14), 60);
    await cita(DateTime(2026, 12, 9, 9), 60, EstadoCita.completada);
    final r = await leer();
    expect(r.jornadaHoy!.horaFinMinutos, 1080);
    expect(r.huecosHoy, 2);
  });

  test('próximo bloqueo ignora los ya terminados', () async {
    await bd
        .into(bd.bloqueos)
        .insert(
          BloqueosCompanion.insert(
            inicio: DateTime(2026, 12, 9, 8),
            fin: DateTime(2026, 12, 9, 10),
          ),
        );
    await bd
        .into(bd.bloqueos)
        .insert(
          BloqueosCompanion.insert(
            inicio: DateTime(2026, 12, 20),
            fin: DateTime(2026, 12, 21),
            motivo: const Value('Viaje'),
          ),
        );
    final r = await leer();
    expect(r.proximoBloqueo!.motivo, 'Viaje');
  });

  test('el stream reacciona a una cita nueva', () async {
    final stream = verTablero(bd, reloj: () => ahora);
    final emitidos = <int>[];
    final sub = stream.listen((r) => emitidos.add(r.citasHoy));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await cita(DateTime(2026, 12, 9, 16), 60);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await sub.cancel();
    expect(emitidos.first, 0);
    expect(emitidos.last, 1);
  });

  test('estado del respaldo', () async {
    SharedPreferences.setMockInitialValues({});
    final e = await leerEstadoRespaldo(bd, ahora);
    expect(e.ultimo, isNull);
    final ms = DateTime(2026, 12, 1).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({'respaldo_ultimo': ms});
    final e2 = await leerEstadoRespaldo(bd, ahora);
    expect(e2.ultimo, DateTime.fromMillisecondsSinceEpoch(ms));
  });

  test('textoFidelidad', () {
    const sin = ResumenFidelidad(
      visitas: 1,
      ultimaVisita: null,
      contandoDesde: null,
      favoritos: [],
    );
    expect(textoFidelidad(sin), 'Lleva 1 visita');
    const sin3 = ResumenFidelidad(
      visitas: 3,
      ultimaVisita: null,
      contandoDesde: null,
      favoritos: [],
    );
    expect(textoFidelidad(sin3), 'Lleva 3 visitas');
    final con = ResumenFidelidad(
      visitas: 7,
      ultimaVisita: null,
      contandoDesde: null,
      favoritos: const [],
      promocion: Promocion(
        id: 1,
        nombre: 'P',
        visitasNecesarias: 10,
        tipoPremio: TipoPremio.servicioGratis,
        activa: true,
        creadaEn: ahora,
      ),
    );
    expect(textoFidelidad(con), 'Lleva 7 de 10 visitas');
  });
}
