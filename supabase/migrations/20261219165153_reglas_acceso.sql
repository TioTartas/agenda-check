-- Reglas de acceso: quién ve y modifica qué (RLS y permisos).

-- Único lugar del SQL que usa auth.uid(): si algún día cambia el proveedor de
-- autenticación, solo se cambia esta función.
create function privado.usuario_actual()
returns uuid
language sql
stable
set search_path = ''
as $$
  select auth.uid();
$$;

-- ¿El usuario actual pertenece al negocio?
-- security definer: así consultar miembros no vuelve a disparar su propia RLS.
create function privado.es_miembro(p_negocio_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.miembros m
    where m.negocio_id = p_negocio_id
      and m.usuario_id = (select privado.usuario_actual())
  );
$$;

-- ¿El usuario actual es dueño del negocio?
create function privado.es_dueno(p_negocio_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.miembros m
    where m.negocio_id = p_negocio_id
      and m.usuario_id = (select privado.usuario_actual())
      and m.rol = 'dueno'
  );
$$;

revoke execute on function privado.usuario_actual() from public, anon;
revoke execute on function privado.es_miembro(bigint) from public, anon;
revoke execute on function privado.es_dueno(bigint) from public, anon;
grant execute on function privado.usuario_actual() to authenticated;
grant execute on function privado.es_miembro(bigint) to authenticated;
grant execute on function privado.es_dueno(bigint) to authenticated;

-- RLS activado en todas las tablas.
alter table public.negocios enable row level security;
alter table public.miembros enable row level security;
alter table public.promociones enable row level security;
alter table public.clientes enable row level security;
alter table public.servicios enable row level security;
alter table public.citas enable row level security;
alter table public.premios enable row level security;
alter table public.cita_servicios enable row level security;
alter table public.cita_adjuntos enable row level security;
alter table public.horarios_base enable row level security;
alter table public.bloqueos enable row level security;
alter table public.ajustes enable row level security;

-- Permisos de tabla: anon no tiene ninguno.
revoke all on all tables in schema public from anon;
revoke all on all tables in schema public from authenticated;
grant select, update on public.negocios to authenticated;
grant select on public.miembros to authenticated;
grant select, insert, update, delete on
  public.promociones, public.clientes, public.servicios, public.citas,
  public.premios, public.cita_servicios, public.cita_adjuntos,
  public.horarios_base, public.bloqueos, public.ajustes
  to authenticated;
-- Las columnas identity necesitan la secuencia para insertar.
grant usage on all sequences in schema public to authenticated;

-- negocios: ve sus negocios; solo el dueño los modifica.
create policy negocios_select on public.negocios
  for select to authenticated
  using ((select privado.es_miembro(id)));
create policy negocios_update on public.negocios
  for update to authenticated
  using ((select privado.es_dueno(id)))
  with check ((select privado.es_dueno(id)));

-- miembros: solo lectura de los miembros de sus negocios.
create policy miembros_select on public.miembros
  for select to authenticated
  using ((select privado.es_miembro(negocio_id)));

-- Tablas de datos: un miembro del negocio puede todo sobre sus filas.
do $$
declare
  t text;
begin
  foreach t in array array[
    'promociones', 'clientes', 'servicios', 'citas', 'premios',
    'cita_servicios', 'cita_adjuntos', 'horarios_base', 'bloqueos', 'ajustes'
  ] loop
    execute format(
      'create policy %I on public.%I for select to authenticated
         using ((select privado.es_miembro(negocio_id)))',
      t || '_select', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated
         with check ((select privado.es_miembro(negocio_id)))',
      t || '_insert', t);
    execute format(
      'create policy %I on public.%I for update to authenticated
         using ((select privado.es_miembro(negocio_id)))
         with check ((select privado.es_miembro(negocio_id)))',
      t || '_update', t);
    execute format(
      'create policy %I on public.%I for delete to authenticated
         using ((select privado.es_miembro(negocio_id)))',
      t || '_delete', t);
  end loop;
end;
$$;
