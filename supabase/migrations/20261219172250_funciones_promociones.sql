-- Fase 23b (parte 2): promociones, suscripciones y premios como funciones de
-- Postgres (RPC). Reemplazan las operaciones de lib/datos/promociones_repo.dart
-- y reiniciarContador de lib/datos/fidelidad_repo.dart.
-- Mismo formato de error que las demás funciones:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.
--
-- Estas operaciones de Dart quedan como un update normal desde la app (un solo
-- cambio, sin más reglas; la seguridad por filas protege el negocio):
--   quitarPromocion: update promociones set activa = false where id = ...
--   desuscribir:     update clientes set promocion_id = null where id = ...
--
-- Fechas: Drift guardaba segundos y Postgres microsegundos. Al reiniciar el
-- contador o suscribir sin conservar visitas, fidelidad_desde es la hora del
-- servidor recortada a segundos (como la guardaba Drift): una cita que empezó en
-- ese mismo segundo sigue contando, igual que antes.

-- ---------------------------------------------------------------------------
-- Auxiliar (no se expone por la Data API): valida los datos de una promoción y
-- devuelve el porcentaje a guardar (null si es servicio gratis).
-- ---------------------------------------------------------------------------
create function privado.validar_promocion(
  p_nombre text,
  p_visitas_necesarias integer,
  p_tipo_premio text,
  p_descuento_porcentaje integer
)
returns integer
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_nombre is null or pg_catalog.btrim(p_nombre) = '' then
    raise exception using errcode = 'P0001', message = 'nombre_vacio',
      detail = 'El nombre de la promoción no puede estar vacío.';
  end if;
  if p_visitas_necesarias is null or p_visitas_necesarias < 1 then
    raise exception using errcode = 'P0001', message = 'visitas_invalidas',
      detail = 'Las visitas necesarias deben ser al menos 1.';
  end if;
  if p_tipo_premio is null or p_tipo_premio not in ('servicioGratis', 'descuento') then
    raise exception using errcode = 'P0001', message = 'tipo_premio_invalido',
      detail = 'El tipo de premio no es válido.';
  end if;
  if p_tipo_premio = 'servicioGratis' then
    return null;
  end if;
  if p_descuento_porcentaje is null
     or p_descuento_porcentaje < 1 or p_descuento_porcentaje > 100 then
    raise exception using errcode = 'P0001', message = 'descuento_invalido',
      detail = 'El descuento debe estar entre 1% y 100%.';
  end if;
  return p_descuento_porcentaje;
end;
$$;

-- ---------------------------------------------------------------------------
-- crear_promocion: crea una promoción activa. Devuelve el id.
-- p_tipo_premio: 'servicioGratis' o 'descuento' (con porcentaje de 1 a 100).
-- ---------------------------------------------------------------------------
create function public.crear_promocion(
  p_negocio_id bigint,
  p_nombre text,
  p_visitas_necesarias integer,
  p_tipo_premio text,
  p_descuento_porcentaje integer default null
)
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  v_pct integer;
  v_id bigint;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  v_pct := privado.validar_promocion(
    p_nombre, p_visitas_necesarias, p_tipo_premio, p_descuento_porcentaje);

  insert into public.promociones
    (negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje)
    values (p_negocio_id, pg_catalog.btrim(p_nombre), p_visitas_necesarias,
            p_tipo_premio, v_pct)
    returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- editar_promocion: edita una promoción; aplica a todos sus clientes. Con una
-- meta menor, algunos clientes pueden haber ganado ya el premio: se les otorga.
-- ---------------------------------------------------------------------------
create function public.editar_promocion(
  p_negocio_id bigint,
  p_promocion_id bigint,
  p_nombre text,
  p_visitas_necesarias integer,
  p_tipo_premio text,
  p_descuento_porcentaje integer default null
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_pct integer;
  v_cliente_id bigint;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  v_pct := privado.validar_promocion(
    p_nombre, p_visitas_necesarias, p_tipo_premio, p_descuento_porcentaje);

  update public.promociones
    set nombre = pg_catalog.btrim(p_nombre),
        visitas_necesarias = p_visitas_necesarias,
        tipo_premio = p_tipo_premio,
        descuento_porcentaje = v_pct
    where id = p_promocion_id and negocio_id = p_negocio_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'promocion_no_existe',
      detail = 'La promoción no existe.';
  end if;

  -- En orden de id para que dos ediciones a la vez no se traben entre sí.
  for v_cliente_id in
    select c.id from public.clientes c
      where c.negocio_id = p_negocio_id and c.promocion_id = p_promocion_id
      order by c.id
  loop
    perform privado.otorgar_premios_pendientes(p_negocio_id, v_cliente_id);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- suscribir_cliente: suscribe al cliente a una promoción activa (cambia la
-- anterior si había). Sin conservar visitas el contador empieza de cero ahora;
-- conservándolas se mantiene el ciclo y se otorgan los premios que ya tenga.
-- ---------------------------------------------------------------------------
create function public.suscribir_cliente(
  p_negocio_id bigint,
  p_cliente_id bigint,
  p_promocion_id bigint,
  p_conservar_visitas boolean
)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_activa boolean;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  perform 1 from public.clientes c
    where c.id = p_cliente_id and c.negocio_id = p_negocio_id
    for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'cliente_no_existe',
      detail = 'El cliente no existe.';
  end if;

  select p.activa into v_activa
    from public.promociones p
    where p.id = p_promocion_id and p.negocio_id = p_negocio_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'promocion_no_existe',
      detail = 'La promoción no existe.';
  end if;
  if not v_activa then
    raise exception using errcode = 'P0001', message = 'promocion_inactiva',
      detail = 'La promoción ya no está activa.';
  end if;

  if coalesce(p_conservar_visitas, false) then
    update public.clientes set promocion_id = p_promocion_id
      where id = p_cliente_id and negocio_id = p_negocio_id;
    perform privado.otorgar_premios_pendientes(p_negocio_id, p_cliente_id);
  else
    update public.clientes
      set promocion_id = p_promocion_id,
          fidelidad_desde = pg_catalog.date_trunc('second', pg_catalog.now())
      where id = p_cliente_id and negocio_id = p_negocio_id;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- reclamar_premio: reclama un premio pendiente en una cita completada del mismo
-- cliente. La cita no puede haber reclamado ni ganado otro premio.
-- ---------------------------------------------------------------------------
create function public.reclamar_premio(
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
  if v_cita.cliente_id <> v_premio.cliente_id then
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

-- ---------------------------------------------------------------------------
-- reiniciar_fidelidad: reinicia el contador de visitas de un cliente (el
-- historial se conserva). Usa la hora del servidor, recortada a segundos.
-- ---------------------------------------------------------------------------
create function public.reiniciar_fidelidad(
  p_negocio_id bigint,
  p_cliente_id bigint
)
returns void
language plpgsql
set search_path = ''
as $$
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  update public.clientes
    set fidelidad_desde = pg_catalog.date_trunc('second', pg_catalog.now())
    where id = p_cliente_id and negocio_id = p_negocio_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'cliente_no_existe',
      detail = 'El cliente no existe.';
  end if;
end;
$$;

-- Solo usuarios con sesión pueden llamarlas.
revoke execute on function privado.validar_promocion(text, integer, text, integer)
  from public, anon;
revoke execute on function public.crear_promocion(bigint, text, integer, text, integer)
  from public, anon;
revoke execute on function public.editar_promocion(bigint, bigint, text, integer, text, integer)
  from public, anon;
revoke execute on function public.suscribir_cliente(bigint, bigint, bigint, boolean)
  from public, anon;
revoke execute on function public.reclamar_premio(bigint, bigint, bigint)
  from public, anon;
revoke execute on function public.reiniciar_fidelidad(bigint, bigint)
  from public, anon;
grant execute on function privado.validar_promocion(text, integer, text, integer)
  to authenticated;
grant execute on function public.crear_promocion(bigint, text, integer, text, integer)
  to authenticated;
grant execute on function public.editar_promocion(bigint, bigint, text, integer, text, integer)
  to authenticated;
grant execute on function public.suscribir_cliente(bigint, bigint, bigint, boolean)
  to authenticated;
grant execute on function public.reclamar_premio(bigint, bigint, bigint)
  to authenticated;
grant execute on function public.reiniciar_fidelidad(bigint, bigint)
  to authenticated;
