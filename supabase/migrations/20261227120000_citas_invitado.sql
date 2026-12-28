-- Citas de invitado: una cita puede no tener cliente registrado y llevar un
-- nombre temporal (invitado_nombre). Después UNA cita completada se liga a un
-- cliente con ligar_cita_invitado (por id de cita) y cuenta como visita.
--
-- Errores: errcode 'P0001', message = código en snake_case, detail = texto en
-- español (igual que las demás funciones).

-- ---------------------------------------------------------------------------
-- Tabla citas: cliente opcional + nombre del invitado.
-- ---------------------------------------------------------------------------
alter table public.citas alter column cliente_id drop not null;
alter table public.citas add column invitado_nombre text;
alter table public.citas
  add constraint citas_cliente_o_invitado
    check (cliente_id is not null or invitado_nombre is not null);
alter table public.citas
  add constraint citas_invitado_nombre_no_vacio
    check (invitado_nombre is null or char_length(btrim(invitado_nombre)) > 0);

-- ---------------------------------------------------------------------------
-- crear_cita: ahora con p_invitado_nombre. Lleva exactamente uno de
-- p_cliente_id o p_invitado_nombre. Se cambia la firma, así que se borra la
-- anterior (los parámetros nuevos tienen valor por defecto: se pasan por nombre).
-- ---------------------------------------------------------------------------
drop function public.crear_cita(bigint, bigint, bigint[], timestamptz, text, text[]);

create function public.crear_cita(
  p_negocio_id bigint,
  p_cliente_id bigint,
  p_servicio_ids bigint[],
  p_inicio timestamptz,
  p_notas text default null,
  p_adjuntos text[] default '{}',
  p_invitado_nombre text default null
)
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  v_duracion integer;
  v_notas text;
  v_cita_id bigint;
  v_archivo text;
  v_invitado text;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  -- Un cliente o un invitado, nunca ambos ni ninguno.
  if (p_cliente_id is null) = (p_invitado_nombre is null) then
    raise exception using errcode = 'P0001', message = 'cliente_o_invitado',
      detail = 'La cita lleva un cliente o un invitado, pero no ambos ni ninguno.';
  end if;
  v_invitado := pg_catalog.btrim(p_invitado_nombre);
  if p_invitado_nombre is not null and v_invitado = '' then
    raise exception using errcode = 'P0001', message = 'invitado_sin_nombre',
      detail = 'Escribe el nombre del invitado.';
  end if;

  if p_servicio_ids is null or pg_catalog.cardinality(p_servicio_ids) = 0 then
    raise exception using errcode = 'P0001', message = 'sin_servicios',
      detail = 'Elige al menos un servicio.';
  end if;
  if exists (select 1 from pg_catalog.unnest(p_servicio_ids) as t(id) where t.id is null) then
    raise exception using errcode = 'P0001', message = 'servicio_no_existe',
      detail = 'El servicio no existe.';
  end if;
  if (select pg_catalog.count(distinct t.id) from pg_catalog.unnest(p_servicio_ids) as t(id))
     <> pg_catalog.cardinality(p_servicio_ids) then
    raise exception using errcode = 'P0001', message = 'servicio_repetido',
      detail = 'Un servicio no puede repetirse en la cita.';
  end if;
  if coalesce(pg_catalog.cardinality(p_adjuntos), 0) > 5 then
    raise exception using errcode = 'P0001', message = 'demasiadas_imagenes',
      detail = 'Máximo 5 imágenes por cita.';
  end if;

  -- Todos los servicios deben existir en este negocio; la duración es la suma.
  if (select pg_catalog.count(*) from public.servicios s
        where s.negocio_id = p_negocio_id and s.id = any (p_servicio_ids))
     <> pg_catalog.cardinality(p_servicio_ids) then
    raise exception using errcode = 'P0001', message = 'servicio_no_existe',
      detail = 'El servicio no existe.';
  end if;
  select pg_catalog.sum(s.duracion_minutos)::integer into v_duracion
    from public.servicios s
    where s.negocio_id = p_negocio_id and s.id = any (p_servicio_ids);

  if p_cliente_id is not null and not exists (
    select 1 from public.clientes c
    where c.negocio_id = p_negocio_id and c.id = p_cliente_id
  ) then
    raise exception using errcode = 'P0001', message = 'cliente_no_existe',
      detail = 'El cliente no existe.';
  end if;

  perform privado.validar_horario(p_negocio_id, p_inicio, v_duracion);

  v_notas := nullif(pg_catalog.btrim(p_notas), '');

  begin
    insert into public.citas
      (negocio_id, cliente_id, invitado_nombre, inicio, fin, notas)
      values (
        p_negocio_id, p_cliente_id, v_invitado, p_inicio,
        p_inicio + v_duracion * interval '1 minute', v_notas
      )
      returning id into v_cita_id;
  exception when exclusion_violation then
    -- Otra cita se coló justo antes (carrera entre dos usuarios).
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end;

  -- Servicios con su orden y la duración y el precio de este momento.
  insert into public.cita_servicios
    (negocio_id, cita_id, servicio_id, orden, duracion_minutos, precio)
  select p_negocio_id, v_cita_id, s.id, (t.ord - 1)::integer,
         s.duracion_minutos, s.precio
    from pg_catalog.unnest(p_servicio_ids) with ordinality as t(id, ord)
    join public.servicios s on s.id = t.id and s.negocio_id = p_negocio_id;

  if p_adjuntos is not null then
    foreach v_archivo in array p_adjuntos loop
      insert into public.cita_adjuntos (negocio_id, cita_id, archivo)
        values (p_negocio_id, v_cita_id, v_archivo);
    end loop;
  end if;

  return v_cita_id;
end;
$$;

revoke execute on function public.crear_cita(bigint, bigint, bigint[], timestamptz, text, text[], text)
  from public, anon;
grant execute on function public.crear_cita(bigint, bigint, bigint[], timestamptz, text, text[], text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- marcar_estado: con cita de invitado (sin cliente) solo cambia el estado:
-- no usa premios, no otorga premios y no deshace premios.
-- ---------------------------------------------------------------------------
create or replace function public.marcar_estado(
  p_negocio_id bigint,
  p_cita_id bigint,
  p_estado text,
  p_usar_premio boolean default false
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_cita record;
  v_ganado public.premios;
  v_hay_ganado boolean;
  v_pendiente_id bigint;
  v_resultado jsonb;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  if p_estado is null or p_estado not in ('completada', 'noAsistio') then
    raise exception using errcode = 'P0001', message = 'estado_invalido',
      detail = 'Estado no válido: solo completada o no asistió.';
  end if;

  -- Se bloquea la cita y luego el cliente: dos dispositivos a la vez no cuentan doble.
  select c.cliente_id, c.estado, c.inicio into v_cita
    from public.citas c
    where c.id = p_cita_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cita_no_existe',
      detail = 'La cita no existe.';
  end if;
  if v_cita.estado = 'cancelada' then
    raise exception using errcode = 'P0001', message = 'cita_cancelada',
      detail = 'La cita está cancelada.';
  end if;
  if v_cita.estado = p_estado then
    return null;
  end if;
  if v_cita.inicio > pg_catalog.now() then
    raise exception using errcode = 'P0001', message = 'cita_no_empieza',
      detail = 'La cita todavía no empieza.';
  end if;

  -- Cita de invitado: sin premios; solo cambia el estado.
  if v_cita.cliente_id is null then
    if p_usar_premio then
      raise exception using errcode = 'P0001', message = 'invitado_sin_premios',
        detail = 'Las citas de invitado no tienen premios.';
    end if;
    begin
      update public.citas set estado = p_estado
        where id = p_cita_id and negocio_id = p_negocio_id;
    exception when exclusion_violation then
      raise exception using errcode = 'P0001', message = 'hora_no_disponible',
        detail = 'Esa hora ya no está disponible.';
    end;
    return null;
  end if;

  perform 1 from public.clientes c
    where c.id = v_cita.cliente_id and c.negocio_id = p_negocio_id
    for update;

  if p_estado = 'noAsistio' and v_cita.estado = 'completada' then
    -- Deshacer lo que esta cita provocó, antes de cambiarla.
    select * into v_ganado
      from public.premios p
      where p.cita_ganada_id = p_cita_id and p.negocio_id = p_negocio_id;
    v_hay_ganado := found;
    if v_hay_ganado and v_ganado.reclamado_el is not null then
      raise exception using errcode = 'P0001', message = 'premio_reclamado',
        detail = 'Esta cita dio un premio que ya se reclamó; no se puede cambiar.';
    end if;

    -- Si la cita reclamó un premio, vuelve a quedar pendiente.
    update public.premios
      set reclamado_el = null, cita_reclamo_id = null
      where cita_reclamo_id = p_cita_id and negocio_id = p_negocio_id;

    if v_hay_ganado then
      if exists (
        select 1 from public.premios p
        where p.negocio_id = p_negocio_id
          and p.cliente_id = v_ganado.cliente_id
          and p.id <> v_ganado.id
          and (p.ganado_el > v_ganado.ganado_el
               or (p.ganado_el = v_ganado.ganado_el and p.id > v_ganado.id))
      ) then
        raise exception using errcode = 'P0001', message = 'premios_posteriores',
          detail = 'Esta cita dio un premio y después se ganaron otros; no se puede cambiar.';
      end if;
      delete from public.premios
        where id = v_ganado.id and negocio_id = p_negocio_id;
      update public.clientes set fidelidad_desde = v_ganado.ciclo_desde_anterior
        where id = v_cita.cliente_id and negocio_id = p_negocio_id;
    end if;
  end if;

  -- Con p_usar_premio: el premio pendiente más antiguo (solo al completar).
  if p_estado = 'completada' and p_usar_premio then
    select p.id into v_pendiente_id
      from public.premios p
      where p.negocio_id = p_negocio_id
        and p.cliente_id = v_cita.cliente_id
        and p.reclamado_el is null
      order by p.ganado_el, p.id
      limit 1
      for update;
    if v_pendiente_id is null then
      raise exception using errcode = 'P0001', message = 'sin_premios_pendientes',
        detail = 'El cliente no tiene premios pendientes.';
    end if;
  end if;

  begin
    update public.citas set estado = p_estado
      where id = p_cita_id and negocio_id = p_negocio_id;
  exception when exclusion_violation then
    -- Una cita que no asistió ya no ocupaba su hora y otra se la quedó.
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end;

  if p_estado <> 'completada' then
    return null;
  end if;

  if v_pendiente_id is not null then
    update public.premios
      set reclamado_el = v_cita.inicio, cita_reclamo_id = p_cita_id
      where id = v_pendiente_id and negocio_id = p_negocio_id;
    return null;
  end if;

  -- El premio ganado por esta acción: el último creado (si se crearon varios).
  select pg_catalog.to_jsonb(g) into v_resultado
    from privado.otorgar_premios_pendientes(p_negocio_id, v_cita.cliente_id) g
    order by g.id desc
    limit 1;
  return v_resultado;
end;
$$;

-- ---------------------------------------------------------------------------
-- ligar_cita_invitado: liga UNA cita de invitado completada a un cliente (por
-- id de cita, nunca por nombre) y otorga los premios que esa visita provoque.
-- Devuelve el premio ganado (to_jsonb de la fila de premios) o null, igual que
-- marcar_estado.
-- ---------------------------------------------------------------------------
create function public.ligar_cita_invitado(
  p_negocio_id bigint,
  p_cita_id bigint,
  p_cliente_id bigint
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_cita record;
  v_resultado jsonb;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  select c.cliente_id, c.estado into v_cita
    from public.citas c
    where c.id = p_cita_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cita_no_existe',
      detail = 'La cita no existe.';
  end if;
  if v_cita.cliente_id is not null then
    raise exception using errcode = 'P0001', message = 'cita_ya_ligada',
      detail = 'La cita ya tiene cliente.';
  end if;
  if v_cita.estado <> 'completada' then
    raise exception using errcode = 'P0001', message = 'cita_no_completada',
      detail = 'Solo se pueden ligar citas completadas.';
  end if;

  perform 1 from public.clientes c
    where c.id = p_cliente_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cliente_no_existe',
      detail = 'El cliente no existe.';
  end if;

  update public.citas
    set cliente_id = p_cliente_id, invitado_nombre = null
    where id = p_cita_id and negocio_id = p_negocio_id;

  select pg_catalog.to_jsonb(g) into v_resultado
    from privado.otorgar_premios_pendientes(p_negocio_id, p_cliente_id) g
    order by g.id desc
    limit 1;
  return v_resultado;
end;
$$;

revoke execute on function public.ligar_cita_invitado(bigint, bigint, bigint)
  from public, anon;
grant execute on function public.ligar_cita_invitado(bigint, bigint, bigint)
  to authenticated;

-- ---------------------------------------------------------------------------
-- importar_respaldo: acepta citas de invitado (cliente_id nulo con
-- invitado_nombre). Misma función, solo cambian la validación de referencias y
-- el insert de citas.
-- ---------------------------------------------------------------------------
create or replace function public.importar_respaldo(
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
         select 1 from pg_catalog.jsonb_to_recordset(v_citas)
           as x(cliente_id bigint, invitado_nombre text)
         -- Cliente nulo solo si la cita es de invitado (con nombre).
         where (x.cliente_id is null and x.invitado_nombre is null)
            or (x.cliente_id is not null
                and not (v_mapa_clientes ? x.cliente_id::text)))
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
      (id, negocio_id, cliente_id, invitado_nombre, inicio, fin, estado, notas)
      overriding system value
      select (v_mapa_citas ->> x.id::text)::bigint, p_negocio_id,
             (v_mapa_clientes ->> x.cliente_id::text)::bigint,
             x.invitado_nombre, x.inicio, x.fin, x.estado, x.notas
      from pg_catalog.jsonb_to_recordset(v_citas)
        as x(id bigint, cliente_id bigint, invitado_nombre text,
             inicio timestamptz, fin timestamptz, estado text, notas text);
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

-- ---------------------------------------------------------------------------
-- reclamar_premio: igual que antes, pero una cita de invitado (cliente nulo) no
-- sirve para reclamar (antes "null <> x" no lanzaba el error).
-- ---------------------------------------------------------------------------
create or replace function public.reclamar_premio(
  p_negocio_id bigint,
  p_premio_id bigint,
  p_cita_id bigint
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_premio public.premios;
  v_cita record;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  select * into v_premio
    from public.premios p
    where p.id = p_premio_id and p.negocio_id = p_negocio_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'premio_no_existe',
      detail = 'El premio no existe.';
  end if;
  if v_premio.reclamado_el is not null then
    raise exception using errcode = 'P0001', message = 'premio_ya_reclamado',
      detail = 'El premio ya fue reclamado.';
  end if;

  -- Mismo orden de bloqueo que marcar_estado (cita, cliente, premio).
  select c.cliente_id, c.estado, c.inicio into v_cita
    from public.citas c
    where c.id = p_cita_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cita_no_existe',
      detail = 'La cita no existe.';
  end if;
  if v_cita.cliente_id is distinct from v_premio.cliente_id then
    raise exception using errcode = 'P0001', message = 'cita_de_otro_cliente',
      detail = 'La cita es de otro cliente.';
  end if;
  if v_cita.estado <> 'completada' then
    raise exception using errcode = 'P0001', message = 'cita_no_completada',
      detail = 'La cita debe estar completada.';
  end if;

  perform 1 from public.clientes c
    where c.id = v_premio.cliente_id and c.negocio_id = p_negocio_id
    for update;

  -- Con todo bloqueado se vuelve a mirar el premio por si alguien lo reclamó.
  select * into v_premio
    from public.premios p
    where p.id = p_premio_id and p.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'premio_no_existe',
      detail = 'El premio no existe.';
  end if;
  if v_premio.reclamado_el is not null then
    raise exception using errcode = 'P0001', message = 'premio_ya_reclamado',
      detail = 'El premio ya fue reclamado.';
  end if;

  -- La cita no debe haber reclamado ni ganado ya un premio.
  if exists (
    select 1 from public.premios p
    where p.negocio_id = p_negocio_id
      and (p.cita_reclamo_id = p_cita_id or p.cita_ganada_id = p_cita_id)
  ) then
    raise exception using errcode = 'P0001', message = 'cita_no_valida',
      detail = 'Esa cita no se puede usar para reclamar.';
  end if;

  update public.premios
    set reclamado_el = v_cita.inicio, cita_reclamo_id = p_cita_id
    where id = p_premio_id and negocio_id = p_negocio_id;
end;
$$;
