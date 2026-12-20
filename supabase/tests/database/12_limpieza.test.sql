begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into public.negocios (id, nombre) overriding system value values (9601, 'Negocio A');
insert into public.clientes (id, negocio_id, nombre) overriding system value values (9901, 9601, 'Cliente A');
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9911, 9601, 9901, now() - interval '9 days', now() - interval '8 days', 'completada'),
  (9912, 9601, 9901, now() - interval '19 days', now() - interval '18 days', 'cancelada'),
  (9913, 9601, 9901, now() - interval '29 days', now() - interval '28 days', 'noAsistio'),
  (9914, 9601, 9901, now() - interval '39 days', now() - interval '38 days', 'programada'),
  (9915, 9601, 9901, now() - interval '7 days', now() - interval '6 days', 'completada');
insert into public.cita_adjuntos (id, negocio_id, cita_id, archivo) overriding system value values
  (9921, 9601, 9911, 'p96a.jpg'), (9922, 9601, 9912, 'p96b.jpg'), (9923, 9601, 9913, 'p96c.jpg'),
  (9924, 9601, 9914, 'p96d.jpg'), (9925, 9601, 9915, 'p96e.jpg');
insert into storage.objects (bucket_id, name, created_at) values
  ('adjuntos', '9601/9915/p96e.jpg', now() - interval '6 days'),
  ('adjuntos', '9601/9915/suelto_viejo.jpg', now() - interval '2 days'),
  ('adjuntos', '9601/9915/suelto_nuevo.jpg', now() - interval '1 hour'),
  ('logos', '9601/logo.png', now() - interval '90 days');

select is(
  (select array_agg(adjunto_id order by adjunto_id) from public.adjuntos_por_borrar(100000) where adjunto_id between 9921 and 9925),
  array[9921, 9922, 9923]::bigint[],
  'salen las de citas cerradas hace más de 7 días; no las programadas ni las recientes'
);
select is(
  (select ruta from public.adjuntos_por_borrar(100000) where adjunto_id = 9921),
  '9601/9911/p96a.jpg', 'la ruta es negocio/cita/archivo'
);
select is(
  (select array_agg(ruta) from public.adjuntos_por_borrar(100000) where adjunto_id is null and ruta like '9601/%'),
  array['9601/9915/suelto_viejo.jpg'],
  'sueltos: solo los de más de un día; nunca los que tienen fila ni los logos'
);
select is((select count(*) from public.adjuntos_por_borrar(2)), 2::bigint, 'respeta el límite');
select is((select count(*) from public.adjuntos_por_borrar(-1)), 0::bigint, 'un límite negativo no devuelve nada');

select is(public.borrar_filas_adjuntos(array[9921, 9924, 9925]), 1, 'solo borra las filas que cumplen la regla');
select is(
  (select array_agg(id order by id) from public.cita_adjuntos where negocio_id = 9601),
  array[9922, 9923, 9924, 9925]::bigint[], 'las demás filas siguen ahí'
);

select ok(not public.token_limpieza_valido('x'), 'un token falso no vale');
select ok(not public.token_limpieza_valido(null), 'un token nulo no vale');
select ok(
  public.token_limpieza_valido((select decrypted_secret from vault.decrypted_secrets where name = 'limpieza_token')),
  'el token guardado vale'
);

select ok(
  not exists (
    select 1
    from unnest(array['anon', 'authenticated']) r,
         unnest(array['public.token_limpieza_valido(text)', 'public.adjuntos_por_borrar(integer)',
                      'public.borrar_filas_adjuntos(bigint[])', 'privado.lanzar_limpieza()']) f
    where has_function_privilege(r, f, 'execute')
  ),
  'ni anon ni authenticated pueden usar las funciones de la limpieza'
);
select ok(has_function_privilege('service_role', 'public.adjuntos_por_borrar(integer)', 'execute')
  and has_function_privilege('service_role', 'public.borrar_filas_adjuntos(bigint[])', 'execute')
  and has_function_privilege('service_role', 'public.token_limpieza_valido(text)', 'execute'),
  'service_role sí puede');
select ok(not has_table_privilege('authenticated', 'vault.decrypted_secrets', 'select')
  and not has_table_privilege('anon', 'vault.decrypted_secrets', 'select'),
  'los usuarios no leen Vault');
select is(
  (select schedule || ' ' || command from cron.job where jobname = 'limpiar-adjuntos' and active),
  '15 9 * * * select privado.lanzar_limpieza()', 'el trabajo diario está programado'
);
delete from vault.secrets where name = 'limpieza_url';
select is(privado.lanzar_limpieza(), null, 'sin la dirección no se llama a nada');

select * from finish();
rollback;
