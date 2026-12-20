-- Fase 27c: limpieza diaria de las imágenes de las citas.
-- Un trabajo de pg_cron llama cada día a la Edge Function limpiar-adjuntos, que
-- borra con la API de Storage lo que diga adjuntos_por_borrar. Los archivos no
-- se pueden borrar desde SQL.
--
-- En Vault hay dos valores:
--   limpieza_token: lo crea esta migración, al azar. Prueba que quien llama a la
--                   función es esta base.
--   limpieza_url:   dirección de la función. Cambia en cada proyecto y se guarda
--                   aparte (programar_limpieza.ps1). Sin ella no se hace nada.

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron with schema pg_catalog;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'limpieza_token') then
    perform vault.create_secret(
      pg_catalog.encode(extensions.gen_random_bytes(32), 'hex'), 'limpieza_token');
  end if;
end;
$$;

create function public.token_limpieza_valido(p_token text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- Se comparan los hashes: el tiempo de la comparación no revela el token.
  select coalesce((
    select extensions.digest(p_token, 'sha256') = extensions.digest(s.decrypted_secret, 'sha256')
    from vault.decrypted_secrets s
    where s.name = 'limpieza_token'
  ), false);
$$;

-- Imágenes que ya se deben borrar, hasta p_limite:
--   * las de citas ya no programadas que terminaron hace más de 7 días (la
--     misma regla que la app en modo local);
--   * los archivos sin fila de hace más de un día (adjunto_id null). El día de
--     espera evita tocar una subida que va a la mitad.
create function public.adjuntos_por_borrar(p_limite integer)
returns table (adjunto_id bigint, ruta text)
language sql
stable
security definer
set search_path = ''
as $$
  (
    select a.id, pg_catalog.concat_ws('/', a.negocio_id, a.cita_id, a.archivo)
    from public.cita_adjuntos a
    join public.citas c on c.id = a.cita_id and c.negocio_id = a.negocio_id
    where c.estado <> 'programada'
      and c.fin < pg_catalog.now() - interval '7 days'
    union all
    select null::bigint, o.name
    from storage.objects o
    where o.bucket_id = 'adjuntos'
      and o.created_at < pg_catalog.now() - interval '1 day'
      and not exists (
        select 1 from public.cita_adjuntos a
        where pg_catalog.concat_ws('/', a.negocio_id, a.cita_id, a.archivo) = o.name
      )
  )
  limit greatest(p_limite, 0);
$$;

-- Quita las filas cuyos archivos ya se borraron. Vuelve a revisar la regla por
-- si la cita cambió mientras tanto.
create function public.borrar_filas_adjuntos(p_ids bigint[])
returns integer
language sql
security definer
set search_path = ''
as $$
  with borradas as (
    delete from public.cita_adjuntos a
    using public.citas c
    where a.id = any (p_ids)
      and c.id = a.cita_id and c.negocio_id = a.negocio_id
      and c.estado <> 'programada'
      and c.fin < pg_catalog.now() - interval '7 days'
    returning a.id
  )
  select pg_catalog.count(*)::integer from borradas;
$$;

-- Solo la Edge Function (service_role) puede usarlas.
revoke execute on function public.token_limpieza_valido(text) from public, anon, authenticated;
revoke execute on function public.adjuntos_por_borrar(integer) from public, anon, authenticated;
revoke execute on function public.borrar_filas_adjuntos(bigint[]) from public, anon, authenticated;
grant execute on function public.token_limpieza_valido(text) to service_role;
grant execute on function public.adjuntos_por_borrar(integer) to service_role;
grant execute on function public.borrar_filas_adjuntos(bigint[]) to service_role;

-- Llama a la función. Devuelve el id de la petición de pg_net, o null si falta
-- la dirección.
create function privado.lanzar_limpieza()
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_token text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'limpieza_url';
  select decrypted_secret into v_token from vault.decrypted_secrets where name = 'limpieza_token';
  if v_url is null or v_token is null then
    raise warning 'La limpieza de imágenes no está configurada en este proyecto';
    return null;
  end if;
  return net.http_post(
    url := v_url,
    body := '{}'::jsonb,
    headers := pg_catalog.jsonb_build_object(
      'Content-Type', 'application/json', 'x-limpieza-token', v_token),
    timeout_milliseconds := 60000
  );
end;
$$;
revoke execute on function privado.lanzar_limpieza() from public, anon, authenticated;

-- Todos los días a las 09:15 UTC (03:15 en el centro de México).
select cron.schedule('limpiar-adjuntos', '15 9 * * *', 'select privado.lanzar_limpieza()');
