import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logica/disponibilidad.dart';
import 'base_de_datos.dart';
import 'citas_repo.dart' show CitaDetalle;
import 'contexto_nube.dart';
import 'datos.dart';
import 'errores_datos.dart';
import 'mapeos.dart';
import 'nube_catalogo.dart';
import 'tablas.dart';

// Citas sobre Supabase. Cada lectura trae la cita con su cliente y sus
// servicios en una sola consulta (embed). Las escrituras son funciones del
// servidor (RPC) que validan la hora y el estado en una transacción.

typedef _Filtro = PostgrestFilterBuilder<PostgrestList> Function(
  PostgrestFilterBuilder<PostgrestList> q,
);

const _seleccionDetalle =
    '*, clientes(*), cita_servicios(servicio_id, orden, duracion_minutos, '
    'precio, servicios(nombre))';

class CitasNube implements DatosCitas {
  CitasNube(this._c, this._horarios, this._bloqueos, this._adjuntos);
  final ContextoNube _c;
  final HorariosNube _horarios;
  final BloqueosNube _bloqueos;
  final DatosAdjuntos _adjuntos;

  @override
  Future<int> crearCita({
    int? clienteId,
    String? invitadoNombre,
    required List<int> servicioIds,
    required DateTime inicio,
    String? notas,
    List<Uint8List> imagenes = const [],
  }) async {
    final citaId = await _c.escribir({'citas'}, () async {
      final id = await _c.cliente.rpc(
        'crear_cita',
        params: {
          'p_negocio_id': _c.negocioId,
          'p_cliente_id': clienteId,
          'p_invitado_nombre': invitadoNombre,
          'p_servicio_ids': servicioIds,
          'p_inicio': instanteAJson(inicio),
          'p_notas': notas,
        },
      );
      return (id as num).toInt();
    });
    // El servidor solo acepta imágenes de una cita que ya existe.
    try {
      await _adjuntos.agregarAdjuntos(citaId, imagenes);
    } on ErrorDatos catch (e) {
      throw ErrorImagenesCita(e.message, esProblemaDeRed: e.esProblemaDeRed);
    }
    return citaId;
  }

  @override
  Future<void> reprogramarCita(int citaId, DateTime nuevoInicio) =>
      _c.escribir({'citas'}, () async {
        await _c.cliente.rpc(
          'reprogramar_cita',
          params: {
            'p_negocio_id': _c.negocioId,
            'p_cita_id': citaId,
            'p_nuevo_inicio': instanteAJson(nuevoInicio),
          },
        );
      });

  @override
  Future<Premio?> ligarCitaInvitado(int citaId, int clienteId) =>
      _c.escribir({'citas', 'premios', 'clientes'}, () async {
        final r = await _c.cliente.rpc(
          'ligar_cita_invitado',
          params: {
            'p_negocio_id': _c.negocioId,
            'p_cita_id': citaId,
            'p_cliente_id': clienteId,
          },
        );
        return r == null ? null : premioDeJson(r as Map<String, dynamic>);
      });

  @override
  Future<void> cancelarCita(int citaId) => _c.escribir({'citas'}, () async {
    await _c.cliente.rpc(
      'cancelar_cita',
      params: {'p_negocio_id': _c.negocioId, 'p_cita_id': citaId},
    );
  });

  @override
  Future<Premio?> marcarEstado(
    int citaId,
    EstadoCita estado, {
    bool usarPremio = false,
  }) => _c.escribir({'citas', 'premios', 'clientes'}, () async {
    final r = await _c.cliente.rpc(
      'marcar_estado',
      params: {
        'p_negocio_id': _c.negocioId,
        'p_cita_id': citaId,
        'p_estado': estado.name,
        'p_usar_premio': usarPremio,
      },
    );
    return r == null ? null : premioDeJson(r as Map<String, dynamic>);
  });

  Future<List<CitaDetalle>> _leerLista(
    _Filtro filtro, {
    required bool recientesPrimero,
  }) => _c.proteger(() async {
    final filas = await _c.paginar((d, h) {
      final q = filtro(
        _c.cliente
            .from('citas')
            .select(_seleccionDetalle)
            .eq('negocio_id', _c.negocioId),
      );
      return q
          .order('inicio', ascending: !recientesPrimero)
          .order('id', ascending: true)
          .range(d, h);
    });
    return filas.map(citaDetalleDeJson).toList();
  });

  // Lectura directa de las citas con inicio en [desde, hasta) (también la usa
  // el tablero).
  Future<List<CitaDetalle>> leerEntre(DateTime desde, DateTime hasta) =>
      _leerLista(
        (q) => q
            .gte('inicio', instanteAJson(desde))
            .lt('inicio', instanteAJson(hasta)),
        recientesPrimero: false,
      );

  @override
  Stream<List<CitaDetalle>> verCitasEntre(DateTime desde, DateTime hasta) =>
      _c.avisos.ver(
        'citas_entre:${instanteAJson(desde)}:${instanteAJson(hasta)}',
        {'citas', 'clientes', 'servicios'},
        () => leerEntre(desde, hasta),
      );

  @override
  Stream<List<CitaDetalle>> verCitasDeCliente(int clienteId) => _c.avisos.ver(
    'citas_de_cliente:$clienteId',
    {'citas', 'clientes', 'servicios'},
    () => _leerLista(
      (q) => q.eq('cliente_id', clienteId),
      recientesPrimero: true,
    ),
  );

  Future<CitaDetalle?> _leerCita(int citaId) => _c.proteger(() async {
    final fila = await _c.cliente
        .from('citas')
        .select(_seleccionDetalle)
        .eq('negocio_id', _c.negocioId)
        .eq('id', citaId)
        .maybeSingle();
    return fila == null ? null : citaDetalleDeJson(fila);
  });

  @override
  Stream<CitaDetalle?> verCita(int citaId) => _c.avisos.ver('cita:$citaId', {
    'citas',
    'clientes',
    'servicios',
  }, () => _leerCita(citaId));

  // Citas programadas o completadas que se cruzan con [inicioDia, finDia).
  Future<List<Intervalo>> _citasOcupadas(
    DateTime inicioDia,
    DateTime finDia,
    int? excluirCitaId,
  ) => _c.proteger(() async {
    final filas = await _c.paginar((d, h) {
      var q = _c.cliente
          .from('citas')
          .select('id, inicio, fin')
          .eq('negocio_id', _c.negocioId)
          .lt('inicio', instanteAJson(finDia))
          .gt('fin', instanteAJson(inicioDia))
          .inFilter('estado', [
            EstadoCita.programada.name,
            EstadoCita.completada.name,
          ]);
      if (excluirCitaId != null) q = q.neq('id', excluirCitaId);
      return q.order('id', ascending: true).range(d, h);
    });
    return [
      for (final f in filas)
        Intervalo(
          inicio: instanteDeJson(f['inicio']),
          fin: instanteDeJson(f['fin']),
        ),
    ];
  });

  // Con la jornada, los bloqueos y las citas de la nube.
  @override
  Future<List<DateTime>> horasDisponibles({
    required DateTime fecha,
    required int duracionMinutos,
    int? excluirCitaId,
  }) async {
    final inicioDia = DateTime(fecha.year, fecha.month, fecha.day);
    final finDia = DateTime(fecha.year, fecha.month, fecha.day + 1);
    // Future.wait lanza el error original (ya traducido a ErrorDatos).
    final r = await Future.wait<Object?>([
      _horarios.leerHorarioDia(fecha.weekday),
      _bloqueos.leerEntre(inicioDia, finDia),
      _citasOcupadas(inicioDia, finDia, excluirCitaId),
    ]);
    final horario = r[0] as HorarioDia?;
    final bloqueos = r[1] as List<Bloqueo>;
    final citas = r[2] as List<Intervalo>;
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
        ...citas,
      ],
      ahora: DateTime.now(),
    );
  }
}
