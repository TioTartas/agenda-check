begin;
create extension if not exists pgtap with schema extensions;
select plan(29);

-- Preparación: dos usuarios, dos negocios (A = 9001, B = 9002) y datos de ejemplo.
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9001, 'dueno'), ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno');
insert into public.promociones (id, negocio_id, nombre, visitas_necesarias, tipo_premio)
  overriding system value values
  (9101, 9001, 'Promo A', 5, 'servicioGratis'), (9102, 9002, 'Promo B', 5, 'servicioGratis');
insert into public.clientes (id, negocio_id, nombre) overriding system value values
  (9201, 9001, 'Cliente A'), (9202, 9002, 'Cliente B');
insert into public.servicios (id, negocio_id, nombre, duracion_minutos, precio)
  overriding system value values
  (9301, 9001, 'Servicio A', 60, 100), (9302, 9002, 'Servicio B', 60, 100);
insert into public.citas (id, negocio_id, cliente_id, inicio, fin) overriding system value values
  (9401, 9001, 9201, '2030-01-01 10:00+00', '2030-01-01 11:00+00'),
  (9402, 9002, 9202, '2030-01-01 10:00+00', '2030-01-01 11:00+00'),
  (9403, 9001, 9201, '2030-02-01 10:00+00', '2030-02-01 11:00+00');
insert into public.cita_servicios (id, negocio_id, cita_id, servicio_id, orden, duracion_minutos)
  overriding system value values
  (9501, 9001, 9401, 9301, 0, 60), (9502, 9002, 9402, 9302, 0, 60);
insert into public.cita_adjuntos (id, negocio_id, cita_id, archivo) overriding system value values
  (9601, 9001, 9401, 'a.jpg'), (9602, 9002, 9402, 'b.jpg');
insert into public.bloqueos (id, negocio_id, inicio, fin) overriding system value values
  (9701, 9001, '2030-03-01 10:00+00', '2030-03-01 11:00+00'),
  (9702, 9002, '2030-03-01 10:00+00', '2030-03-01 11:00+00');
insert into public.horarios_base (id, negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  overriding system value values
  (9801, 9001, 1, 540, 1080), (9802, 9002, 1, 540, 1080);
insert into public.ajustes (negocio_id, clave, valor) values
  (9001, 'modo', 'claro'), (9002, 'modo', 'oscuro');
insert into public.premios (id, negocio_id, cliente_id, promocion_id, ganado_el, cita_ganada_id)
  overriding system value values
  (9901, 9001, 9201, 9101, '2030-01-02 00:00+00', 9401),
  (9902, 9002, 9202, 9102, '2030-01-02 00:00+00', 9402);

-- 5. Sin sesión (rol anon): no puede leer ni escribir (12 + 3).
set local role anon;
select throws_ok($$select count(*) from public.negocios$$, '42501', null, 'negocios: anon no puede leer');
select throws_ok($$select count(*) from public.miembros$$, '42501', null, 'miembros: anon no puede leer');
select throws_ok($$select count(*) from public.promociones$$, '42501', null, 'promociones: anon no puede leer');
select throws_ok($$select count(*) from public.clientes$$, '42501', null, 'clientes: anon no puede leer');
select throws_ok($$select count(*) from public.servicios$$, '42501', null, 'servicios: anon no puede leer');
select throws_ok($$select count(*) from public.citas$$, '42501', null, 'citas: anon no puede leer');
select throws_ok($$select count(*) from public.premios$$, '42501', null, 'premios: anon no puede leer');
select throws_ok($$select count(*) from public.cita_servicios$$, '42501', null, 'cita_servicios: anon no puede leer');
select throws_ok($$select count(*) from public.cita_adjuntos$$, '42501', null, 'cita_adjuntos: anon no puede leer');
select throws_ok($$select count(*) from public.horarios_base$$, '42501', null, 'horarios_base: anon no puede leer');
select throws_ok($$select count(*) from public.bloqueos$$, '42501', null, 'bloqueos: anon no puede leer');
select throws_ok($$select count(*) from public.ajustes$$, '42501', null, 'ajustes: anon no puede leer');
select throws_ok($$insert into public.clientes (negocio_id, nombre) values (9001, 'X')$$, '42501', null, 'clientes: anon no puede insertar');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-05-01 10:00+00', '2031-05-01 11:00+00')$$, '42501', null, 'citas: anon no puede insertar');
select throws_ok($$insert into public.negocios (nombre) values ('X')$$, '42501', null, 'negocios: anon no puede insertar');
reset role;

-- 10. Como A, insertar con normalidad funciona (permisos y secuencias bien) (10).
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);
select lives_ok($$insert into public.promociones (negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje) values (9001, 'Nueva', 4, 'descuento', 10)$$, 'promociones: insertar funciona');
select lives_ok($$insert into public.clientes (negocio_id, nombre, telefono, cumpleanos, promocion_id) values (9001, 'Nuevo', '555', '1990-05-05', 9101)$$, 'clientes: insertar funciona');
select lives_ok($$insert into public.servicios (negocio_id, nombre, duracion_minutos, precio) values (9001, 'Nuevo', 45, 99.50)$$, 'servicios: insertar funciona');
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-05-01 10:00+00', '2031-05-01 11:00+00')$$, 'citas: insertar funciona');
select lives_ok($$insert into public.premios (negocio_id, cliente_id, promocion_id, ganado_el) values (9001, 9201, 9101, now())$$, 'premios: insertar funciona');
select lives_ok($$insert into public.cita_servicios (negocio_id, cita_id, servicio_id, orden, duracion_minutos) values (9001, 9403, 9301, 0, 30)$$, 'cita_servicios: insertar funciona');
select lives_ok($$insert into public.cita_adjuntos (negocio_id, cita_id, archivo) values (9001, 9403, 'nueva.jpg')$$, 'cita_adjuntos: insertar funciona');
select lives_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos) values (9001, 2, 540, 1080)$$, 'horarios_base: insertar funciona');
select lives_ok($$insert into public.bloqueos (negocio_id, inicio, fin, motivo, serie_id) values (9001, '2031-05-01 10:00+00', '2031-05-01 11:00+00', 'Comida', '123456')$$, 'bloqueos: insertar funciona');
select lives_ok($$insert into public.ajustes (negocio_id, clave, valor) values (9001, 'color_principal', '#FF00AA')$$, 'ajustes: insertar funciona');
-- El dueño puede renombrar su negocio; el cambio de zona horaria se valida.
select lives_ok($$update public.negocios set nombre = 'Renombrado' where id = 9001$$, 'negocios: el dueño puede actualizar');
select throws_ok($$update public.negocios set zona_horaria = 'No/Existe' where id = 9001$$, null, null, 'negocios: zona horaria inválida falla');
select throws_ok($$update public.negocios set creado_en = now() where id = 9001$$, '42501', null, 'negocios: no se puede cambiar creado_en');
select throws_ok($$update public.negocios set id = 9500 where id = 9001$$, null, null, 'negocios: no se puede cambiar id');
reset role;
select * from finish();
rollback;
