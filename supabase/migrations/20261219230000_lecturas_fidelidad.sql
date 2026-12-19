-- Fase 26b: lecturas de fidelidad como funciones de Postgres (RPC). Reemplazan
-- verVisitasPorCliente y calcularFidelidad de lib/datos/fidelidad_repo.dart.
--
-- Son "security invoker" y "stable": corren con los permisos de quien llama (la
-- seguridad por filas, RLS, también aplica) y no escriben nada.
-- Devuelven jsonb a propósito: PostgREST corta las listas de filas en 1000 y
-- aquí la app necesita el resultado completo (un renglón por cliente).
-- Los errores usan el mismo formato de siempre:
--   errcode 'P0001', message = código en snake_case, detail = texto en español.

-- ---------------------------------------------------------------------------
-- visitas_por_cliente: arreglo de {cliente_id, visitas, meta}. Aparecen los
-- clientes con visitas > 0 o con promoción; meta es null sin promoción. La
-- regla de visita es la de privado.contar_visitas (completada, del ciclo actual
-- y que no sea una cita de reclamo), pero calculada por conjuntos: una sola
-- agregación de citas por cliente, sin llamar a la función por cada cliente. Las
-- citas de reclamo van en una lista materializada para que bajo RLS no se
-- evalúe una subconsulta por cada cita. Sin datos devuelve '[]'.
-- ---------------------------------------------------------------------------
create function public.visitas_por_cliente(p_negocio_id bigint)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  return coalesce((
    with reclamo as materialized (
      select p.cita_reclamo_id
        from public.premios p
        where p.negocio_id = p_negocio_id and p.cita_reclamo_id is not null
    ),
    visitas as (
      select t.cliente_id, pg_catalog.count(*) as n
        from public.clientes c
        join public.citas t
          on t.negocio_id = c.negocio_id and t.cliente_id = c.id
        where c.negocio_id = p_negocio_id
          and t.estado = 'completada'
          and (c.fidelidad_desde is null or t.inicio >= c.fidelidad_desde)
          and t.id not in (select r.cita_reclamo_id from reclamo r)
        group by t.cliente_id
    )
    select pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'cliente_id', c.id,
               'visitas', coalesce(v.n, 0),
               'meta', pr.visitas_necesarias)
             order by c.id)
      from public.clientes c
      left join public.promociones pr
        on pr.negocio_id = c.negocio_id and pr.id = c.promocion_id
      left join visitas v on v.cliente_id = c.id
      where c.negocio_id = p_negocio_id
        and (coalesce(v.n, 0) > 0 or pr.id is not null)
  ), '[]'::jsonb);
end;
$$;

-- ---------------------------------------------------------------------------
-- resumen_fidelidad: {visitas, ultima_visita, contando_desde, favoritos,
-- promocion, premios_pendientes}. Las visitas son las del ciclo actual; la
-- última visita y los favoritos salen de todo el historial completado (incluye
-- citas de reclamo). Cada servicio de una cita cuenta. Favoritos: hasta 3, por
-- veces (más primero), nombre (collate "C", como compareTo de Dart) e id.
-- Un cliente que no existe da ceros, nulos y listas vacías, sin error.
-- ---------------------------------------------------------------------------
create function public.resumen_fidelidad(
  p_negocio_id bigint,
  p_cliente_id bigint
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_desde timestamptz;
  v_promocion_id bigint;
  v_visitas integer;
  v_ultima timestamptz;
  v_favoritos jsonb;
  v_promocion jsonb;
  v_pendientes integer;
begin
  if not privado.es_miembro(p_negocio_id) then
    raise exception using errcode = 'P0001', message = 'sin_acceso',
      detail = 'No tienes acceso a este negocio.';
  end if;

  select c.fidelidad_desde, c.promocion_id into v_desde, v_promocion_id
    from public.clientes c
    where c.id = p_cliente_id and c.negocio_id = p_negocio_id;

  v_visitas := privado.contar_visitas(p_negocio_id, p_cliente_id);

  select pg_catalog.max(t.inicio) into v_ultima
    from public.citas t
    where t.negocio_id = p_negocio_id
      and t.cliente_id = p_cliente_id
      and t.estado = 'completada';

  select coalesce(pg_catalog.jsonb_agg(
           pg_catalog.jsonb_build_object(
             'servicio', pg_catalog.to_jsonb(x.servicio),
             'veces', x.veces)
           order by x.veces desc, x.nombre collate "C", x.servicio_id), '[]'::jsonb)
    into v_favoritos
    from (
      select s as servicio, s.nombre, s.id as servicio_id, f.veces
        from (
          select cs.servicio_id, pg_catalog.count(*) as veces
            from public.citas t
            join public.cita_servicios cs
              on cs.negocio_id = t.negocio_id and cs.cita_id = t.id
            where t.negocio_id = p_negocio_id
              and t.cliente_id = p_cliente_id
              and t.estado = 'completada'
            group by cs.servicio_id
        ) f
        join public.servicios s
          on s.negocio_id = p_negocio_id and s.id = f.servicio_id
        order by f.veces desc, s.nombre collate "C", s.id
        limit 3
    ) x;

  select pg_catalog.to_jsonb(p) into v_promocion
    from public.promociones p
    where p.negocio_id = p_negocio_id and p.id = v_promocion_id;

  select pg_catalog.count(*)::integer into v_pendientes
    from public.premios p
    where p.negocio_id = p_negocio_id
      and p.cliente_id = p_cliente_id
      and p.reclamado_el is null;

  return pg_catalog.jsonb_build_object(
    'visitas', v_visitas,
    'ultima_visita', v_ultima,
    'contando_desde', v_desde,
    'favoritos', v_favoritos,
    'promocion', v_promocion,
    'premios_pendientes', v_pendientes);
end;
$$;

-- Solo usuarios con sesión pueden llamarlas.
revoke execute on function public.visitas_por_cliente(bigint)
  from public, anon;
revoke execute on function public.resumen_fidelidad(bigint, bigint)
  from public, anon;
grant execute on function public.visitas_por_cliente(bigint)
  to authenticated;
grant execute on function public.resumen_fidelidad(bigint, bigint)
  to authenticated;
