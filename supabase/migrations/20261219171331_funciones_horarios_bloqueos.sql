-- Fase 23a (parte 2): horarios y bloqueos como funciones de Postgres (RPC).
-- Reemplazan lib/datos/horarios_repo.dart y las altas de lib/datos/bloqueos_repo.dart.
-- Mismo formato de error que las funciones de agenda:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.
-- Borrar un bloqueo o una serie no necesita función: es un delete normal que
-- permite la seguridad por filas (RLS).

-- ---------------------------------------------------------------------------
-- guardar_horarios: guarda los 7 días de la jornada, todos o ninguno.
-- p_horarios es un arreglo de 7 objetos, uno por día (1 = lunes ... 7 = domingo):
--   {"dia_semana": 1, "hora_inicio_minutos": 540, "hora_fin_minutos": 1080, "abierto": true}
-- Los minutos son desde medianoche (9:00 = 540). Si algo es inválido no se guarda nada.
-- ---------------------------------------------------------------------------
create function public.guardar_horarios(
  p_negocio_id bigint,
  p_horarios jsonb
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_item jsonb;
  v_dia integer;
  v_inicio integer;
  v_fin integer;
  v_abierto boolean;
  v_vistos integer[] := '{}';
  v_dias integer[] := '{}';
  v_inicios integer[] := '{}';
  v_fines integer[] := '{}';
  v_abiertos boolean[] := '{}';
  i integer;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  if p_horarios is null or pg_catalog.jsonb_typeof(p_horarios) <> 'array'
     or pg_catalog.jsonb_array_length(p_horarios) <> 7 then
    raise exception using errcode = 'P0001', message = 'horario_invalido',
      detail = 'Debes enviar el horario de los 7 días.';
  end if;

  -- Primero se valida todo; solo después se escribe.
  for v_item in select e.value from pg_catalog.jsonb_array_elements(p_horarios) as e loop
    if pg_catalog.jsonb_typeof(v_item) <> 'object'
       or pg_catalog.jsonb_typeof(v_item -> 'dia_semana') is distinct from 'number'
       or pg_catalog.jsonb_typeof(v_item -> 'hora_inicio_minutos') is distinct from 'number'
       or pg_catalog.jsonb_typeof(v_item -> 'hora_fin_minutos') is distinct from 'number'
       or pg_catalog.jsonb_typeof(v_item -> 'abierto') is distinct from 'boolean'
       or (v_item ->> 'dia_semana')::numeric <> pg_catalog.trunc((v_item ->> 'dia_semana')::numeric)
       or (v_item ->> 'hora_inicio_minutos')::numeric <> pg_catalog.trunc((v_item ->> 'hora_inicio_minutos')::numeric)
       or (v_item ->> 'hora_fin_minutos')::numeric <> pg_catalog.trunc((v_item ->> 'hora_fin_minutos')::numeric)
    then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'Cada día necesita dia_semana, hora_inicio_minutos y hora_fin_minutos (enteros) y abierto (verdadero o falso).';
    end if;

    v_dia := (v_item ->> 'dia_semana')::integer;
    v_inicio := (v_item ->> 'hora_inicio_minutos')::integer;
    v_fin := (v_item ->> 'hora_fin_minutos')::integer;
    v_abierto := (v_item ->> 'abierto')::boolean;

    if v_dia not between 1 and 7 then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'El día de la semana debe estar entre 1 (lunes) y 7 (domingo).';
    end if;
    if v_dia = any (v_vistos) then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'Un día de la semana no puede repetirse.';
    end if;
    if v_inicio not between 0 and 1440 or v_fin not between 0 and 1440 then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'Las horas deben estar entre 0 y 1440 minutos.';
    end if;
    if v_abierto and v_fin <= v_inicio then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'La hora de fin debe ser después de la de inicio';
    end if;

    v_vistos := v_vistos || v_dia;
    v_dias := v_dias || v_dia;
    v_inicios := v_inicios || v_inicio;
    v_fines := v_fines || v_fin;
    v_abiertos := v_abiertos || v_abierto;
  end loop;

  for i in 1 .. 7 loop
    insert into public.horarios_base
      (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos, abierto)
    values (p_negocio_id, v_dias[i], v_inicios[i], v_fines[i], v_abiertos[i])
    on conflict (negocio_id, dia_semana) do update
      set hora_inicio_minutos = excluded.hora_inicio_minutos,
          hora_fin_minutos = excluded.hora_fin_minutos,
          abierto = excluded.abierto;
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- crear_bloqueo: un bloqueo suelto (puede abarcar varios días). Con
-- p_todo_el_dia va de las 00:00 del día de p_inicio a las 00:00 del día
-- siguiente al de p_fin, y esas medianoches son en la zona horaria del negocio.
-- Devuelve el id del bloqueo.
-- ---------------------------------------------------------------------------
create function public.crear_bloqueo(
  p_negocio_id bigint,
  p_inicio timestamptz,
  p_fin timestamptz,
  p_todo_el_dia boolean default false,
  p_motivo text default null
)
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  v_zona text;
  v_inicio timestamptz := p_inicio;
  v_fin timestamptz := p_fin;
  v_motivo text;
  v_id bigint;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  if p_inicio is null or p_fin is null then
    raise exception using errcode = 'P0001', message = 'bloqueo_invalido',
      detail = 'Falta el inicio o el fin del bloqueo.';
  end if;

  if coalesce(p_todo_el_dia, false) then
    select n.zona_horaria into v_zona
      from public.negocios n where n.id = p_negocio_id;
    -- Medianoche local del día de inicio y medianoche local del día siguiente al de fin.
    v_inicio := ((p_inicio at time zone v_zona)::date)::timestamp at time zone v_zona;
    v_fin := (((p_fin at time zone v_zona)::date + 1)::timestamp) at time zone v_zona;
  end if;

  if v_fin <= v_inicio then
    raise exception using errcode = 'P0001', message = 'bloqueo_fin_invalido',
      detail = 'El fin debe ser después del inicio.';
  end if;

  v_motivo := nullif(pg_catalog.btrim(p_motivo), '');
  if pg_catalog.char_length(v_motivo) > 200 then
    raise exception using errcode = 'P0001', message = 'bloqueo_invalido',
      detail = 'El motivo no puede pasar de 200 caracteres.';
  end if;

  insert into public.bloqueos (negocio_id, inicio, fin, motivo, todo_el_dia)
    values (p_negocio_id, v_inicio, v_fin, v_motivo, coalesce(p_todo_el_dia, false))
    returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- crear_bloqueos_serie: un bloqueo por cada día entre p_desde y p_hasta (ambos
-- incluidos) cuyo día de la semana esté en p_dias_semana (1 = lunes ... 7 =
-- domingo), de p_inicio_minutos a p_fin_minutos (minutos desde medianoche, en
-- la zona del negocio). Todos comparten el mismo serie_id. Máximo 1 año.
-- Devuelve cuántos creó (0 si ningún día coincide; en ese caso no crea nada).
-- ---------------------------------------------------------------------------
create function public.crear_bloqueos_serie(
  p_negocio_id bigint,
  p_desde date,
  p_hasta date,
  p_dias_semana integer[],
  p_inicio_minutos integer,
  p_fin_minutos integer,
  p_motivo text default null
)
returns integer
language plpgsql
set search_path = ''
as $$
declare
  v_zona text;
  v_motivo text;
  v_serie text;
  v_total integer;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  if p_dias_semana is null or pg_catalog.cardinality(p_dias_semana) = 0 then
    raise exception using errcode = 'P0001', message = 'bloqueo_sin_dias',
      detail = 'Elige al menos un día de la semana.';
  end if;
  if p_inicio_minutos is null or p_fin_minutos is null
     or p_fin_minutos <= p_inicio_minutos then
    raise exception using errcode = 'P0001', message = 'bloqueo_hora_fin_invalida',
      detail = 'La hora de fin debe ser después de la de inicio.';
  end if;
  if p_inicio_minutos < 0 or p_fin_minutos > 1440 then
    raise exception using errcode = 'P0001', message = 'bloqueo_invalido',
      detail = 'Las horas deben estar entre 0 y 1440 minutos.';
  end if;
  if p_desde is null or p_hasta is null or p_hasta < p_desde then
    raise exception using errcode = 'P0001', message = 'bloqueo_fechas_invalidas',
      detail = 'La fecha "hasta" no puede ser antes de la inicial.';
  end if;
  if p_hasta > (p_desde + interval '1 year')::date then
    raise exception using errcode = 'P0001', message = 'bloqueo_serie_muy_larga',
      detail = 'La repetición no puede pasar de 1 año.';
  end if;

  v_motivo := nullif(pg_catalog.btrim(p_motivo), '');
  if pg_catalog.char_length(v_motivo) > 200 then
    raise exception using errcode = 'P0001', message = 'bloqueo_invalido',
      detail = 'El motivo no puede pasar de 200 caracteres.';
  end if;

  select n.zona_horaria into v_zona
    from public.negocios n where n.id = p_negocio_id;
  v_serie := gen_random_uuid()::text;

  -- Una sola sentencia: o se crean todos o ninguno. Las fechas se construyen
  -- como hora local del negocio, así el horario de verano no las mueve.
  insert into public.bloqueos (negocio_id, inicio, fin, motivo, serie_id)
  select p_negocio_id,
         (d.dia::timestamp + p_inicio_minutos * interval '1 minute') at time zone v_zona,
         (d.dia::timestamp + p_fin_minutos * interval '1 minute') at time zone v_zona,
         v_motivo,
         v_serie
    from pg_catalog.generate_series(p_desde::timestamp, p_hasta::timestamp, interval '1 day') as d(dia)
    where pg_catalog.date_part('isodow', d.dia)::integer = any (p_dias_semana);
  get diagnostics v_total = row_count;
  return v_total;
end;
$$;

revoke execute on function public.guardar_horarios(bigint, jsonb) from public, anon;
revoke execute on function public.crear_bloqueo(bigint, timestamptz, timestamptz, boolean, text)
  from public, anon;
revoke execute on function public.crear_bloqueos_serie(bigint, date, date, integer[], integer, integer, text)
  from public, anon;
grant execute on function public.guardar_horarios(bigint, jsonb) to authenticated;
grant execute on function public.crear_bloqueo(bigint, timestamptz, timestamptz, boolean, text)
  to authenticated;
grant execute on function public.crear_bloqueos_serie(bigint, date, date, integer[], integer, integer, text)
  to authenticated;
