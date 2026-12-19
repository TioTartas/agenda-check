-- Fase 26a: avisos en vivo (Realtime) de citas y premios.
-- Igual que en el catálogo (20261219200000): la seguridad por filas (RLS)
-- filtra los avisos de alta y de cambio, y los de borrado solo llevan la llave
-- primaria, así que el aviso es una señal: la app vuelve a leer y no usa el
-- contenido del evento.
-- No se agrega cita_servicios: sus filas solo se crean en la misma transacción
-- que la cita, así que el aviso de citas basta.

do $$
declare
  v_tabla text;
begin
  -- Portabilidad: en un Postgres sin Supabase la publicación no existe.
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  foreach v_tabla in array array['citas', 'premios'] loop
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
