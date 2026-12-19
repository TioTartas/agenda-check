begin;
create extension if not exists pgtap with schema extensions;
select plan(69);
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


-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. Aislamiento: solo se ven filas del negocio A (12 tablas x 2 = 24).
select is((select count(*) from public.negocios where id = 9002), 0::bigint, 'negocios: no se ve nada del negocio B');
select is((select count(*) from public.negocios), 1::bigint, 'negocios: solo se ve una fila (negocio A)');
select is((select count(*) from public.miembros where negocio_id = 9002), 0::bigint, 'miembros: no se ve nada del negocio B');
select is((select count(*) from public.miembros), 1::bigint, 'miembros: solo se ve una fila (negocio A)');
select is((select count(*) from public.promociones where negocio_id = 9002), 0::bigint, 'promociones: no se ve nada del negocio B');
select is((select count(*) from public.promociones), 1::bigint, 'promociones: solo se ve una fila (negocio A)');
select is((select count(*) from public.clientes where negocio_id = 9002), 0::bigint, 'clientes: no se ve nada del negocio B');
select is((select count(*) from public.clientes), 1::bigint, 'clientes: solo se ve una fila (negocio A)');
select is((select count(*) from public.servicios where negocio_id = 9002), 0::bigint, 'servicios: no se ve nada del negocio B');
select is((select count(*) from public.servicios), 1::bigint, 'servicios: solo se ve una fila (negocio A)');
select is((select count(*) from public.citas where negocio_id = 9002), 0::bigint, 'citas: no se ve nada del negocio B');
select is((select count(*) from public.citas), 2::bigint, 'citas: solo se ven las 2 filas del negocio A');
select is((select count(*) from public.premios where negocio_id = 9002), 0::bigint, 'premios: no se ve nada del negocio B');
select is((select count(*) from public.premios), 1::bigint, 'premios: solo se ve una fila (negocio A)');
select is((select count(*) from public.cita_servicios where negocio_id = 9002), 0::bigint, 'cita_servicios: no se ve nada del negocio B');
select is((select count(*) from public.cita_servicios), 1::bigint, 'cita_servicios: solo se ve una fila (negocio A)');
select is((select count(*) from public.cita_adjuntos where negocio_id = 9002), 0::bigint, 'cita_adjuntos: no se ve nada del negocio B');
select is((select count(*) from public.cita_adjuntos), 1::bigint, 'cita_adjuntos: solo se ve una fila (negocio A)');
select is((select count(*) from public.horarios_base where negocio_id = 9002), 0::bigint, 'horarios_base: no se ve nada del negocio B');
select is((select count(*) from public.horarios_base), 1::bigint, 'horarios_base: solo se ve una fila (negocio A)');
select is((select count(*) from public.bloqueos where negocio_id = 9002), 0::bigint, 'bloqueos: no se ve nada del negocio B');
select is((select count(*) from public.bloqueos), 1::bigint, 'bloqueos: solo se ve una fila (negocio A)');
select is((select count(*) from public.ajustes where negocio_id = 9002), 0::bigint, 'ajustes: no se ve nada del negocio B');
select is((select count(*) from public.ajustes), 1::bigint, 'ajustes: solo se ve una fila (negocio A)');

-- 2. No se puede insertar con el negocio B (10).
select throws_ok($$insert into public.promociones (negocio_id, nombre, visitas_necesarias, tipo_premio) values (9002, 'X', 3, 'servicioGratis')$$, '42501', null, 'promociones: insertar en B falla');
select throws_ok($$insert into public.clientes (negocio_id, nombre) values (9002, 'X')$$, '42501', null, 'clientes: insertar en B falla');
select throws_ok($$insert into public.servicios (negocio_id, nombre, duracion_minutos) values (9002, 'X', 30)$$, '42501', null, 'servicios: insertar en B falla');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9002, 9202, '2031-05-01 10:00+00', '2031-05-01 11:00+00')$$, '42501', null, 'citas: insertar en B falla');
select throws_ok($$insert into public.premios (negocio_id, cliente_id, promocion_id, ganado_el) values (9002, 9202, 9102, now())$$, '42501', null, 'premios: insertar en B falla');
select throws_ok($$insert into public.cita_servicios (negocio_id, cita_id, servicio_id, orden, duracion_minutos) values (9002, 9402, 9302, 1, 30)$$, '42501', null, 'cita_servicios: insertar en B falla');
select throws_ok($$insert into public.cita_adjuntos (negocio_id, cita_id, archivo) values (9002, 9402, 'z.jpg')$$, '42501', null, 'cita_adjuntos: insertar en B falla');
select throws_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos) values (9002, 2, 540, 1080)$$, '42501', null, 'horarios_base: insertar en B falla');
select throws_ok($$insert into public.bloqueos (negocio_id, inicio, fin) values (9002, '2031-05-01 10:00+00', '2031-05-01 11:00+00')$$, '42501', null, 'bloqueos: insertar en B falla');
select throws_ok($$insert into public.ajustes (negocio_id, clave, valor) values (9002, 'color_principal', '#fff')$$, '42501', null, 'ajustes: insertar en B falla');

-- 3. Update y delete sobre filas de B afectan 0 filas (19).
select lives_ok($$do $x$ begin update public.negocios set nombre = 'Hack' where id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'negocios: update en B afecta 0');
select lives_ok($$do $x$ begin update public.promociones set nombre = 'Hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'promociones: update en B afecta 0');
select lives_ok($$do $x$ begin update public.clientes set nombre = 'Hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'clientes: update en B afecta 0');
select lives_ok($$do $x$ begin update public.servicios set nombre = 'Hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'servicios: update en B afecta 0');
select lives_ok($$do $x$ begin update public.citas set notas = 'Hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'citas: update en B afecta 0');
select lives_ok($$do $x$ begin update public.premios set reclamado_el = now() where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'premios: update en B afecta 0');
select lives_ok($$do $x$ begin update public.cita_servicios set orden = 5 where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'cita_servicios: update en B afecta 0');
select lives_ok($$do $x$ begin update public.cita_adjuntos set archivo = 'hack.jpg' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'cita_adjuntos: update en B afecta 0');
select lives_ok($$do $x$ begin update public.horarios_base set abierto = false where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'horarios_base: update en B afecta 0');
select lives_ok($$do $x$ begin update public.bloqueos set motivo = 'Hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'bloqueos: update en B afecta 0');
select lives_ok($$do $x$ begin update public.ajustes set valor = 'hack' where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'ajustes: update en B afecta 0');

-- (delete: 9 tablas; promociones se omite porque no se borra aquí)
select lives_ok($$do $x$ begin delete from public.clientes where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'clientes: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.servicios where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'servicios: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.citas where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'citas: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.premios where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'premios: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.cita_servicios where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'cita_servicios: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.cita_adjuntos where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'cita_adjuntos: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.horarios_base where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'horarios_base: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.bloqueos where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'bloqueos: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.ajustes where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'ajustes: delete en B afecta 0');
select lives_ok($$do $x$ begin delete from public.promociones where negocio_id = 9002; if found then raise exception 'afectó filas'; end if; end $x$ $$, 'promociones: delete en B afecta 0');

-- 4. No se puede cambiar el negocio_id de una fila propia (10).
select throws_ok($$update public.promociones set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'promociones: no se puede mover a otro negocio');
select throws_ok($$update public.clientes set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'clientes: no se puede mover a otro negocio');
select throws_ok($$update public.servicios set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'servicios: no se puede mover a otro negocio');
select throws_ok($$update public.citas set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'citas: no se puede mover a otro negocio');
select throws_ok($$update public.premios set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'premios: no se puede mover a otro negocio');
select throws_ok($$update public.cita_servicios set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'cita_servicios: no se puede mover a otro negocio');
select throws_ok($$update public.cita_adjuntos set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'cita_adjuntos: no se puede mover a otro negocio');
select throws_ok($$update public.horarios_base set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'horarios_base: no se puede mover a otro negocio');
select throws_ok($$update public.bloqueos set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'bloqueos: no se puede mover a otro negocio');
select throws_ok($$update public.ajustes set negocio_id = 9002 where negocio_id = 9001$$, null, null, 'ajustes: no se puede mover a otro negocio');

-- 6. No se puede escribir en miembros ni negocios (4).
select throws_ok($$insert into public.miembros (usuario_id, negocio_id, rol) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9002, 'dueno')$$, '42501', null, 'miembros: insertar falla');
select throws_ok($$update public.miembros set rol = 'empleado' where negocio_id = 9001$$, '42501', null, 'miembros: update falla');
select throws_ok($$insert into public.negocios (nombre) values ('Nuevo')$$, '42501', null, 'negocios: insertar falla');
select throws_ok($$delete from public.negocios where id = 9001$$, '42501', null, 'negocios: borrar falla');

reset role;
select * from finish();
rollback;
