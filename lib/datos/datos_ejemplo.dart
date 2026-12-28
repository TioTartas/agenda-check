import 'dart:math';

import 'package:drift/drift.dart';

import 'adjuntos_almacen.dart';
import 'ajustes_repo.dart';
import 'base_de_datos.dart';
import 'promociones_repo.dart';
import 'respaldo_repo.dart';
import 'tablas.dart';

// Un hueco ya calculado para una cita: día y minutos desde medianoche.
class _Hueco {
  _Hueco(this.dia, this.inicioMin, this.servicios);
  final DateTime dia;
  final int inicioMin;
  final List<int> servicios; // índices en la lista de servicios (1 o 2)

  // La duración de la cita es la suma de la de sus servicios.
  int get duracion => servicios.fold(0, (a, s) => a + _servicios[s].$2);
}

// Cada cuántos huecos una cita lleva un segundo servicio (sin usar el azar,
// para no cambiar el resto de los datos de ejemplo).
const _cadaCitaDoble = 70;

const _servicios = <(String, int, double)>[
  ('Manicure básico', 45, 150),
  ('Manicure en gel', 60, 280),
  ('Uñas acrílicas', 120, 450),
  ('Pedicure spa', 60, 300),
  ('Retiro de gel', 30, 100),
  ('Diseño de uñas', 90, 380),
  ('Gelish en pies', 60, 250),
  ('Uñas esculturales', 150, 650),
  ('Relleno acrílico', 90, 350),
  ('Nail art por uña', 15, 40),
  ('Parafina', 30, 120),
  ('Manicure ruso', 75, 400),
];

// Índice del servicio corto (Retiro de gel) para rellenar huecos al cierre.
const _servicioCorto = 4;

// (nombre, teléfono, cumpleaños mes/día o null, notas, promoción: índice en la
// lista de promociones o null = ninguna)
const _clientes = <(String, String, (int, int)?, String?, int?)>[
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
  ('Guadalupe Vázquez', '5545678901', (12, 12), null, 2),
  (
    'Sofía Jiménez',
    '3356789012',
    null,
    'Prefiere el esmalte semipermanente.',
    2,
  ),
  ('Abril Cervantes', '8167890123', (4, 3), null, 2),
  ('Renata Ortega', '2228901234', null, null, 2),
  ('Lucía Domínguez', '5589012345', (8, 27), 'Le gusta el acabado mate.', 3),
  ('Montserrat Reyes', '3390123456', null, null, 3),
  ('Yaretzi Navarro', '8101234567', (10, 31), null, 1),
  (
    'Brenda Aguilar',
    '5512309876',
    null,
    'Trae su propio diseño de referencia.',
    0,
  ),
  ('Dulce Mendoza', '3323456789', (2, 14), null, 1),
  ('Frida Salazar', '2234567890', null, null, 2),
  ('Itzel Morales', '5567890123', null, null, null),
  (
    'Jimena Castillo',
    '5578901234',
    (12, 2),
    'Pide cita siempre en sábado.',
    null,
  ),
  ('Nayeli Rivera', '3367891234', (6, 8), null, null),
  ('Ana Paula Cruz', '8178902345', null, 'Prefiere citas por la tarde.', null),
];

// Borra todos los datos y carga un conjunto realista de ejemplo, todo en una
// transacción (los archivos de adjuntos se borran al terminar bien). Es
// determinista: con el mismo [ahora] genera lo mismo.
Future<void> cargarDatosDeEjemplo(
  BaseDeDatos bd, {
  DateTime? ahora,
  AdjuntosAlmacen? almacen,
}) async {
  final ahoraReal = ahora ?? DateTime.now();
  await bd.transaction(() async {
    final ajustesPrevios = await leerAjustesNegocio(bd);
    final logoPrevio = await leerLogoNegocio(bd);
    await borrarFilasDeTodo(bd);
    await restaurarAjustesNegocio(bd, ajustesPrevios);
    if (logoPrevio != null) await guardarLogoNegocio(bd, logoPrevio);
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

    final idsPromo = <int>[];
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
    final idPromo8 = await crearPromocion(
      bd,
      nombre: '8 visitas = 50% de descuento',
      visitasNecesarias: 8,
      tipoPremio: TipoPremio.descuento,
      descuentoPorcentaje: 50,
    );
    final idPromo15 = await crearPromocion(
      bd,
      nombre: '15 visitas = 1 servicio gratis',
      visitasNecesarias: 15,
      tipoPremio: TipoPremio.servicioGratis,
    );
    idsPromo.addAll([idPromo10, idPromo5, idPromo8, idPromo15]);

    final idsCliente = <int>[];
    for (final c in _clientes) {
      final promo = c.$5 == null ? null : idsPromo[c.$5!];
      idsCliente.add(
        await bd
            .into(bd.clientes)
            .insert(
              ClientesCompanion.insert(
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

    // Días de bloqueo: el primer día laborable entre 2 y 6 días, y otro entre 9
    // y 13 días.
    DateTime? primerLaborable(int desde, int hasta) {
      for (var o = desde; o <= hasta; o++) {
        if (dia(o).weekday != 7) return dia(o);
      }
      return null;
    }

    final diasBloqueo = <DateTime>[
      ?primerLaborable(2, 6),
      ?primerLaborable(9, 13),
    ];

    var contadorHuecos = 0;
    List<_Hueco> huecosDia(
      DateTime d, {
      required int minimo,
      required int maximo,
      int desde = 0,
    }) {
      final limite = cierre(d) - (diasBloqueo.contains(d) ? 120 : 0);
      var cursor = max(10 * 60, ((desde + 14) ~/ 15) * 15);
      final n = minimo + azar.nextInt(maximo - minimo + 1);
      final lista = <_Hueco>[];
      for (var i = 0; i < n; i++) {
        final inicio = cursor + azar.nextInt(3) * 15;
        final s = azar.nextInt(_servicios.length);
        // Algunas citas llevan un segundo servicio (si cabe antes del cierre).
        final doble = contadorHuecos++ % _cadaCitaDoble == 11;
        final extra = doble ? (s + 4) % _servicios.length : null;
        if (extra != null &&
            extra != s &&
            inicio + _servicios[s].$2 + _servicios[extra].$2 <= limite) {
          lista.add(_Hueco(d, inicio, [s, extra]));
          cursor = inicio + _servicios[s].$2 + _servicios[extra].$2;
          continue;
        }
        if (inicio + _servicios[s].$2 > limite) {
          // Reintenta con un servicio corto antes de rendirse.
          final corto = inicio + 30 <= limite;
          if (!corto) break;
          lista.add(_Hueco(d, inicio, [_servicioCorto]));
          cursor = inicio + 30;
          continue;
        }
        lista.add(_Hueco(d, inicio, [s]));
        cursor = inicio + _servicios[s].$2;
      }
      return lista;
    }

    final pasados = <_Hueco>[];
    for (var o = -42; o <= -1; o++) {
      final d = dia(o);
      if (d.weekday == 7) continue;
      pasados.addAll(huecosDia(d, minimo: 4, maximo: 8));
    }
    final futuros = <_Hueco>[];
    for (var o = 0; o <= 13; o++) {
      final d = dia(o);
      if (d.weekday == 7) continue;
      // Hoy solo después de la hora actual.
      final desde = o == 0 ? ahoraReal.hour * 60 + ahoraReal.minute + 1 : 0;
      futuros.addAll(huecosDia(d, minimo: 6, maximo: 10, desde: desde));
    }

    // ---- Estado de las citas pasadas.
    final estados = <EstadoCita>[];
    for (var i = 0; i < pasados.length; i++) {
      if (i == 9 || i == 37 || i == 71 || i == 120) {
        estados.add(EstadoCita.cancelada);
      } else if (azar.nextDouble() < 0.08) {
        estados.add(EstadoCita.noAsistio);
      } else {
        estados.add(EstadoCita.completada);
      }
    }

    // ---- Cliente de cada cita pasada. Las completadas siguen cupos para que
    // haya premio pendiente (0), premio reclamado (1) y clientes a medio camino.
    final secuencia = <int>[
      for (var i = 0; i < 12; i++) 0, // premio pendiente (10 visitas)
      for (var i = 0; i < 7; i++) 1, // premio reclamado (5 visitas)
      for (var i = 0; i < 3; i++) 2,
      for (var i = 0; i < 6; i++) 3,
      for (var i = 0; i < 4; i++) 4,
      for (var c = 5; c <= 9; c++)
        for (var i = 0; i < 2 + azar.nextInt(3); i++) c,
      for (var i = 0; i < 9; i++) 10, // premio pendiente (8 visitas)
      for (var i = 0; i < 4; i++) 11,
      for (var i = 0; i < 6; i++) 12,
      for (var i = 0; i < 10; i++) 13, // premio reclamado (8 visitas)
      for (var i = 0; i < 16; i++) 14, // premio pendiente (15 visitas)
      for (var i = 0; i < 9; i++) 15,
      for (var i = 0; i < 11; i++) 16, // dos premios pendientes (5 visitas)
      for (var c = 17; c <= 19; c++)
        for (var i = 0; i < 2 + azar.nextInt(3); i++) c,
    ]..shuffle(azar);
    var siguiente = 0;
    // Los que sobran van a clientes sin promoción.
    int clienteCompletada() => siguiente < secuencia.length
        ? secuencia[siguiente++]
        : 20 + azar.nextInt(4);

    for (var i = 0; i < pasados.length; i++) {
      final h = pasados[i];
      final cliente = estados[i] == EstadoCita.completada
          ? clienteCompletada()
          : azar.nextInt(_clientes.length);
      await _insertarCita(
        bd,
        h,
        idsCliente[cliente],
        [for (final s in h.servicios) idsServicio[s]],
        estados[i],
        notas: azar.nextInt(8) == 0 ? 'Quiere cambiar el diseño.' : null,
      );
    }
    for (final h in futuros) {
      await _insertarCita(bd, h, idsCliente[azar.nextInt(_clientes.length)], [
        for (final s in h.servicios) idsServicio[s],
      ], EstadoCita.programada);
    }

    // ---- Bloqueos de 2 horas al final de los días elegidos.
    const motivos = ['Cita médica', 'Trámite personal'];
    for (var i = 0; i < diasBloqueo.length; i++) {
      final d = diasBloqueo[i];
      final fin = cierre(d);
      await bd
          .into(bd.bloqueos)
          .insert(
            BloqueosCompanion.insert(
              inicio: DateTime(d.year, d.month, d.day, 0, fin - 120),
              fin: DateTime(d.year, d.month, d.day, 0, fin),
              motivo: Value(motivos[i]),
            ),
          );
    }

    // ---- Premios con las reglas reales de la app.
    for (var i = 0; i < idsCliente.length; i++) {
      final premios = await otorgarPremiosPendientes(bd, idsCliente[i]);
      if ((i == 1 || i == 13) && premios.isNotEmpty) {
        // Reclama el primero en la última cita completada (posterior a la que
        // lo ganó); esa cita deja de contar como visita.
        final libres = await citasParaReclamar(bd, idsCliente[i]);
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
  await (almacen ?? almacenAdjuntos).vaciar();
}

Future<int> _insertarCita(
  BaseDeDatos bd,
  _Hueco h,
  int clienteId,
  List<int> servicioIds,
  EstadoCita estado, {
  String? notas,
}) async {
  final citaId = await bd
      .into(bd.citas)
      .insert(
        CitasCompanion.insert(
          clienteId: Value(clienteId),
          inicio: DateTime(h.dia.year, h.dia.month, h.dia.day, 0, h.inicioMin),
          fin: DateTime(
            h.dia.year,
            h.dia.month,
            h.dia.day,
            0,
            h.inicioMin + h.duracion,
          ),
          estado: Value(estado),
          notas: Value(notas),
        ),
      );
  for (final (i, s) in h.servicios.indexed) {
    await bd
        .into(bd.citaServicios)
        .insert(
          CitaServiciosCompanion.insert(
            citaId: citaId,
            servicioId: servicioIds[i],
            orden: i,
            duracionMinutos: _servicios[s].$2,
            precio: Value(_servicios[s].$3),
          ),
        );
  }
  return citaId;
}
