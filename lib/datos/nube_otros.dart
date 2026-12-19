import '../logica/disponibilidad.dart';
import 'ajustes_repo.dart' show AjustesNegocio, limpiarNombreNegocio;
import 'base_de_datos.dart';
import 'citas_repo.dart' show CitaDetalle;
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'mapeos.dart';
import 'nube_catalogo.dart';
import 'nube_citas.dart' show CitasNube;
import 'tablas.dart';
import 'tablero_repo.dart' show ResumenTablero;

// Ajustes y tablero sobre Supabase.

class AjustesNube implements DatosAjustes {
  AjustesNube(this._c);
  final ContextoNube _c;

  @override
  Stream<AjustesNegocio> verAjustesNegocio() =>
      _c.avisos.ver('ajustes', {'negocios', 'ajustes'}, leerAjustesNegocio);

  @override
  Future<AjustesNegocio> leerAjustesNegocio() => _c.proteger(() async {
    // El nombre vive en negocios.nombre; modo y colores, en la tabla ajustes.
    final r = await Future.wait<Object?>([
      _c.cliente
          .from('negocios')
          .select('nombre')
          .eq('id', _c.negocioId)
          .maybeSingle(),
      _c.cliente
          .from('ajustes')
          .select('clave, valor')
          .eq('negocio_id', _c.negocioId),
    ]);
    final negocio = r[0] as Map<String, dynamic>?;
    return ajustesDeJson(
      nombreNegocio: negocio?['nombre'] as String?,
      filas: (r[1] as List).cast<Map<String, dynamic>>(),
    );
  });

  @override
  Future<void> guardarNombreNegocio(String nombre) async {
    final limpio = limpiarNombreNegocio(nombre);
    await _c.escribir({'negocios'}, () async {
      final filas = await _c.cliente
          .from('negocios')
          .update({'nombre': limpio})
          .eq('id', _c.negocioId)
          .select('id');
      // RLS no deja cambiarlo a quien no es dueño: la fila no se toca.
      if (filas.isEmpty) throw ErrorDatos(textoSinPermisoDatos);
    });
  }

  Future<void> _guardarFilas(Map<String, String> filas) {
    if (filas.isEmpty) return Future.value();
    return _c.escribir({'ajustes'}, () async {
      await _c.cliente.from('ajustes').upsert([
        for (final e in filas.entries)
          {'negocio_id': _c.negocioId, 'clave': e.key, 'valor': e.value},
      ], onConflict: 'negocio_id,clave');
    });
  }

  @override
  Future<void> guardarModoOscuro(bool oscuro) =>
      _guardarFilas(ajustesAFilas(oscuro: oscuro));

  @override
  Future<void> guardarColores({
    int? principal,
    int? textoClaro,
    int? textoOscuro,
  }) => _guardarFilas(
    ajustesAFilas(
      principal: principal,
      textoClaro: textoClaro,
      textoOscuro: textoOscuro,
    ),
  );

  @override
  Future<void> restablecerApariencia() => _c.escribir({'ajustes'}, () async {
    await _c.cliente
        .from('ajustes')
        .delete()
        .eq('negocio_id', _c.negocioId)
        .inFilter('clave', [
          ...ajustesAFilas(
            oscuro: true,
            principal: 0,
            textoClaro: 0,
            textoOscuro: 0,
          ).keys,
        ]);
  });
}

class TableroNube implements DatosTablero {
  TableroNube(this._c, this._horarios, this._bloqueos, this._citas);
  final ContextoNube _c;
  final HorariosNube _horarios;
  final BloqueosNube _bloqueos;
  final CitasNube _citas;

  @override
  Stream<ResumenTablero> verTablero({DateTime Function()? reloj}) =>
      _c.avisos.ver('tablero:${reloj == null ? '' : identityHashCode(reloj)}', {
        'clientes',
        'servicios',
        'horarios_base',
        'bloqueos',
        'citas',
        'premios',
      }, () => leerTablero((reloj ?? DateTime.now)()));

  // Mismo cálculo que tablero_repo.leerTablero.
  @override
  Future<ResumenTablero> leerTablero(DateTime ahora) => _c.proteger(() async {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
    final lunes = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - (ahora.weekday - 1),
    );
    final lunesSig = DateTime(lunes.year, lunes.month, lunes.day + 7);
    final r = await Future.wait<Object?>([
      _c.cliente
          .from('servicios')
          .count()
          .eq('negocio_id', _c.negocioId)
          .eq('activo', true),
      _c.cliente.from('clientes').count().eq('negocio_id', _c.negocioId),
      _horarios.leerHorarioDia(ahora.weekday),
      _bloqueos.leerEntre(hoy, manana),
      _c.cliente
          .from('bloqueos')
          .select()
          .eq('negocio_id', _c.negocioId)
          .gt('fin', instanteAJson(ahora))
          .order('inicio', ascending: true)
          .order('id', ascending: true)
          .limit(1)
          .maybeSingle(),
      _c.cliente
          .from('servicios')
          .select('duracion_minutos')
          .eq('negocio_id', _c.negocioId)
          .eq('activo', true)
          .order('duracion_minutos', ascending: true)
          .limit(1)
          .maybeSingle(),
      _citas.leerEntre(lunes, lunesSig),
      _c.cliente
          .from('premios')
          .count()
          .eq('negocio_id', _c.negocioId)
          .isFilter('reclamado_el', null),
    ]);
    final jornadaHoy = r[2] as HorarioDia?;
    final bloqueosHoy = r[3] as List<Bloqueo>;
    final proximo = r[4] as Map<String, dynamic>?;
    final minimo = r[5] == null
        ? null
        : ((r[5] as Map<String, dynamic>)['duracion_minutos'] as num).toInt();
    // Citas de la semana sin canceladas, y las de hoy.
    final semana = [
      for (final d in r[6] as List<CitaDetalle>)
        if (d.cita.estado != EstadoCita.cancelada) d,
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
    final huecos = jornadaHoy == null || minimo == null || minimo <= 0
        ? 0
        : contarHuecos(
            fecha: hoy,
            jornada: JornadaDia(
              abierto: jornadaHoy.abierto,
              inicioMinutos: jornadaHoy.horaInicioMinutos,
              finMinutos: jornadaHoy.horaFinMinutos,
            ),
            ocupados: [
              for (final b in bloqueosHoy)
                Intervalo(inicio: b.inicio, fin: b.fin),
              for (final d in delDia)
                if (d.cita.estado == EstadoCita.programada ||
                    d.cita.estado == EstadoCita.completada)
                  Intervalo(inicio: d.cita.inicio, fin: d.cita.fin),
            ],
            desdeMinutos: ahora.difference(hoy).inMinutes,
            minimoMinutos: minimo,
          );
    return ResumenTablero(
      citasHoy: delDia.length,
      completadasHoy: delDia
          .where((d) => d.cita.estado == EstadoCita.completada)
          .length,
      citasSemana: semana.length,
      siguienteCita: siguiente,
      premiosPendientes: r[7] as int,
      serviciosActivos: r[0] as int,
      clientes: r[1] as int,
      jornadaHoy: jornadaHoy,
      huecosHoy: huecos,
      proximoBloqueo: proximo == null ? null : bloqueoDeJson(proximo),
    );
  });
}
