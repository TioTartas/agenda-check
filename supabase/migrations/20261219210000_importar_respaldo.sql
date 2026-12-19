-- Fase 25d: subir un respaldo de la app a un negocio vacío de la nube.
--
-- importar_respaldo es "security invoker": corre con los permisos del usuario,
-- así que la seguridad por filas (RLS) también aplica dentro. Los errores usan
-- el mismo formato de siempre:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.
--
-- p_datos llega en el formato del servidor (claves en snake_case, fechas ISO en
-- UTC, cumpleanos 'yyyy-MM-dd'). Los ids del archivo nunca se usan como ids: se
-- reparten ids nuevos de las secuencias y se reescriben las referencias.

-- ---------------------------------------------------------------------------
-- Auxiliares (no se exponen por la Data API).
-- ---------------------------------------------------------------------------

-- El respaldo no se puede subir porque sus datos no son válidos.
create function privado.respaldo_danado()
returns void
language plpgsql
set search_path = ''
as $$
begin
  raise exception using errcode = 'P0001', message = 'respaldo_danado',
    detail = 'No se pudo subir el respaldo: los datos están dañados. No se guardó nada.';
end;
$$;

-- Lista de p_datos con esa clave: ausente o null es una lista vacía; si no es un
-- arreglo de objetos, el respaldo está dañado.
create function privado.lista_respaldo(p_datos jsonb, p_clave text)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_lista jsonb;
begin
  v_lista := p_datos -> p_clave;
  if v_lista is null or pg_catalog.jsonb_typeof(v_lista) = 'null' then
    return '[]'::jsonb;
  end if;
  if pg_catalog.jsonb_typeof(v_lista) <> 'array' or exists (
    select 1 from pg_catalog.jsonb_array_elements(v_lista) as e(v)
    where pg_catalog.jsonb_typeof(e.v) <> 'object'
  ) then
    perform privado.respaldo_danado();
  end if;
  return v_lista;
end;
$$;

-- Reparte un id nuevo (de la secuencia de la tabla) a cada fila de la lista y
-- devuelve el mapa {"id viejo": id nuevo}. Un id repetido o ausente en el
-- archivo es un respaldo dañado.
create function privado.mapa_ids_respaldo(p_filas jsonb, p_tabla text)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_secuencia pg_catalog.regclass;
  v_total bigint;
  v_distintos bigint;
  v_mapa jsonb;
begin
  v_secuencia := pg_catalog.pg_get_serial_sequence(p_tabla, 'id')::pg_catalog.regclass;
  select pg_catalog.count(*), pg_catalog.count(distinct x.id)
    into v_total, v_distintos
    from pg_catalog.jsonb_to_recordset(p_filas) as x(id bigint);
  if v_total <> v_distintos then
    perform privado.respaldo_danado();
  end if;
  select coalesce(
           pg_catalog.jsonb_object_agg(x.id::text, pg_catalog.nextval(v_secuencia)),
           '{}'::jsonb)
    into v_mapa
    from pg_catalog.jsonb_to_recordset(p_filas) as x(id bigint);
  return v_mapa;
end;
$$;

revoke execute on function privado.respaldo_danado() from public, anon;
revoke execute on function privado.lista_respaldo(jsonb, text) from public, anon;
revoke execute on function privado.mapa_ids_respaldo(jsonb, text) from public, anon;
grant execute on function privado.respaldo_danado() to authenticated;
grant execute on function privado.lista_respaldo(jsonb, text) to authenticated;
grant execute on function privado.mapa_ids_respaldo(jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- importar_respaldo: solo el dueño y solo en un negocio vacío (los ajustes de
-- colores y modo no cuentan como datos: se sobrescriben). Todo o nada.
-- Devuelve cuántas filas insertó en cada tabla.
-- ---------------------------------------------------------------------------
create function public.importar_respaldo(
  p_negocio_id bigint,
  p_datos jsonb
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_servicios jsonb;
  v_horarios jsonb;
  v_bloqueos jsonb;
  v_promociones jsonb;
  v_clientes jsonb;
  v_citas jsonb;
  v_cita_servicios jsonb;
  v_premios jsonb;
  v_ajustes jsonb;
  v_mapa_servicios jsonb;
  v_mapa_promociones jsonb;
  v_mapa_clientes jsonb;
  v_mapa_citas jsonb;
  v_nombre text;
  v_total bigint;
  v_n_servicios bigint;
  v_n_horarios bigint;
  v_n_bloqueos bigint;
  v_n_promociones bigint;
  v_n_clientes bigint;
  v_n_citas bigint;
  v_n_cita_servicios bigint;
  v_n_premios bigint;
begin
  if not privado.es_dueno(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  -- Se bloquea el negocio para que dos subidas a la vez no entren las dos.
  perform 1 from public.negocios n where n.id = p_negocio_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  -- Solo en un negocio vacío (los ajustes no cuentan).
  if exists (select 1 from public.clientes t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.servicios t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.citas t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.cita_servicios t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.promociones t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.premios t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.bloqueos t where t.negocio_id = p_negocio_id)
     or exists (select 1 from public.horarios_base t where t.negocio_id = p_negocio_id)
  then
    raise exception using errcode = 'P0001', message = 'negocio_no_vacio',
      detail = 'Este negocio ya tiene datos. El respaldo solo se puede subir a un negocio vacío.';
  end if;

  -- Forma general: un objeto, y cada lista (si viene) un arreglo de objetos.
  if p_datos is null or pg_catalog.jsonb_typeof(p_datos) <> 'object' then
    perform privado.respaldo_danado();
  end if;
  v_servicios := privado.lista_respaldo(p_datos, 'servicios');
  v_horarios := privado.lista_respaldo(p_datos, 'horarios_base');
  v_bloqueos := privado.lista_respaldo(p_datos, 'bloqueos');
  v_promociones := privado.lista_respaldo(p_datos, 'promociones');
  v_clientes := privado.lista_respaldo(p_datos, 'clientes');
  v_citas := privado.lista_respaldo(p_datos, 'citas');
  v_cita_servicios := privado.lista_respaldo(p_datos, 'cita_servicios');
  v_premios := privado.lista_respaldo(p_datos, 'premios');
  v_ajustes := privado.lista_respaldo(p_datos, 'ajustes');
  if p_datos ? 'nombre'
     and pg_catalog.jsonb_typeof(p_datos -> 'nombre') not in ('string', 'null') then
    perform privado.respaldo_danado();
  end if;

  begin
    -- Nombre del negocio (si viene no vacío).
    v_nombre := pg_catalog.btrim(p_datos ->> 'nombre');
    if v_nombre is not null and v_nombre <> '' then
      update public.negocios set nombre = v_nombre where id = p_negocio_id;
    end if;

    -- Modo y colores: se sobrescriben. Una clave repetida es un respaldo dañado.
    select pg_catalog.count(*) - pg_catalog.count(distinct x.clave)
      into v_total
      from pg_catalog.jsonb_to_recordset(v_ajustes) as x(clave text);
    if v_total <> 0 then
      perform privado.respaldo_danado();
    end if;
    insert into public.ajustes (negocio_id, clave, valor)
      select p_negocio_id, x.clave, x.valor
      from pg_catalog.jsonb_to_recordset(v_ajustes) as x(clave text, valor text)
      on conflict (negocio_id, clave) do update set valor = excluded.valor;

    -- Ids nuevos para las tablas con relaciones.
    v_mapa_servicios := privado.mapa_ids_respaldo(v_servicios, 'public.servicios');
    v_mapa_promociones := privado.mapa_ids_respaldo(v_promociones, 'public.promociones');
    v_mapa_clientes := privado.mapa_ids_respaldo(v_clientes, 'public.clientes');
    v_mapa_citas := privado.mapa_ids_respaldo(v_citas, 'public.citas');

    -- Referencias: una que apunta a un id que no está en el archivo (o una
    -- obligatoria ausente) es un respaldo dañado; nunca se descarta.
    if exists (
         select 1 from pg_catalog.jsonb_to_recordset(v_clientes) as x(promocion_id bigint)
         where x.promocion_id is not null
           and not (v_mapa_promociones ? x.promocion_id::text))
       or exists (
         select 1 from pg_catalog.jsonb_to_recordset(v_citas) as x(cliente_id bigint)
         where x.cliente_id is null or not (v_mapa_clientes ? x.cliente_id::text))
       or exists (
         select 1 from pg_catalog.jsonb_to_recordset(v_cita_servicios)
           as x(cita_id bigint, servicio_id bigint)
         where x.cita_id is null or not (v_mapa_citas ? x.cita_id::text)
            or x.servicio_id is null or not (v_mapa_servicios ? x.servicio_id::text))
       or exists (
         select 1 from pg_catalog.jsonb_to_recordset(v_premios)
           as x(cliente_id bigint, promocion_id bigint,
                cita_ganada_id bigint, cita_reclamo_id bigint)
         where x.cliente_id is null or not (v_mapa_clientes ? x.cliente_id::text)
            or x.promocion_id is null or not (v_mapa_promociones ? x.promocion_id::text)
            or (x.cita_ganada_id is not null
                and not (v_mapa_citas ? x.cita_ganada_id::text))
            or (x.cita_reclamo_id is not null
                and not (v_mapa_citas ? x.cita_reclamo_id::text)))
    then
      perform privado.respaldo_danado();
    end if;

    -- Inserciones por conjuntos, en el orden de las dependencias. Cada una
    -- cuenta lo insertado contra el largo de su lista.
    insert into public.servicios
      (id, negocio_id, nombre, duracion_minutos, precio, activo)
      overriding system value
      select (v_mapa_servicios ->> x.id::text)::bigint, p_negocio_id,
             x.nombre, x.duracion_minutos, x.precio, x.activo
      from pg_catalog.jsonb_to_recordset(v_servicios)
        as x(id bigint, nombre text, duracion_minutos integer,
             precio numeric, activo boolean);
    get diagnostics v_n_servicios = row_count;

    insert into public.horarios_base
      (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos, abierto)
      select p_negocio_id, x.dia_semana, x.hora_inicio_minutos,
             x.hora_fin_minutos, x.abierto
      from pg_catalog.jsonb_to_recordset(v_horarios)
        as x(dia_semana integer, hora_inicio_minutos integer,
             hora_fin_minutos integer, abierto boolean);
    get diagnostics v_n_horarios = row_count;

    insert into public.bloqueos
      (negocio_id, inicio, fin, motivo, serie_id, todo_el_dia)
      select p_negocio_id, x.inicio, x.fin, x.motivo, x.serie_id, x.todo_el_dia
      from pg_catalog.jsonb_to_recordset(v_bloqueos)
        as x(inicio timestamptz, fin timestamptz, motivo text,
             serie_id text, todo_el_dia boolean);
    get diagnostics v_n_bloqueos = row_count;

    insert into public.promociones
      (id, negocio_id, nombre, visitas_necesarias, tipo_premio,
       descuento_porcentaje, activa, creada_en)
      overriding system value
      select (v_mapa_promociones ->> x.id::text)::bigint, p_negocio_id,
             x.nombre, x.visitas_necesarias, x.tipo_premio,
             x.descuento_porcentaje, x.activa, x.creada_en
      from pg_catalog.jsonb_to_recordset(v_promociones)
        as x(id bigint, nombre text, visitas_necesarias integer,
             tipo_premio text, descuento_porcentaje integer, activa boolean,
             creada_en timestamptz);
    get diagnostics v_n_promociones = row_count;

    insert into public.clientes
      (id, negocio_id, nombre, telefono, cumpleanos, notas, fidelidad_desde,
       promocion_id, creada_en)
      overriding system value
      select (v_mapa_clientes ->> x.id::text)::bigint, p_negocio_id,
             x.nombre, x.telefono, x.cumpleanos, x.notas, x.fidelidad_desde,
             (v_mapa_promociones ->> x.promocion_id::text)::bigint, x.creada_en
      from pg_catalog.jsonb_to_recordset(v_clientes)
        as x(id bigint, nombre text, telefono text, cumpleanos date,
             notas text, fidelidad_desde timestamptz, promocion_id bigint,
             creada_en timestamptz);
    get diagnostics v_n_clientes = row_count;

    insert into public.citas
      (id, negocio_id, cliente_id, inicio, fin, estado, notas)
      overriding system value
      select (v_mapa_citas ->> x.id::text)::bigint, p_negocio_id,
             (v_mapa_clientes ->> x.cliente_id::text)::bigint,
             x.inicio, x.fin, x.estado, x.notas
      from pg_catalog.jsonb_to_recordset(v_citas)
        as x(id bigint, cliente_id bigint, inicio timestamptz,
             fin timestamptz, estado text, notas text);
    get diagnostics v_n_citas = row_count;

    insert into public.cita_servicios
      (negocio_id, cita_id, servicio_id, orden, duracion_minutos, precio)
      select p_negocio_id,
             (v_mapa_citas ->> x.cita_id::text)::bigint,
             (v_mapa_servicios ->> x.servicio_id::text)::bigint,
             x.orden, x.duracion_minutos, x.precio
      from pg_catalog.jsonb_to_recordset(v_cita_servicios)
        as x(cita_id bigint, servicio_id bigint, orden integer,
             duracion_minutos integer, precio numeric);
    get diagnostics v_n_cita_servicios = row_count;

    insert into public.premios
      (negocio_id, cliente_id, promocion_id, ganado_el, cita_ganada_id,
       ciclo_desde_anterior, reclamado_el, cita_reclamo_id)
      select p_negocio_id,
             (v_mapa_clientes ->> x.cliente_id::text)::bigint,
             (v_mapa_promociones ->> x.promocion_id::text)::bigint,
             x.ganado_el,
             (v_mapa_citas ->> x.cita_ganada_id::text)::bigint,
             x.ciclo_desde_anterior, x.reclamado_el,
             (v_mapa_citas ->> x.cita_reclamo_id::text)::bigint
      from pg_catalog.jsonb_to_recordset(v_premios)
        as x(cliente_id bigint, promocion_id bigint, ganado_el timestamptz,
             cita_ganada_id bigint, ciclo_desde_anterior timestamptz,
             reclamado_el timestamptz, cita_reclamo_id bigint);
    get diagnostics v_n_premios = row_count;
  exception
    -- Dos citas activas encimadas (la restricción de la tabla citas).
    when exclusion_violation then
      raise exception using errcode = 'P0001', message = 'citas_encimadas',
        detail = 'El respaldo tiene citas encimadas. No se guardó nada.';
    -- Cualquier otro dato que la base rechace: check, not null, llaves,
    -- únicos, texto, fecha o número inválidos. Los demás errores siguen su curso.
    when integrity_constraint_violation or data_exception then
      raise exception using errcode = 'P0001', message = 'respaldo_danado',
        detail = 'No se pudo subir el respaldo: los datos están dañados. No se guardó nada.';
  end;

  -- Lo insertado debe cuadrar con el largo de cada lista.
  if v_n_servicios <> pg_catalog.jsonb_array_length(v_servicios)
     or v_n_horarios <> pg_catalog.jsonb_array_length(v_horarios)
     or v_n_bloqueos <> pg_catalog.jsonb_array_length(v_bloqueos)
     or v_n_promociones <> pg_catalog.jsonb_array_length(v_promociones)
     or v_n_clientes <> pg_catalog.jsonb_array_length(v_clientes)
     or v_n_citas <> pg_catalog.jsonb_array_length(v_citas)
     or v_n_cita_servicios <> pg_catalog.jsonb_array_length(v_cita_servicios)
     or v_n_premios <> pg_catalog.jsonb_array_length(v_premios)
  then
    perform privado.respaldo_danado();
  end if;

  return pg_catalog.jsonb_build_object(
    'servicios', v_n_servicios,
    'horarios_base', v_n_horarios,
    'bloqueos', v_n_bloqueos,
    'promociones', v_n_promociones,
    'clientes', v_n_clientes,
    'citas', v_n_citas,
    'cita_servicios', v_n_cita_servicios,
    'premios', v_n_premios
  );
end;
$$;

-- Solo usuarios con sesión pueden llamarla.
revoke execute on function public.importar_respaldo(bigint, jsonb) from public, anon;
grant execute on function public.importar_respaldo(bigint, jsonb) to authenticated;
