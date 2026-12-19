import 'base_de_datos.dart';
import 'bloqueos_repo.dart' show generarFechasSerie;
import 'contexto_nube.dart';
import 'datos.dart';
import 'mapeos.dart';
import 'tablas.dart';

// Áreas del catálogo sobre Supabase: clientes, servicios, horarios, bloqueos y
// promociones. Siempre se filtra por negocio_id al leer, actualizar y borrar,
// y se manda al insertar.

class ClientesNube implements DatosClientes {
  ClientesNube(this._c);
  final ContextoNube _c;

  @override
  Stream<List<Cliente>> verClientes() =>
      _c.avisos.ver('clientes', {'clientes'}, leerClientes);

  @override
  Future<List<Cliente>> leerClientes() => _c.proteger(() async {
    final filas = await _c.paginar(
      (d, h) => _c.cliente
          .from('clientes')
          .select()
          .eq('negocio_id', _c.negocioId)
          .order('nombre', ascending: true)
          .order('id', ascending: true)
          .range(d, h),
    );
    return filas.map(clienteDeJson).toList();
  });

  @override
  Future<Cliente?> leerCliente(int id) => _c.proteger(() async {
    final fila = await _c.cliente
        .from('clientes')
        .select()
        .eq('negocio_id', _c.negocioId)
        .eq('id', id)
        .maybeSingle();
    return fila == null ? null : clienteDeJson(fila);
  });

  @override
  Future<int> crearCliente({
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) => _c.insertar('clientes', {
    'nombre': nombre,
    'telefono': telefono,
    'cumpleanos': cumpleanos == null ? null : fechaAJson(cumpleanos),
    'notas': notas,
  });

  @override
  Future<void> editarCliente(
    int id, {
    required String nombre,
    String? telefono,
    DateTime? cumpleanos,
    String? notas,
  }) => _c.actualizar('clientes', id, {
    'nombre': nombre,
    'telefono': telefono,
    'cumpleanos': cumpleanos == null ? null : fechaAJson(cumpleanos),
    'notas': notas,
  }, 'El cliente no existe.');
}

class ServiciosNube implements DatosServicios {
  ServiciosNube(this._c);
  final ContextoNube _c;

  @override
  Stream<List<Servicio>> verServiciosActivos() =>
      _c.avisos.ver('servicios_activos', {'servicios'}, leerServiciosActivos);

  @override
  Future<List<Servicio>> leerServiciosActivos() => _c.proteger(() async {
    final filas = await _c.paginar(
      (d, h) => _c.cliente
          .from('servicios')
          .select()
          .eq('negocio_id', _c.negocioId)
          .eq('activo', true)
          .order('nombre', ascending: true)
          .order('id', ascending: true)
          .range(d, h),
    );
    return filas.map(servicioDeJson).toList();
  });

  @override
  Future<int> crearServicio({
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) => _c.insertar('servicios', {
    'nombre': nombre,
    'duracion_minutos': duracionMinutos,
    'precio': precio,
  });

  @override
  Future<void> editarServicio(
    int id, {
    required String nombre,
    required int duracionMinutos,
    double? precio,
  }) => _c.actualizar('servicios', id, {
    'nombre': nombre,
    'duracion_minutos': duracionMinutos,
    'precio': precio,
  }, 'El servicio no existe.');

  @override
  Future<void> desactivarServicio(int id) => _c.actualizar('servicios', id, {
    'activo': false,
  }, 'El servicio no existe.');
}

class HorariosNube implements DatosHorarios {
  HorariosNube(this._c);
  final ContextoNube _c;

  Future<List<HorarioDia>> _leerTodos() => _c.proteger(() async {
    final filas = await _c.cliente
        .from('horarios_base')
        .select()
        .eq('negocio_id', _c.negocioId)
        .order('dia_semana', ascending: true);
    return filas.map(horarioDiaDeJson).toList();
  });

  @override
  Stream<List<HorarioDia>> verHorarios() =>
      _c.avisos.ver('horarios', {'horarios_base'}, _leerTodos);

  @override
  Future<HorarioDia?> leerHorarioDia(int diaSemana) => _c.proteger(() async {
    final fila = await _c.cliente
        .from('horarios_base')
        .select()
        .eq('negocio_id', _c.negocioId)
        .eq('dia_semana', diaSemana)
        .maybeSingle();
    return fila == null ? null : horarioDiaDeJson(fila);
  });

  @override
  Future<void> guardarHorarioDia({
    required int diaSemana,
    required bool abierto,
    required int inicioMinutos,
    required int finMinutos,
  }) async {
    if (abierto && finMinutos <= inicioMinutos) {
      throw ArgumentError('La hora de fin debe ser después de la de inicio');
    }
    await _c.escribir({'horarios_base'}, () async {
      await _c.cliente.from('horarios_base').upsert({
        'negocio_id': _c.negocioId,
        'dia_semana': diaSemana,
        'hora_inicio_minutos': inicioMinutos,
        'hora_fin_minutos': finMinutos,
        'abierto': abierto,
      }, onConflict: 'negocio_id,dia_semana');
    });
  }

  @override
  Future<void> aplicarATodosLosDias({
    required int inicioMinutos,
    required int finMinutos,
  }) async {
    if (finMinutos <= inicioMinutos) {
      throw ArgumentError('La hora de fin debe ser después de la de inicio');
    }
    await _c.escribir({'horarios_base'}, () async {
      await _c.cliente.rpc(
        'guardar_horarios',
        params: {
          'p_negocio_id': _c.negocioId,
          'p_horarios': [
            for (var dia = 1; dia <= 7; dia++)
              {
                'dia_semana': dia,
                'hora_inicio_minutos': inicioMinutos,
                'hora_fin_minutos': finMinutos,
                'abierto': true,
              },
          ],
        },
      );
    });
  }
}

class BloqueosNube implements DatosBloqueos {
  BloqueosNube(this._c);
  final ContextoNube _c;

  @override
  Future<int> crearBloqueo({
    required DateTime inicio,
    required DateTime fin,
    String? motivo,
    bool todoElDia = false,
  }) async {
    if (!todoElDia && !fin.isAfter(inicio)) {
      throw ArgumentError('El fin debe ser después del inicio.');
    }
    // Todo el día: el servidor calcula las medianoches en la zona del negocio a
    // partir del DÍA de cada extremo. Se manda el mediodía local de ese día para
    // que la diferencia entre zonas no lo corra.
    final i = todoElDia
        ? DateTime(inicio.year, inicio.month, inicio.day, 12)
        : inicio;
    final f = todoElDia ? DateTime(fin.year, fin.month, fin.day, 12) : fin;
    if (todoElDia && f.isBefore(i)) {
      throw ArgumentError('El fin debe ser después del inicio.');
    }
    return _c.escribir({'bloqueos'}, () async {
      final id = await _c.cliente.rpc(
        'crear_bloqueo',
        params: {
          'p_negocio_id': _c.negocioId,
          'p_inicio': instanteAJson(i),
          'p_fin': instanteAJson(f),
          'p_todo_el_dia': todoElDia,
          'p_motivo': motivo,
        },
      );
      return (id as num).toInt();
    });
  }

  @override
  Future<int> crearSerieBloqueos({
    required DateTime desde,
    required DateTime hasta,
    required Set<int> diasSemana,
    required int inicioMinutos,
    required int finMinutos,
    String? motivo,
  }) {
    // Mismas validaciones que la base local (antes de ir al servidor).
    generarFechasSerie(
      desde: desde,
      hasta: hasta,
      diasSemana: diasSemana,
      inicioMinutos: inicioMinutos,
      finMinutos: finMinutos,
    );
    return _c.escribir({'bloqueos'}, () async {
      final total = await _c.cliente.rpc(
        'crear_bloqueos_serie',
        params: {
          'p_negocio_id': _c.negocioId,
          'p_desde': fechaAJson(desde),
          'p_hasta': fechaAJson(hasta),
          'p_dias_semana': (diasSemana.toList()..sort()),
          'p_inicio_minutos': inicioMinutos,
          'p_fin_minutos': finMinutos,
          'p_motivo': motivo,
        },
      );
      return (total as num).toInt();
    });
  }

  @override
  Future<void> borrarBloqueo(int id) => _c.escribir({'bloqueos'}, () async {
    await _c.cliente
        .from('bloqueos')
        .delete()
        .eq('negocio_id', _c.negocioId)
        .eq('id', id);
  });

  @override
  Future<int> borrarSerieDesde(String serieId, DateTime desde) =>
      _c.escribir({'bloqueos'}, () async {
        final filas = await _c.cliente
            .from('bloqueos')
            .delete()
            .eq('negocio_id', _c.negocioId)
            .eq('serie_id', serieId)
            .gte('inicio', instanteAJson(desde))
            .select('id');
        return filas.length;
      });

  Future<List<Bloqueo>> _leer({
    DateTime? inicioAntesDe,
    DateTime? finDespuesDe,
  }) => _c.proteger(() async {
    final filas = await _c.paginar((d, h) {
      var q = _c.cliente
          .from('bloqueos')
          .select()
          .eq('negocio_id', _c.negocioId);
      if (inicioAntesDe != null) {
        q = q.lt('inicio', instanteAJson(inicioAntesDe));
      }
      if (finDespuesDe != null) {
        q = q.gt('fin', instanteAJson(finDespuesDe));
      }
      return q
          .order('inicio', ascending: true)
          .order('id', ascending: true)
          .range(d, h);
    });
    return filas.map(bloqueoDeJson).toList();
  });

  @override
  Stream<List<Bloqueo>> verBloqueosDesde(DateTime desde) => _c.avisos.ver(
    'bloqueos_desde:${instanteAJson(desde)}',
    {'bloqueos'},
    () => _leer(finDespuesDe: desde),
  );

  @override
  Stream<List<Bloqueo>> verBloqueosEntre(DateTime desde, DateTime hasta) =>
      _c.avisos.ver(
        'bloqueos_entre:${instanteAJson(desde)}:${instanteAJson(hasta)}',
        {'bloqueos'},
        () => _leer(inicioAntesDe: hasta, finDespuesDe: desde),
      );

  // Para disponibilidad y tablero.
  Future<List<Bloqueo>> leerEntre(DateTime desde, DateTime hasta) =>
      _leer(inicioAntesDe: hasta, finDespuesDe: desde);
}

class PromocionesNube implements DatosPromociones {
  PromocionesNube(this._c);
  final ContextoNube _c;

  Future<List<Promocion>> _leer({required bool soloActivas}) =>
      _c.proteger(() async {
        final filas = await _c.paginar((d, h) {
          var q = _c.cliente
              .from('promociones')
              .select()
              .eq('negocio_id', _c.negocioId);
          if (soloActivas) q = q.eq('activa', true);
          return q
              .order('nombre', ascending: true)
              .order('id', ascending: true)
              .range(d, h);
        });
        return filas.map(promocionDeJson).toList();
      });

  @override
  Future<List<Promocion>> leerPromociones({bool soloActivas = true}) =>
      _leer(soloActivas: soloActivas);

  @override
  Stream<List<Promocion>> verPromociones({bool soloActivas = true}) =>
      _c.avisos.ver('promociones:${soloActivas ? 'activas' : 'todas'}', {
        'promociones',
      }, () => _leer(soloActivas: soloActivas));

  @override
  Future<int> crearPromocion({
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  }) => _c.escribir({'promociones'}, () async {
    final id = await _c.cliente.rpc(
      'crear_promocion',
      params: {
        'p_negocio_id': _c.negocioId,
        'p_nombre': nombre,
        'p_visitas_necesarias': visitasNecesarias,
        'p_tipo_premio': tipoPremio.name,
        'p_descuento_porcentaje': descuentoPorcentaje,
      },
    );
    return (id as num).toInt();
  });

  @override
  Future<void> editarPromocion(
    int promocionId, {
    required String nombre,
    required int visitasNecesarias,
    required TipoPremio tipoPremio,
    int? descuentoPorcentaje,
  }) => _c.escribir({'promociones', 'clientes', 'premios'}, () async {
    await _c.cliente.rpc(
      'editar_promocion',
      params: {
        'p_negocio_id': _c.negocioId,
        'p_promocion_id': promocionId,
        'p_nombre': nombre,
        'p_visitas_necesarias': visitasNecesarias,
        'p_tipo_premio': tipoPremio.name,
        'p_descuento_porcentaje': descuentoPorcentaje,
      },
    );
  });

  @override
  Future<void> quitarPromocion(int promocionId) => _c.actualizar(
    'promociones',
    promocionId,
    {'activa': false},
    'La promoción no existe.',
  );
}
