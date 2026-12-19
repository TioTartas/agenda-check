begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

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

select * from finish();
rollback;
