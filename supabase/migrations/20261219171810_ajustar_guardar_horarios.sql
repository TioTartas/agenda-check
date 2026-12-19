-- Ajuste de guardar_horarios: primero se revisa el tipo de cada campo y despues
-- que los numeros sean enteros, en pasos separados (el orden de evaluacion dentro
-- de un solo OR no esta garantizado en Postgres).

create or replace function public.guardar_horarios(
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
    then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'Cada día necesita dia_semana, hora_inicio_minutos y hora_fin_minutos (enteros) y abierto (verdadero o falso).';
    end if;
    -- Ya se sabe que son números: deben ser enteros y de tamaño razonable.
    if (v_item ->> 'dia_semana')::numeric <> pg_catalog.trunc((v_item ->> 'dia_semana')::numeric)
       or (v_item ->> 'hora_inicio_minutos')::numeric <> pg_catalog.trunc((v_item ->> 'hora_inicio_minutos')::numeric)
       or (v_item ->> 'hora_fin_minutos')::numeric <> pg_catalog.trunc((v_item ->> 'hora_fin_minutos')::numeric)
       or pg_catalog.abs((v_item ->> 'dia_semana')::numeric) > 100000
       or pg_catalog.abs((v_item ->> 'hora_inicio_minutos')::numeric) > 100000
       or pg_catalog.abs((v_item ->> 'hora_fin_minutos')::numeric) > 100000
    then
      raise exception using errcode = 'P0001', message = 'horario_invalido',
        detail = 'El día y las horas deben ser números enteros.';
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
