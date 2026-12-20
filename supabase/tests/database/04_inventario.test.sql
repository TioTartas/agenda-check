begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

-- 11. Inventario: toda tabla de public tiene RLS y anon no tiene permisos.
select is(
  (select count(*) from pg_tables where schemaname = 'public' and not rowsecurity),
  0::bigint,
  'todas las tablas de public tienen RLS activado'
);
select is(
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  0::bigint,
  'pg_class confirma RLS en todas las tablas de public'
);
select is(
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace, aclexplode(c.relacl) a
    where n.nspname = 'public' and a.grantee = 'anon'::regrole),
  0::bigint,
  'anon no tiene privilegios de tabla en public (lista de permisos)'
);
select is(
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
      and has_table_privilege('anon', c.oid,
        'select, insert, update, delete, truncate, references, trigger')),
  0::bigint,
  'anon no tiene ningún privilegio sobre las tablas de public (has_table_privilege)'
);
select ok(
  not has_schema_privilege('anon', 'privado', 'usage'),
  'anon no puede usar el esquema privado'
);

-- service_role (Edge Function invitar-negocio): solo lo necesario.
select ok(
  has_table_privilege('service_role', 'public.negocios', 'select')
  and has_table_privilege('service_role', 'public.negocios', 'insert')
  and has_table_privilege('service_role', 'public.negocios', 'delete')
  and has_table_privilege('service_role', 'public.miembros', 'select')
  and has_table_privilege('service_role', 'public.miembros', 'insert')
  and has_table_privilege('service_role', 'public.miembros', 'delete'),
  'service_role puede leer, insertar y borrar en negocios y miembros'
);
select ok(
  not has_table_privilege('service_role', 'public.negocios', 'update, truncate')
  and not has_table_privilege('service_role', 'public.miembros', 'update, truncate'),
  'service_role no puede actualizar ni vaciar negocios y miembros'
);

-- Realtime (fases 25b y 26a): solo las 9 tablas del catálogo, citas y premios
-- avisan de sus cambios.
select is(
  (select array_agg(tablename::text order by tablename)
     from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public'),
  array['ajustes', 'bloqueos', 'cita_adjuntos', 'citas', 'clientes', 'horarios_base', 'negocios',
        'premios', 'promociones', 'servicios'],
  'la publicación supabase_realtime contiene exactamente las 10 tablas de catálogo, citas, imágenes y premios'
);

select * from finish();
rollback;
