-- Fase 27b-1: avisos en vivo (Realtime) de las imágenes de las citas.
-- Igual que en citas (20261219220000): el aviso es solo una señal y la app
-- vuelve a leer. Los borrados solo llevan la llave primaria.

do $$
begin
  -- Portabilidad: en un Postgres sin Supabase la publicación no existe.
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'cita_adjuntos'
  ) then
    alter publication supabase_realtime add table public.cita_adjuntos;
  end if;
end;
$$;
