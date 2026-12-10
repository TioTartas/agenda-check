import 'package:drift/drift.dart';

import '../logica/disponibilidad.dart';
import '../logica/recordatorio.dart';
import 'ajustes_respaldo.dart';
import 'base_de_datos.dart';
import 'citas_repo.dart';
import 'fidelidad_repo.dart';
import 'tablas.dart';

// Datos del tablero del inicio, calculados para un instante concreto.
class ResumenTablero {
  final int citasHoy; // no canceladas
  final int completadasHoy;
  final int citasSemana; // lunes a domingo, no canceladas
  // Primera cita programada de hoy cuyo fin es posterior a "ahora"
  // (si está en curso también cuenta).
  final CitaDetalle? siguienteCita;
  final int premiosPendientes; // total global
  final int serviciosActivos;
  final int clientas;
  final HorarioDia? jornadaHoy;
  // Tramos libres desde ahora al cierre donde cabe el servicio activo más
  // corto (0 si no hay servicios activos o el día está cerrado).
  final int huecosHoy;
  // Primer bloqueo cuyo fin es posterior a "ahora".
  final Bloqueo? proximoBloqueo;

  const ResumenTablero({
    required this.citasHoy,
    required this.completadasHoy,
    required this.citasSemana,
    required this.siguienteCita,
    required this.premiosPendientes,
    required this.serviciosActivos,
    required this.clientas,
    required this.jornadaHoy,
    required this.huecosHoy,
    required this.proximoBloqueo,
  });
}

// Estado del respaldo para el aviso del inicio.
class EstadoRespaldo {
  final DateTime? ultimo;
  final bool tocaRespaldar;

  const EstadoRespaldo({required this.ultimo, required this.tocaRespaldar});
}

// Tablero reactivo a citas, premios, servicios, clientas, horarios y
// bloqueos. "Hoy" se fija con [reloj] en cada recálculo, pero el stream solo
// se recalcula cuando cambian los datos: la UI debe volver a pedirlo (o
// reconstruirlo) al cambiar de día o cada cierto tiempo.
Stream<ResumenTablero> verTablero(
  BaseDeDatos bd, {
  DateTime Function()? reloj,
}) {
  final aviso = bd.customSelect(
    'SELECT 1 AS x',
    readsFrom: {
      bd.citas,
      bd.clientas,
      bd.servicios,
      bd.premios,
      bd.horariosBase,
      bd.bloqueos,
    },
  );
  return aviso.watch().asyncMap(
    (_) => leerTablero(bd, (reloj ?? DateTime.now)()),
  );
}

// Calcula el tablero para el instante [ahora] (lectura puntual).
Future<ResumenTablero> leerTablero(BaseDeDatos bd, DateTime ahora) async {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
  final lunes = DateTime(
    ahora.year,
    ahora.month,
    ahora.day - (ahora.weekday - 1),
  );
  final lunesSig = DateTime(lunes.year, lunes.month, lunes.day + 7);

  // Citas de la semana (con clienta y servicio), sin canceladas.
  final filas =
      await (bd.select(bd.citas).join([
              innerJoin(
                bd.clientas,
                bd.clientas.id.equalsExp(bd.citas.clientaId),
              ),
              innerJoin(
                bd.servicios,
                bd.servicios.id.equalsExp(bd.citas.servicioId),
              ),
            ])
            ..where(
              bd.citas.inicio.isBiggerOrEqualValue(lunes) &
                  bd.citas.inicio.isSmallerThanValue(lunesSig) &
                  bd.citas.estado.equals(EstadoCita.cancelada.name).not(),
            )
            ..orderBy([OrderingTerm(expression: bd.citas.inicio)]))
          .get();
  final semana = [
    for (final f in filas)
      CitaDetalle(
        cita: f.readTable(bd.citas),
        clienta: f.readTable(bd.clientas),
        servicio: f.readTable(bd.servicios),
      ),
  ];
  final delDia = [
    for (final d in semana)
      if (!d.cita.inicio.isBefore(hoy) && d.cita.inicio.isBefore(manana)) d,
  ];

  CitaDetalle? siguiente;
  for (final d in delDia) {
    if (d.cita.estado == EstadoCita.programada && d.cita.fin.isAfter(ahora)) {
      siguiente = d;
      break;
    }
  }

  Future<int> contar(
    TableInfo<Table, dynamic> tabla,
    Expression<bool>? filtro,
  ) async {
    final n = countAll();
    final q = bd.selectOnly(tabla)..addColumns([n]);
    if (filtro != null) q.where(filtro);
    return (await q.getSingle()).read(n) ?? 0;
  }

  final premios = await contar(bd.premios, bd.premios.reclamadoEl.isNull());
  final serviciosActivos = await contar(
    bd.servicios,
    bd.servicios.activo.equals(true),
  );
  final clientas = await contar(bd.clientas, null);

  final jornadaHoy = await (bd.select(
    bd.horariosBase,
  )..where((t) => t.diaSemana.equals(ahora.weekday))).getSingleOrNull();

  final bloqueosHoy =
      await (bd.select(bd.bloqueos)..where(
            (t) =>
                t.inicio.isSmallerThanValue(manana) &
                t.fin.isBiggerThanValue(hoy),
          ))
          .get();

  // Duración del servicio activo más corto.
  final minimo =
      await (bd.selectOnly(bd.servicios)
            ..addColumns([bd.servicios.duracionMinutos.min()])
            ..where(bd.servicios.activo.equals(true)))
          .map((f) => f.read(bd.servicios.duracionMinutos.min()))
          .getSingle();

  var huecos = 0;
  if (jornadaHoy != null && minimo != null && minimo > 0) {
    huecos = contarHuecos(
      fecha: hoy,
      jornada: JornadaDia(
        abierto: jornadaHoy.abierto,
        inicioMinutos: jornadaHoy.horaInicioMinutos,
        finMinutos: jornadaHoy.horaFinMinutos,
      ),
      ocupados: [
        for (final b in bloqueosHoy) Intervalo(inicio: b.inicio, fin: b.fin),
        for (final d in delDia)
          if (d.cita.estado == EstadoCita.programada ||
              d.cita.estado == EstadoCita.completada)
            Intervalo(inicio: d.cita.inicio, fin: d.cita.fin),
      ],
      desdeMinutos: ahora.difference(hoy).inMinutes,
      minimoMinutos: minimo,
    );
  }

  final proximoBloqueo =
      await (bd.select(bd.bloqueos)
            ..where((t) => t.fin.isBiggerThanValue(ahora))
            ..orderBy([(t) => OrderingTerm(expression: t.inicio)])
            ..limit(1))
          .getSingleOrNull();

  return ResumenTablero(
    citasHoy: delDia.length,
    completadasHoy: delDia
        .where((d) => d.cita.estado == EstadoCita.completada)
        .length,
    citasSemana: semana.length,
    siguienteCita: siguiente,
    premiosPendientes: premios,
    serviciosActivos: serviciosActivos,
    clientas: clientas,
    jornadaHoy: jornadaHoy,
    huecosHoy: huecos,
    proximoBloqueo: proximoBloqueo,
  );
}

// Último respaldo y si toca avisar (misma lógica que el aviso del inicio).
// Lanza si no se pueden leer los ajustes; la UI debe tratarlo como "sin aviso".
Future<EstadoRespaldo> leerEstadoRespaldo(
  BaseDeDatos bd,
  DateTime ahora,
) async {
  final ajustes = await AjustesRespaldo.cargar();
  final minutos = await ajustes.minutosEfectivos(bd);
  final toca = debeAvisar(
    dia: ajustes.diaRecordatorio,
    minutos: minutos,
    ahora: ahora,
    ultimoRespaldo: ajustes.ultimoRespaldo,
  );
  return EstadoRespaldo(ultimo: ajustes.ultimoRespaldo, tocaRespaldar: toca);
}

// "Lleva 7 de 10 visitas" o "Lleva N visitas" si no hay promoción.
String textoFidelidad(ResumenFidelidad r) {
  final meta = r.meta;
  if (r.promocion != null && meta != null) {
    return 'Lleva ${r.visitas} de $meta visitas';
  }
  return r.visitas == 1 ? 'Lleva 1 visita' : 'Lleva ${r.visitas} visitas';
}
