-- Fase 25b: avisos en vivo (Realtime) de las tablas del catálogo.
-- La seguridad por filas (RLS) filtra los avisos de alta y de cambio: cada
-- usuario solo recibe los de sus negocios. Los avisos de borrado NO se pueden
-- filtrar (llevan solo la llave primaria), así que el aviso es solo una señal:
-- la app vuelve a leer la tabla y no usa el contenido del evento.

do $$
declare
  v_tabla text;
begin
  -- Portabilidad: en un Postgres sin Supabase la publicación no existe.
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  foreach v_tabla in array array[
    'negocios', 'clientes', 'servicios', 'horarios_base',
    'bloqueos', 'promociones', 'ajustes'
  ] loop
    -- Idempotente por tabla: si ya está en la publicación no se vuelve a agregar.
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = v_tabla
    ) then
      execute format('alter publication supabase_realtime add table public.%I', v_tabla);
    end if;
  end loop;
end;
$$;
