begin;
create extension if not exists pgtap with schema extensions;
select plan(36);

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

-- 7. Llaves foráneas compuestas: no se mezclan negocios.
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9202, '2031-06-01 10:00+00', '2031-06-01 11:00+00')$$, '23503', null, 'cita de A con cliente de B falla');
select throws_ok($$insert into public.cita_servicios (negocio_id, cita_id, servicio_id, orden, duracion_minutos) values (9001, 9403, 9302, 0, 30)$$, '23503', null, 'cita_servicio de A con servicio de B falla');
select throws_ok($$insert into public.premios (negocio_id, cliente_id, promocion_id, ganado_el) values (9001, 9201, 9102, now())$$, '23503', null, 'premio de A con promoción de B falla');
select throws_ok($$update public.clientes set promocion_id = 9102 where id = 9201$$, '23503', null, 'cliente de A con promoción de B falla');

-- 8. Citas encimadas.
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-01-01 10:00+00', '2031-01-01 11:00+00')$$, 'cita programada base se crea');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-01-01 10:30+00', '2031-01-01 11:30+00')$$, '23P01', null, 'dos programadas que se cruzan fallan');
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin, estado) values (9001, 9201, '2031-01-01 10:30+00', '2031-01-01 11:30+00', 'cancelada')$$, 'una cancelada que se cruza se permite');
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-01-01 11:00+00', '2031-01-01 12:00+00')$$, 'citas que se tocan en el borde se permiten');
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9002, 9202, '2031-01-01 10:00+00', '2031-01-01 11:00+00')$$, 'mismo horario en otro negocio se permite');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin, estado) values (9001, 9201, '2031-01-01 11:30+00', '2031-01-01 12:30+00', 'completada')$$, '23P01', null, 'completada que se cruza con programada falla');

-- 9. Checks.
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-02-01 11:00+00', '2031-02-01 11:00+00')$$, '23514', null, 'cita con fin igual al inicio falla');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin) values (9001, 9201, '2031-02-01 11:00+00', '2031-02-01 10:00+00')$$, '23514', null, 'cita con fin antes del inicio falla');
select throws_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin, estado) values (9001, 9201, '2031-02-02 10:00+00', '2031-02-02 11:00+00', 'noasistio')$$, '23514', null, 'estado inválido falla');
select lives_ok($$insert into public.citas (negocio_id, cliente_id, inicio, fin, estado) values (9001, 9201, '2031-02-03 10:00+00', '2031-02-03 11:00+00', 'noAsistio')$$, 'estado noAsistio es válido');
select throws_ok($$insert into public.bloqueos (negocio_id, inicio, fin) values (9001, '2031-02-01 11:00+00', '2031-02-01 10:00+00')$$, '23514', null, 'bloqueo con fin antes del inicio falla');
select throws_ok($$insert into public.servicios (negocio_id, nombre, duracion_minutos, precio) values (9001, 'X', 30, -1)$$, '23514', null, 'precio negativo falla');
select throws_ok($$insert into public.servicios (negocio_id, nombre, duracion_minutos) values (9001, 'X', 0)$$, '23514', null, 'duración 0 falla');
select throws_ok($$insert into public.cita_servicios (negocio_id, cita_id, servicio_id, orden, duracion_minutos, precio) values (9001, 9403, 9301, 0, 30, -5)$$, '23514', null, 'precio negativo en cita_servicios falla');
select throws_ok($$insert into public.promociones (negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje) values (9001, 'X', 3, 'descuento', 101)$$, '23514', null, 'descuento mayor a 100 falla');
select throws_ok($$insert into public.promociones (negocio_id, nombre, visitas_necesarias, tipo_premio) values (9001, 'X', 3, 'otro')$$, '23514', null, 'tipo de premio inválido falla');
select throws_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos) values (9001, 8, 540, 1080)$$, '23514', null, 'día de semana 8 falla');
select throws_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos) values (9001, 2, 1080, 540)$$, '23514', null, 'horario abierto con fin antes del inicio falla');
select lives_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos, abierto) values (9001, 3, 0, 0, false)$$, 'día cerrado no exige horas válidas');
select throws_ok($$insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos) values (9001, 1, 540, 1080)$$, '23505', null, 'día de semana repetido falla');
select throws_ok($$insert into public.ajustes (negocio_id, clave, valor) values (9001, 'nombre', 'X')$$, '23514', null, 'clave de ajuste desconocida falla');
select lives_ok($$insert into public.ajustes (negocio_id, clave, valor) values (9001, 'logo_version', '1797730765914085')$$, 'la versión del logo se puede guardar');
select throws_ok($$update public.ajustes set valor = '../x' where negocio_id = 9001 and clave = 'logo_version'$$, '23514', null, 'la versión del logo solo acepta dígitos');
select lives_ok($$insert into public.cita_adjuntos (negocio_id, cita_id, archivo) select 9001, 9403, 'img' || g from generate_series(1, 5) g$$, 'cinco adjuntos en una cita se permiten');
select throws_ok($$insert into public.cita_adjuntos (negocio_id, cita_id, archivo) values (9001, 9403, 'img6')$$, null, 'Una cita no puede tener más de 5 imágenes', 'el sexto adjunto falla');
select throws_ok($$insert into public.cita_adjuntos (negocio_id, cita_id, archivo) values (9001, 9401, 'a.jpg')$$, '23505', null, 'archivo repetido falla');
select throws_ok($$insert into public.premios (negocio_id, cliente_id, promocion_id, ganado_el, cita_ganada_id) values (9001, 9201, 9101, now(), 9401)$$, '23505', null, 'dos premios con la misma cita ganada fallan');
select throws_ok($$insert into public.negocios (nombre, zona_horaria) values ('X', 'Marte/Olimpo')$$, null, null, 'zona horaria inválida falla');
select throws_ok($$insert into public.negocios (nombre) values ('   ')$$, '23514', null, 'nombre de negocio vacío falla');
select throws_ok($$update public.clientes set negocio_id = 9002 where id = 9201$$, null, 'No se puede cambiar el negocio de un registro', 'el trigger impide mover un registro de negocio');

-- Borrar un negocio borra todo lo suyo (el borrado en cascada no choca con las llaves).
select lives_ok($$delete from public.negocios where id = 9002$$, 'se puede borrar un negocio completo');
select is((select count(*) from public.clientes where negocio_id = 9002), 0::bigint, 'al borrar el negocio se borraron sus clientes');
select * from finish();
rollback;
