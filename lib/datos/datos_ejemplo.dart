import 'dart:math';

import 'package:drift/drift.dart';

import 'ajustes_repo.dart';
import 'base_de_datos.dart';
import 'promociones_repo.dart';
import 'respaldo_repo.dart';
import 'tablas.dart';

// Un hueco ya calculado para una cita: día y minutos desde medianoche.
class _Hueco {
  _Hueco(this.dia, this.inicioMin, this.servicio);
  final DateTime dia;
  final int inicioMin;
  final int servicio; // índice en la lista de servicios
}

const _servicios = <(String, int, double)>[
  ('Manicure básico', 45, 150),
  ('Manicure en gel', 60, 280),
  ('Uñas acrílicas', 120, 450),
  ('Pedicure spa', 60, 300),
  ('Retiro de gel', 30, 100),
  ('Diseño de uñas', 90, 380),
];

// (nombre, teléfono, cumpleaños mes/día o null, notas, promoción: 0 = 10 visitas,
// 1 = 5 visitas, null = ninguna)
const _clientas = <(String, String, (int, int)?, String?, int?)>[
  ('Valeria Hernández', '5512345678', (3, 14), 'Prefiere tonos nude.', 0),
  ('Ximena García', '3312345670', (7, 22), 'Alérgica al acrílico líquido.', 1),
  ('Fernanda López', '8112345671', null, null, 1),
  (
    'Daniela Martínez',
    '5587654321',
    (11, 5),
    'Le gustan los diseños florales.',
    0,
  ),
  ('Camila Rodríguez', '3398765432', null, null, 1),
  ('Regina Sánchez', '5523456789', (1, 30), null, 0),
  ('Paola Ramírez', '2221234567', null, 'Siempre llega 10 minutos antes.', 1),
  ('Mariana Flores', '5534567890', (9, 9), null, 0),
  ('Andrea Torres', '3345678901', null, null, 0),
  ('Karla Gómez', '8156789012', (5, 18), 'Uñas cortas, forma cuadrada.', 1),
  ('Itzel Morales', '5567890123', null, null, null),
  (
    'Jimena Castillo',
    '5578901234',
    (12, 2),
    'Pide cita siempre en sábado.',
    null,
  ),
];

// Borra todos los datos y carga un conjunto realista de ejemplo, todo en una
// transacción. Es determinista: con el mismo [ahora] genera lo mismo.
Future<void> cargarDatosDeEjemplo(BaseDeDatos bd, {DateTime? ahora}) {
  final ahoraReal = ahora ?? DateTime.now();
  return bd.transaction(() async {
    final ajustesPrevios = await leerAjustesNegocio(bd);
    await borrarTodosLosDatos(bd);
    await restaurarAjustesNegocio(bd, ajustesPrevios);
    final azar = Random(2024);

    // Jornada: lunes a sábado (sábado hasta las 15:00), domingo cerrado.
    for (var d = 1; d <= 7; d++) {
      await bd
          .into(bd.horariosBase)
          .insert(
            HorariosBaseCompanion.insert(
              diaSemana: d,
              horaInicioMinutos: 10 * 60,
              horaFinMinutos: d == 6 ? 15 * 60 : 19 * 60,
              abierto: Value(d != 7),
            ),
          );
    }

    final idsServicio = <int>[];
    for (final s in _servicios) {
      idsServicio.add(
        await bd
            .into(bd.servicios)
            .insert(
              ServiciosCompanion.insert(
                nombre: s.$1,
                duracionMinutos: s.$2,
                precio: Value(s.$3),
              ),
            ),
      );
    }

    final idPromo10 = await crearPromocion(
      bd,
      nombre: '10 visitas = 1 servicio gratis',
      visitasNecesarias: 10,
      tipoPremio: TipoPremio.servicioGratis,
    );
    final idPromo5 = await crearPromocion(
      bd,
      nombre: '5 visitas = 30% de descuento',
      visitasNecesarias: 5,
      tipoPremio: TipoPremio.descuento,
      descuentoPorcentaje: 30,
    );

    final idsClienta = <int>[];
    for (final c in _clientas) {
      final promo = c.$5 == null ? null : (c.$5 == 0 ? idPromo10 : idPromo5);
      idsClienta.add(
        await bd
            .into(bd.clientas)
            .insert(
              ClientasCompanion.insert(
                nombre: c.$1,
                telefono: Value(c.$2),
                cumpleanos: Value(
                  c.$3 == null ? null : DateTime(1990, c.$3!.$1, c.$3!.$2),
                ),
                notas: Value(c.$4),
                promocionId: Value(promo),
                creadaEn: Value(ahoraReal.subtract(const Duration(days: 40))),
              ),
            ),
      );
    }

    // ---- Huecos de citas (sin traslapes, dentro de la jornada).
    final hoy = DateTime(ahoraReal.year, ahoraReal.month, ahoraReal.day);
    DateTime dia(int offset) => DateTime(hoy.year, hoy.month, hoy.day + offset);
    int cierre(DateTime d) => d.weekday == 6 ? 15 * 60 : 19 * 60;

    // Día del bloqueo: primer día laborable entre mañana y 6 días.
    DateTime? diaBloqueo;
    for (var o = 2; o <= 6; o++) {
      if (dia(o).weekday != 7) {
        diaBloqueo = dia(o);
        break;
      }
    }

    List<_Hueco> huecosDia(
      DateTime d, {
      required int minimo,
      required int maximo,
      int desde = 0,
    }) {
      final limite = cierre(d) - (d == diaBloqueo ? 120 : 0);
      var cursor = max(10 * 60, ((desde + 14) ~/ 15) * 15);
      final n = minimo + azar.nextInt(maximo - minimo + 1);
      final lista = <_Hueco>[];
      for (var i = 0; i < n; i++) {
        final inicio = cursor + azar.nextInt(3) * 15;
        final s = azar.nextInt(_servicios.length);
        if (inicio + _servicios[s].$2 > limite) {
          // Reintenta con un servicio corto antes de rendirse.
          final corto = inicio + 30 <= limite;
          if (!corto) break;
          lista.add(_Hueco(d, inicio, 4));
          cursor = inicio + 30;
          continue;
        }
        lista.add(_Hueco(d, inicio, s));
        cursor = inicio + _servicios[s].$2;
      }
      return lista;
    }

    final pasados = <_Hueco>[];
    for (var o = -28; o <= -1; o++) {
      final d = dia(o);
      if (d.weekday == 7) continue;
      pasados.addAll(huecosDia(d, minimo: 2, maximo: 4));
    }
    final futuros = <_Hueco>[];
    for (var o = 0; o <= 6; o++) {
      final d = dia(o);
      if (d.weekday == 7) continue;
      // Hoy solo después de la hora actual.
      final desde = o == 0 ? ahoraReal.hour * 60 + ahoraReal.minute + 1 : 0;
      futuros.addAll(huecosDia(d, minimo: 3, maximo: 5, desde: desde));
    }

    // ---- Estado de las citas pasadas.
    final estados = <EstadoCita>[];
    for (var i = 0; i < pasados.length; i++) {
      if (i == 9 || i == 37) {
        estados.add(EstadoCita.cancelada);
      } else if (azar.nextDouble() < 0.08) {
        estados.add(EstadoCita.noAsistio);
      } else {
        estados.add(EstadoCita.completada);
      }
    }

    // ---- Clienta de cada cita pasada. Las completadas siguen cupos para que
    // haya premio pendiente (0), premio reclamado (1) y clientas a medio camino.
    final secuencia = <int>[
      for (var i = 0; i < 12; i++) 0,
      for (var i = 0; i < 7; i++) 1,
      for (var i = 0; i < 3; i++) 2,
      for (var i = 0; i < 6; i++) 3,
      for (var i = 0; i < 4; i++) 4,
      for (var c = 5; c <= 9; c++)
        for (var i = 0; i < 2 + azar.nextInt(3); i++) c,
    ]..shuffle(azar);
    var siguiente = 0;
    int clientaCompletada() => siguiente < secuencia.length
        ? secuencia[siguiente++]
        : 10 + azar.nextInt(2);

    for (var i = 0; i < pasados.length; i++) {
      final h = pasados[i];
      final clienta = estados[i] == EstadoCita.completada
          ? clientaCompletada()
          : azar.nextInt(_clientas.length);
      await _insertarCita(
        bd,
        h,
        idsClienta[clienta],
        idsServicio[h.servicio],
        estados[i],
        notas: azar.nextInt(8) == 0 ? 'Quiere cambiar el diseño.' : null,
      );
    }
    for (final h in futuros) {
      await _insertarCita(
        bd,
        h,
        idsClienta[azar.nextInt(_clientas.length)],
        idsServicio[h.servicio],
        EstadoCita.programada,
      );
    }

    // ---- Bloqueo de 2 horas al final del día elegido.
    if (diaBloqueo != null) {
      final fin = cierre(diaBloqueo);
      await bd
          .into(bd.bloqueos)
          .insert(
            BloqueosCompanion.insert(
              inicio: DateTime(
                diaBloqueo.year,
                diaBloqueo.month,
                diaBloqueo.day,
                0,
                fin - 120,
              ),
              fin: DateTime(
                diaBloqueo.year,
                diaBloqueo.month,
                diaBloqueo.day,
                0,
                fin,
              ),
              motivo: const Value('Cita médica'),
            ),
          );
    }

    // ---- Premios con las reglas reales de la app.
    for (var i = 0; i < idsClienta.length; i++) {
      final premios = await otorgarPremiosPendientes(bd, idsClienta[i]);
      if (i == 1 && premios.isNotEmpty) {
        // Reclama el primero en la última cita completada (posterior a la que
        // lo ganó); esa cita deja de contar como visita.
        final libres = await citasParaReclamar(bd, idsClienta[i]);
        final posteriores = [
          for (final c in libres)
            if (c.inicio.isAfter(premios.first.ganadoEl)) c,
        ];
        if (posteriores.isNotEmpty) {
          await reclamarPremio(bd, premios.first.id, posteriores.first.id);
        }
      }
    }
  });
}

Future<int> _insertarCita(
  BaseDeDatos bd,
  _Hueco h,
  int clientaId,
  int servicioId,
  EstadoCita estado, {
  String? notas,
}) {
  final dur = _servicios[h.servicio].$2;
  return bd
      .into(bd.citas)
      .insert(
        CitasCompanion.insert(
          clientaId: clientaId,
          servicioId: servicioId,
          inicio: DateTime(h.dia.year, h.dia.month, h.dia.day, 0, h.inicioMin),
          fin: DateTime(
            h.dia.year,
            h.dia.month,
            h.dia.day,
            0,
            h.inicioMin + dur,
          ),
          estado: Value(estado),
          notas: Value(notas),
        ),
      );
}
