begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

-- Negocio 9501 (usuario A, cita 9811) y 9502 (usuario B, cita 9861).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9501, 'Negocio A'), (9502, 'Negocio B');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9501, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9502, 'dueno');
insert into public.clientes (id, negocio_id, nombre) overriding system value values
  (9801, 9501, 'Cliente A'), (9807, 9502, 'Cliente B');
insert into public.citas (id, negocio_id, cliente_id, inicio, fin) overriding system value values
  (9811, 9501, 9801, now(), now() + interval '1 hour'),
  (9861, 9502, 9807, now(), now() + interval '1 hour');
insert into storage.objects (bucket_id, name) values
  ('adjuntos', '9502/9861/b.jpg'), ('logos', '9502/logo.png');

select is((select count(*)::int from storage.buckets where id in ('adjuntos', 'logos') and not public), 2, 'los dos buckets existen y son privados');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

select lives_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/9811/a.jpg')$$, 'A sube una imagen a su cita');
select lives_ok($$insert into storage.objects (bucket_id, name) values ('logos', '9501/logo.png')$$, 'A sube su logo');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9502/9861/x.jpg')$$, '42501', null, 'A no sube a la carpeta de B');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/9861/x.jpg')$$, '42501', null, 'A no usa una cita de B en su carpeta');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/x.jpg')$$, '42501', null, 'la ruta necesita la cita');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', 'abc/9811/x.jpg')$$, '42501', null, 'un negocio que no es número se rechaza');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/9811/../x.jpg')$$, '42501', null, 'no se aceptan rutas con ..');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/9811/x.html')$$, '42501', null, 'solo extensiones de imagen');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('logos', '9502/logo.png')$$, '42501', null, 'A no sube el logo de B');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('logos', '9501/otro.png')$$, '42501', null, 'el logo tiene un solo nombre');
select is((select count(*)::int from storage.objects where name like '9501/%'), 2, 'A ve sus dos archivos');
select is((select count(*)::int from storage.objects where name like '9502/%'), 0, 'A no ve los archivos de B');
select results_eq($$with u as (update storage.objects set metadata = '{}' where name like '950%' returning name) select name from u$$, $$values ('9501/logo.png'::text)$$, 'A solo reemplaza su logo, no sus imágenes ni lo de B');
select throws_ok($$update storage.objects set name = '9502/logo.png' where name = '9501/logo.png'$$, '42501', null, 'A no mueve su logo a la carpeta de B');
-- Storage impide borrar por SQL salvo con este ajuste, que su API activa.
select set_config('storage.allow_delete_query', 'true', true);
select results_eq($$with d as (delete from storage.objects where name like '950%' returning name) select name from d order by name$$, $$values ('9501/9811/a.jpg'::text), ('9501/logo.png'::text)$$, 'A borra lo suyo y nada de B');

reset role;
select is((select count(*)::int from storage.objects where name like '9502/%'), 2, 'los archivos de B siguen ahí');

set local role anon;
select is((select count(*)::int from storage.objects where name like '950%'), 0, 'anon no ve archivos');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('adjuntos', '9501/9811/z.jpg')$$, '42501', null, 'anon no sube archivos');

select * from finish();
rollback;
