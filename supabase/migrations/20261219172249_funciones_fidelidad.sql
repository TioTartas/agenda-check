-- Fase 23b (parte 1): fidelidad y marcar el estado de una cita como funciones
-- de Postgres (RPC). Reemplazan lib/datos/fidelidad_repo.dart (contarVisitas),
-- otorgarPremiosPendientes de lib/datos/promociones_repo.dart y marcarEstado de
-- lib/datos/citas_repo.dart.
--
-- Todas son "security invoker": corren con los permisos de quien llama, así que
-- la seguridad por filas (RLS) también aplica dentro de ellas.
-- Los errores usan siempre el mismo formato:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.
--
-- Sobre las fechas: Drift guardaba segundos y Postgres guarda microsegundos.
-- Los premios y el inicio de un ciclo se calculan con el inicio y el fin de las
-- citas (que ya están guardados), nunca con la hora actual, así que la regla
-- no cambia. Solo reiniciar el contador y suscribir sin conservar visitas usan
-- la hora del servidor; ahí se recorta a segundos (ver promociones).

-- ---------------------------------------------------------------------------
-- Auxiliar (no se expone por la Data API): visitas que cuentan hoy para el ciclo
-- actual del cliente. Regla de Dart (_condicionVisita):
--  - la cita está completada;
--  - es del ciclo actual: fidelidad_desde es null o inicio >= fidelidad_desde;
--  - no es una cita donde se reclamó un premio (no suma visita).
-- ---------------------------------------------------------------------------
create function privado.contar_visitas(
  p_negocio_id bigint,
  p_cliente_id bigint
)
returns integer
language sql
stable
set search_path = ''
as $$
  select pg_catalog.count(t.id)::integer
    from public.clientes c
    join public.citas t
      on t.negocio_id = c.negocio_id and t.cliente_id = c.id
    where c.negocio_id = p_negocio_id
      and c.id = p_cliente_id
      and t.estado = 'completada'
      and (c.fidelidad_desde is null or t.inicio >= c.fidelidad_desde)
      and not exists (
        select 1 from public.premios p
        where p.negocio_id = t.negocio_id and p.cita_reclamo_id = t.id
      );
$$;

-- ---------------------------------------------------------------------------
-- Auxiliar (no se expone por la Data API): crea todos los premios pendientes
-- del cliente. Mientras las visitas del ciclo lleguen a la meta de su promoción
-- se crea un premio por cada grupo de "meta" visitas. Cada premio se gana en la
-- cita N-ésima (ganado_el = inicio de esa cita) y el ciclo reinicia al fin de
-- esa cita (fidelidad_desde = fin). Guarda en ciclo_desde_anterior el valor
-- anterior para poder deshacer. Devuelve los premios creados, en orden.
-- Bloquea al cliente para que dos dispositivos no cuenten doble.
-- ---------------------------------------------------------------------------
create function privado.otorgar_premios_pendientes(
  p_negocio_id bigint,
  p_cliente_id bigint
)
returns setof public.premios
language plpgsql
set search_path = ''
as $$
declare
  v_promocion_id bigint;
  v_desde timestamptz;
  v_meta integer;
  v_ganadora record;
  v_premio public.premios;
  v_creo boolean := false;
begin
  select c.promocion_id, c.fidelidad_desde into v_promocion_id, v_desde
    from public.clientes c
    where c.id = p_cliente_id and c.negocio_id = p_negocio_id
    for update;
  if not found or v_promocion_id is null then
    return;
  end if;

  select p.visitas_necesarias into v_meta
    from public.promociones p
    where p.id = v_promocion_id and p.negocio_id = p_negocio_id;
  if not found then
    return;
  end if;

  -- Sin visitas suficientes no hay nada que hacer.
  if privado.contar_visitas(p_negocio_id, p_cliente_id) < v_meta then
    return;
  end if;

  loop
    -- La cita N-ésima (por inicio) de las que cuentan en el ciclo actual.
    select t.id, t.inicio, t.fin into v_ganadora
      from public.citas t
      where t.negocio_id = p_negocio_id
        and t.cliente_id = p_cliente_id
        and t.estado = 'completada'
        and (v_desde is null or t.inicio >= v_desde)
        and not exists (
          select 1 from public.premios p
          where p.negocio_id = t.negocio_id and p.cita_reclamo_id = t.id
        )
      order by t.inicio, t.id
      offset v_meta - 1
      limit 1;
    exit when not found;

    insert into public.premios
      (negocio_id, cliente_id, promocion_id, ganado_el, cita_ganada_id,
       ciclo_desde_anterior)
      values (p_negocio_id, p_cliente_id, v_promocion_id, v_ganadora.inicio,
              v_ganadora.id, v_desde)
      returning * into v_premio;
    return next v_premio;

    v_desde := v_ganadora.fin;
    v_creo := true;
  end loop;

  if v_creo then
    update public.clientes set fidelidad_desde = v_desde
      where id = p_cliente_id and negocio_id = p_negocio_id;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- marcar_estado: marca una cita como completada o no asistió (también sirve
-- para corregir). Solo si la cita ya empezó y no está cancelada.
-- Devuelve el premio GANADO por esta acción (to_jsonb de la fila de premios) o
-- null. Con p_usar_premio la cita reclama el premio pendiente más antiguo del
-- cliente y no cuenta como visita.
-- Al pasar de completada a no asistió se deshace lo que la cita provocó: se
-- suelta el premio que reclamó y se borra el premio que ganó (el ciclo vuelve a
-- ciclo_desde_anterior).
-- ---------------------------------------------------------------------------
create function public.marcar_estado(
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

-- Solo usuarios con sesión pueden llamarlas.
revoke execute on function privado.contar_visitas(bigint, bigint)
  from public, anon;
revoke execute on function privado.otorgar_premios_pendientes(bigint, bigint)
  from public, anon;
revoke execute on function public.marcar_estado(bigint, bigint, text, boolean)
  from public, anon;
grant execute on function privado.contar_visitas(bigint, bigint)
  to authenticated;
grant execute on function privado.otorgar_premios_pendientes(bigint, bigint)
  to authenticated;
grant execute on function public.marcar_estado(bigint, bigint, text, boolean)
  to authenticated;
