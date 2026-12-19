-- Fase 23a (parte 1): operaciones de agenda como funciones de Postgres (RPC).
-- Reemplazan las transacciones de Drift de lib/datos/citas_repo.dart y
-- lib/datos/disponibilidad_repo.dart.
--
-- Todas son "security invoker": corren con los permisos del usuario que llama,
-- así que la seguridad por filas (RLS) también aplica dentro de ellas.
-- Los errores usan siempre el mismo formato:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.

-- ---------------------------------------------------------------------------
-- Auxiliar (no se expone por la Data API): ¿esta hora está disponible?
-- Mismas reglas que calcularHorasDisponibles de Dart:
--  - el día de la semana y los minutos del día se miden en la zona horaria del
--    negocio (1 = lunes ... 7 = domingo);
--  - el día debe estar abierto y la cita entera dentro de la jornada;
--  - el inicio cae en la rejilla de 15 minutos que arranca en la hora de
--    apertura de la jornada (no en múltiplos de 15 del reloj);
--  - no se cruza con bloqueos ni con citas programadas o completadas (tocarse
--    en el borde no cuenta); al reprogramar se ignora la propia cita;
--  - no empieza antes de (ahora - 15 minutos); "ahora" es la hora del servidor.
-- ---------------------------------------------------------------------------
create function privado.validar_horario(
  p_negocio_id bigint,
  p_inicio timestamptz,
  p_duracion_minutos integer,
  p_excluir_cita_id bigint default null
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_zona text;
  v_local timestamp;
  v_dia integer;
  v_minutos integer;
  v_fin timestamptz;
  v_horario record;
begin
  select n.zona_horaria into v_zona
    from public.negocios n
    where n.id = p_negocio_id;
  if v_zona is null then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  v_local := p_inicio at time zone v_zona;
  v_dia := pg_catalog.date_part('isodow', v_local)::integer;
  v_minutos := (pg_catalog.date_part('hour', v_local) * 60
                + pg_catalog.date_part('minute', v_local))::integer;

  -- Duración válida y la hora sin segundos (la rejilla es de minutos exactos).
  if p_duracion_minutos is null or p_duracion_minutos <= 0
     or v_local <> pg_catalog.date_trunc('minute', v_local) then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end if;

  -- Día abierto y dentro de la jornada, en la rejilla de 15 minutos.
  select h.abierto, h.hora_inicio_minutos, h.hora_fin_minutos into v_horario
    from public.horarios_base h
    where h.negocio_id = p_negocio_id and h.dia_semana = v_dia;
  if not found or not v_horario.abierto
     or v_minutos < v_horario.hora_inicio_minutos
     or v_minutos + p_duracion_minutos > v_horario.hora_fin_minutos
     or (v_minutos - v_horario.hora_inicio_minutos) % 15 <> 0 then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end if;

  -- No en el pasado (con 15 minutos de gracia).
  if p_inicio < pg_catalog.now() - interval '15 minutes' then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end if;

  v_fin := p_inicio + p_duracion_minutos * interval '1 minute';

  -- Sin cruce con bloqueos.
  if exists (
    select 1 from public.bloqueos b
    where b.negocio_id = p_negocio_id
      and b.inicio < v_fin and b.fin > p_inicio
  ) then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end if;

  -- Sin cruce con citas que ocupan tiempo (programadas y completadas).
  if exists (
    select 1 from public.citas c
    where c.negocio_id = p_negocio_id
      and c.estado in ('programada', 'completada')
      and c.id is distinct from p_excluir_cita_id
      and c.inicio < v_fin and c.fin > p_inicio
  ) then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end if;
end;
$$;

revoke execute on function privado.validar_horario(bigint, timestamptz, integer, bigint)
  from public, anon;
grant execute on function privado.validar_horario(bigint, timestamptz, integer, bigint)
  to authenticated;

-- ---------------------------------------------------------------------------
-- crear_cita: una cita con uno o más servicios (en el orden dado, sin
-- repetidos). El fin es el inicio más la suma de las duraciones. Devuelve el id.
-- p_adjuntos son nombres de archivo (máximo 5).
-- ---------------------------------------------------------------------------
create function public.crear_cita(
  p_negocio_id bigint,
  p_cliente_id bigint,
  p_servicio_ids bigint[],
  p_inicio timestamptz,
  p_notas text default null,
  p_adjuntos text[] default '{}'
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
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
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

  if not exists (
    select 1 from public.clientes c
    where c.negocio_id = p_negocio_id and c.id = p_cliente_id
  ) then
    raise exception using errcode = 'P0001', message = 'cliente_no_existe',
      detail = 'El cliente no existe.';
  end if;

  perform privado.validar_horario(p_negocio_id, p_inicio, v_duracion);

  v_notas := nullif(pg_catalog.btrim(p_notas), '');

  begin
    insert into public.citas (negocio_id, cliente_id, inicio, fin, notas)
      values (
        p_negocio_id, p_cliente_id, p_inicio,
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

-- ---------------------------------------------------------------------------
-- reprogramar_cita: mueve una cita programada a otra hora, con la misma duración.
-- ---------------------------------------------------------------------------
create function public.reprogramar_cita(
  p_negocio_id bigint,
  p_cita_id bigint,
  p_nuevo_inicio timestamptz
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_cita record;
  v_duracion interval;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  -- Se bloquea la cita para que nadie más la cambie mientras se revisa.
  select c.estado, c.inicio, c.fin into v_cita
    from public.citas c
    where c.id = p_cita_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cita_no_existe',
      detail = 'La cita no existe.';
  end if;
  if v_cita.estado <> 'programada' then
    raise exception using errcode = 'P0001', message = 'cita_no_programada',
      detail = 'Solo se pueden reprogramar citas programadas.';
  end if;

  v_duracion := v_cita.fin - v_cita.inicio;
  perform privado.validar_horario(
    p_negocio_id, p_nuevo_inicio,
    (pg_catalog.date_part('epoch', v_duracion) / 60)::integer,
    p_cita_id
  );

  begin
    update public.citas
      set inicio = p_nuevo_inicio, fin = p_nuevo_inicio + v_duracion
      where id = p_cita_id and negocio_id = p_negocio_id;
  exception when exclusion_violation then
    raise exception using errcode = 'P0001', message = 'hora_no_disponible',
      detail = 'Esa hora ya no está disponible.';
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- cancelar_cita: cancela una cita programada.
-- ---------------------------------------------------------------------------
create function public.cancelar_cita(
  p_negocio_id bigint,
  p_cita_id bigint
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_estado text;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  select c.estado into v_estado
    from public.citas c
    where c.id = p_cita_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cita_no_existe',
      detail = 'La cita no existe.';
  end if;
  if v_estado <> 'programada' then
    raise exception using errcode = 'P0001', message = 'cita_no_programada',
      detail = 'Solo se pueden cancelar citas programadas.';
  end if;

  update public.citas set estado = 'cancelada'
    where id = p_cita_id and negocio_id = p_negocio_id;
end;
$$;

-- Solo usuarios con sesión pueden llamarlas.
revoke execute on function public.crear_cita(bigint, bigint, bigint[], timestamptz, text, text[])
  from public, anon;
revoke execute on function public.reprogramar_cita(bigint, bigint, timestamptz)
  from public, anon;
revoke execute on function public.cancelar_cita(bigint, bigint)
  from public, anon;
grant execute on function public.crear_cita(bigint, bigint, bigint[], timestamptz, text, text[])
  to authenticated;
grant execute on function public.reprogramar_cita(bigint, bigint, timestamptz)
  to authenticated;
grant execute on function public.cancelar_cita(bigint, bigint)
  to authenticated;
