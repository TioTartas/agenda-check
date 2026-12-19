import '../logica/disponibilidad.dart';
import 'ajustes_repo.dart' show AjustesNegocio, limpiarNombreNegocio;
import 'base_de_datos.dart';
import 'citas_repo.dart' show CitaDetalle;
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'fidelidad_repo.dart' show ResumenFidelidad;
import 'mapeos.dart';
import 'nube_catalogo.dart';
import 'promociones_repo.dart' show PremiosDeCliente;
import 'tablas.dart';
import 'tablero_repo.dart' show ResumenTablero;

// Ajustes, citas (fase 26), fidelidad y tablero sobre Supabase.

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

const textoCitasNoDisponibles =
    'Las citas en la nube todavía no están disponibles.';

// Las citas llegan en la fase 26: por ahora no hay ninguna.
class CitasNube implements DatosCitas {
  CitasNube(this._horarios, this._bloqueos);
  final HorariosNube _horarios;
  final BloqueosNube _bloqueos;

  @override
  Future<int> crearCita({
    required int clienteId,
    required List<int> servicioIds,
    required DateTime inicio,
    String? notas,
    List<String> adjuntos = const [],
  }) => Future.error(ErrorDatos(textoCitasNoDisponibles));

  @override
  Future<void> reprogramarCita(int citaId, DateTime nuevoInicio) =>
      Future.error(ErrorDatos(textoCitasNoDisponibles));

  @override
  Future<void> cancelarCita(int citaId) =>
      Future.error(ErrorDatos(textoCitasNoDisponibles));

  @override
  Future<Premio?> marcarEstado(
    int citaId,
    EstadoCita estado, {
    bool usarPremio = false,
  }) => Future.error(ErrorDatos(textoCitasNoDisponibles));

  @override
  Stream<List<CitaDetalle>> verCitasEntre(DateTime desde, DateTime hasta) =>
      Stream.value(const <CitaDetalle>[]);

  @override
  Stream<List<CitaDetalle>> verCitasDeCliente(int clienteId) =>
      Stream.value(const <CitaDetalle>[]);

  @override
  Stream<CitaDetalle?> verCita(int citaId) => Stream.value(null);

  // Con la jornada y los bloqueos de la nube; todavía sin citas.
  @override
  Future<List<DateTime>> horasDisponibles({
    required DateTime fecha,
    required int duracionMinutos,
    int? excluirCitaId,
  }) async {
    final inicioDia = DateTime(fecha.year, fecha.month, fecha.day);
    final finDia = DateTime(fecha.year, fecha.month, fecha.day + 1);
    final horario = await _horarios.leerHorarioDia(fecha.weekday);
    final bloqueos = await _bloqueos.leerEntre(inicioDia, finDia);
    return calcularHorasDisponibles(
      fecha: fecha,
      duracionMinutos: duracionMinutos,
      jornada: horario == null
          ? null
          : JornadaDia(
              abierto: horario.abierto,
              inicioMinutos: horario.horaInicioMinutos,
              finMinutos: horario.horaFinMinutos,
            ),
      ocupados: [
        for (final b in bloqueos) Intervalo(inicio: b.inicio, fin: b.fin),
      ],
      ahora: DateTime.now(),
    );
  }
}

class FidelidadNube implements DatosFidelidad {
  FidelidadNube(this._c);
  final ContextoNube _c;

  Future<ResumenFidelidad> _leerResumen(int clienteId) => _c.proteger(() async {
    final cliente = await _c.cliente
        .from('clientes')
        .select('fidelidad_desde, promocion_id')
        .eq('negocio_id', _c.negocioId)
        .eq('id', clienteId)
        .maybeSingle();
    Promocion? promocion;
    final promocionId = cliente?['promocion_id'];
    if (promocionId != null) {
      final fila = await _c.cliente
          .from('promociones')
          .select()
          .eq('negocio_id', _c.negocioId)
          .eq('id', promocionId as Object)
          .maybeSingle();
      promocion = fila == null ? null : promocionDeJson(fila);
    }
    // Sin citas todavía (fase 26): 0 visitas.
    return ResumenFidelidad(
      visitas: 0,
      ultimaVisita: null,
      contandoDesde: instanteONuloDeJson(cliente?['fidelidad_desde']),
      favoritos: const [],
      promocion: promocion,
    );
  });

  @override
  Stream<ResumenFidelidad> verFidelidad(int clienteId) => _c.avisos.ver(
    'fidelidad:$clienteId',
    {'clientes', 'promociones'},
    () => _leerResumen(clienteId),
  );

  Future<Map<int, ({int visitas, int? meta})>> _leerVisitas() =>
      _c.proteger(() async {
        final r = await Future.wait([
          _c.paginar(
            (d, h) => _c.cliente
                .from('clientes')
                .select('id, promocion_id')
                .eq('negocio_id', _c.negocioId)
                .not('promocion_id', 'is', null)
                .order('id', ascending: true)
                .range(d, h),
          ),
          _c.paginar(
            (d, h) => _c.cliente
                .from('promociones')
                .select('id, visitas_necesarias')
                .eq('negocio_id', _c.negocioId)
                .order('id', ascending: true)
                .range(d, h),
          ),
        ]);
        final metas = {
          for (final p in r[1])
            (p['id'] as num).toInt(): (p['visitas_necesarias'] as num).toInt(),
        };
        return {
          for (final c in r[0])
            (c['id'] as num).toInt(): (
              visitas: 0,
              meta: metas[(c['promocion_id'] as num).toInt()],
            ),
        };
      });

  @override
  Stream<Map<int, ({int visitas, int? meta})>> verVisitasPorCliente() => _c
      .avisos
      .ver('visitas_por_cliente', {'clientes', 'promociones'}, _leerVisitas);

  @override
  Future<void> reiniciarContador(int clienteId) =>
      _c.escribir({'clientes'}, () async {
        await _c.cliente.rpc(
          'reiniciar_fidelidad',
          params: {'p_negocio_id': _c.negocioId, 'p_cliente_id': clienteId},
        );
      });

  @override
  Future<void> suscribir(
    int clienteId,
    int promocionId, {
    required bool conservarVisitas,
  }) => _c.escribir({'clientes'}, () async {
    await _c.cliente.rpc(
      'suscribir_cliente',
      params: {
        'p_negocio_id': _c.negocioId,
        'p_cliente_id': clienteId,
        'p_promocion_id': promocionId,
        'p_conservar_visitas': conservarVisitas,
      },
    );
  });

  @override
  Future<void> desuscribir(int clienteId) => _c.actualizar(
    'clientes',
    clienteId,
    {'promocion_id': null},
    'El cliente no existe.',
  );

  // Los premios llegan con las citas (fase 26).
  @override
  Stream<List<Premio>> verPremios(int clienteId) =>
      Stream.value(const <Premio>[]);

  @override
  Stream<List<PremiosDeCliente>> verPremiosPendientes() =>
      Stream.value(const <PremiosDeCliente>[]);

  @override
  Future<List<Cita>> citasParaReclamar(int clienteId) =>
      Future.value(const <Cita>[]);

  @override
  Future<void> reclamarPremio(int premioId, int citaId) =>
      Future.error(ErrorDatos(textoCitasNoDisponibles));
}

class TableroNube implements DatosTablero {
  TableroNube(this._c, this._horarios, this._bloqueos);
  final ContextoNube _c;
  final HorariosNube _horarios;
  final BloqueosNube _bloqueos;

  @override
  Stream<ResumenTablero> verTablero({DateTime Function()? reloj}) =>
      _c.avisos.ver('tablero:${reloj == null ? '' : identityHashCode(reloj)}', {
        'clientes',
        'servicios',
        'horarios_base',
        'bloqueos',
      }, () => leerTablero((reloj ?? DateTime.now)()));

  // Citas y premios en 0 hasta la fase 26; el catálogo es real.
  @override
  Future<ResumenTablero> leerTablero(DateTime ahora) => _c.proteger(() async {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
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
    ]);
    final jornadaHoy = r[2] as HorarioDia?;
    final bloqueosHoy = r[3] as List<Bloqueo>;
    final proximo = r[4] as Map<String, dynamic>?;
    final minimo = r[5] == null
        ? null
        : ((r[5] as Map<String, dynamic>)['duracion_minutos'] as num).toInt();
    final huecos = jornadaHoy == null || minimo == null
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
            ],
            desdeMinutos: ahora.difference(hoy).inMinutes,
            minimoMinutos: minimo,
          );
    return ResumenTablero(
      citasHoy: 0,
      completadasHoy: 0,
      citasSemana: 0,
      siguienteCita: null,
      premiosPendientes: 0,
      serviciosActivos: r[0] as int,
      clientes: r[1] as int,
      jornadaHoy: jornadaHoy,
      huecosHoy: huecos,
      proximoBloqueo: proximo == null ? null : bloqueoDeJson(proximo),
    );
  });
}
