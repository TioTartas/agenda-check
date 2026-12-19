import 'base_de_datos.dart';
import 'contexto_nube.dart';
import 'datos.dart';
import 'fidelidad_repo.dart' show ResumenFidelidad;
import 'mapeos.dart';
import 'promociones_repo.dart' show PremiosDeCliente, descripcionPremio;
import 'tablas.dart';

// Fidelidad y premios sobre Supabase. El resumen y las visitas las calculan
// funciones del servidor (RPC); los premios se leen directo.
class FidelidadNube implements DatosFidelidad {
  FidelidadNube(this._c);
  final ContextoNube _c;

  Future<ResumenFidelidad> _leerResumen(int clienteId) => _c.proteger(() async {
    final r = await _c.cliente.rpc(
      'resumen_fidelidad',
      params: {'p_negocio_id': _c.negocioId, 'p_cliente_id': clienteId},
    );
    return resumenFidelidadDeJson(r as Map<String, dynamic>);
  });

  @override
  Future<ResumenFidelidad> leerFidelidad(int clienteId) =>
      _leerResumen(clienteId);

  @override
  Stream<ResumenFidelidad> verFidelidad(int clienteId) => _c.avisos.ver(
    'fidelidad:$clienteId',
    {'clientes', 'citas', 'servicios', 'promociones', 'premios'},
    () => _leerResumen(clienteId),
  );

  Future<Map<int, ({int visitas, int? meta})>> _leerVisitas() =>
      _c.proteger(() async {
        final r = await _c.cliente.rpc(
          'visitas_por_cliente',
          params: {'p_negocio_id': _c.negocioId},
        );
        return {
          for (final f in (r as List).cast<Map<String, dynamic>>())
            (f['cliente_id'] as num).toInt(): (
              visitas: (f['visitas'] as num).toInt(),
              meta: (f['meta'] as num?)?.toInt(),
            ),
        };
      });

  @override
  Stream<Map<int, ({int visitas, int? meta})>> verVisitasPorCliente() =>
      _c.avisos.ver('visitas_por_cliente', {
        'clientes',
        'citas',
        'promociones',
        'premios',
      }, _leerVisitas);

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
  }) => _c.escribir({'clientes', 'premios'}, () async {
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

  // Pendientes primero, luego por fecha ganada y por id (más reciente primero).
  Future<List<Premio>> _leerPremios(int clienteId) => _c.proteger(() async {
    final filas = await _c.paginar(
      (d, h) => _c.cliente
          .from('premios')
          .select()
          .eq('negocio_id', _c.negocioId)
          .eq('cliente_id', clienteId)
          .order('id', ascending: true)
          .range(d, h),
    );
    final premios = filas.map(premioDeJson).toList()
      ..sort((a, b) {
        final pa = a.reclamadoEl == null ? 0 : 1;
        final pb = b.reclamadoEl == null ? 0 : 1;
        if (pa != pb) return pa.compareTo(pb);
        final porFecha = b.ganadoEl.compareTo(a.ganadoEl);
        return porFecha != 0 ? porFecha : b.id.compareTo(a.id);
      });
    return premios;
  });

  @override
  Future<List<Premio>> leerPremios(int clienteId) => _leerPremios(clienteId);

  @override
  Stream<List<Premio>> verPremios(int clienteId) => _c.avisos.ver(
    'premios:$clienteId',
    {'premios'},
    () => _leerPremios(clienteId),
  );

  // Clientes con premios pendientes, los que llevan más tiempo esperando primero.
  Future<List<PremiosDeCliente>> _leerPendientes() => _c.proteger(() async {
    final filas = await _c.paginar(
      (d, h) => _c.cliente
          .from('premios')
          .select('*, clientes(*), promociones(*)')
          .eq('negocio_id', _c.negocioId)
          .isFilter('reclamado_el', null)
          .order('ganado_el', ascending: true)
          .order('id', ascending: true)
          .range(d, h),
    );
    // Los grupos quedan en orden de su premio más antiguo.
    final porCliente = <int, List<Map<String, dynamic>>>{};
    for (final f in filas) {
      porCliente.putIfAbsent((f['cliente_id'] as num).toInt(), () => []).add(f);
    }
    return [
      for (final grupo in porCliente.values)
        PremiosDeCliente(
          cliente: clienteDeJson(
            grupo.first['clientes'] as Map<String, dynamic>,
          ),
          pendientes: grupo.length,
          descripcion: {
            for (final f in grupo)
              descripcionPremio(
                promocionDeJson(f['promociones'] as Map<String, dynamic>),
              ),
          }.join(' · '),
          ganadoDesde: premioDeJson(grupo.first).ganadoEl,
        ),
    ];
  });

  @override
  Stream<List<PremiosDeCliente>> verPremiosPendientes() => _c.avisos.ver(
    'premios_pendientes',
    {'premios', 'clientes', 'promociones'},
    _leerPendientes,
  );

  // Citas completadas del cliente que no ganaron ni reclamaron un premio.
  @override
  Future<List<Cita>> citasParaReclamar(int clienteId) => _c.proteger(() async {
    final r = await Future.wait([
      _c.paginar(
        (d, h) => _c.cliente
            .from('citas')
            .select()
            .eq('negocio_id', _c.negocioId)
            .eq('cliente_id', clienteId)
            .eq('estado', EstadoCita.completada.name)
            .order('inicio', ascending: false)
            .order('id', ascending: true)
            .range(d, h),
      ),
      _c.paginar(
        (d, h) => _c.cliente
            .from('premios')
            .select('id, cita_ganada_id, cita_reclamo_id')
            .eq('negocio_id', _c.negocioId)
            .eq('cliente_id', clienteId)
            .order('id', ascending: true)
            .range(d, h),
      ),
    ]);
    final usadas = <int>{
      for (final p in r[1]) ...[
        if (p['cita_ganada_id'] != null) (p['cita_ganada_id'] as num).toInt(),
        if (p['cita_reclamo_id'] != null) (p['cita_reclamo_id'] as num).toInt(),
      ],
    };
    return [
      for (final c in r[0].map(citaDeJson))
        if (!usadas.contains(c.id)) c,
    ];
  });

  @override
  Future<void> reclamarPremio(int premioId, int citaId) =>
      _c.escribir({'premios'}, () async {
        await _c.cliente.rpc(
          'reclamar_premio',
          params: {
            'p_negocio_id': _c.negocioId,
            'p_premio_id': premioId,
            'p_cita_id': citaId,
          },
        );
      });
}
