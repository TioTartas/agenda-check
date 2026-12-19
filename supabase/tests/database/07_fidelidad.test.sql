begin;
create extension if not exists pgtap with schema extensions;
select plan(109);

-- Ayudante (solo vive en esta sesión). Todas las fechas son relativas a now() y
-- se calculan en la zona horaria del negocio, para que las pruebas no caduquen.
-- dia(n, hora): n días después de hoy (hora local de la zona) a esa hora.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- Dónde se guardan los premios (jsonb) que devuelve marcar_estado.
create temp table _j (k text primary key, v jsonb);
grant all on _j to authenticated, anon;

-- Preparación. Negocio 9001 (usuario A) y negocio 9002 (usuario B).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9001, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno');
-- Promociones: 9101 meta 3, 9102 meta 1, 9103 meta 2 (descuento), 9104 de B.
insert into public.promociones (id, negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje)
  overriding system value values
  (9101, 9001, 'Meta 3', 3, 'servicioGratis', null),
  (9102, 9001, 'Meta 1', 1, 'servicioGratis', null),
  (9103, 9001, 'Meta 2', 2, 'descuento', 30),
  (9104, 9002, 'De B', 1, 'servicioGratis', null);
-- Clientes (cada uno con su hora del día para que sus citas no se encimen).
insert into public.clientes (id, negocio_id, nombre, promocion_id, fidelidad_desde) overriding system value values
  (9201, 9001, 'Cliente 9201', 9101, pg_temp.dia(-30, '00:00')),
  (9202, 9001, 'Cliente 9202', 9102, pg_temp.dia(-30, '00:00')),
  (9203, 9001, 'Cliente 9203', null, null),
  (9204, 9001, 'Cliente 9204', 9103, null),
  (9205, 9001, 'Cliente 9205', 9102, null),
  (9206, 9001, 'Cliente 9206', null, pg_temp.dia(-5, '14:00')),
  (9207, 9001, 'Cliente 9207', null, null),
  (9208, 9002, 'Cliente 9208', null, null);
-- Citas puestas directo en la tabla (las pasadas no se pueden crear con crear_cita).
-- Cada fila: id, cliente, días desde hoy, hora de inicio, estado (duran 1 hora).
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value
  select v.id, 9001, v.cliente, pg_temp.dia(v.n, v.h), pg_temp.dia(v.n, v.h) + interval '1 hour', v.estado
from (values
  (9401, 9201, -6, time '08:00', 'programada'),
  (9402, 9201, -5, time '08:00', 'programada'),
  (9403, 9201, -4, time '08:00', 'programada'),
  (9404, 9201, -3, time '08:00', 'programada'),
  (9411, 9202, -6, time '09:00', 'programada'),
  (9412, 9202, -5, time '09:00', 'programada'),
  (9413, 9202, -4, time '09:00', 'programada'),
  (9414, 9202, -3, time '09:00', 'programada'),
  (9421, 9203, -6, time '10:00', 'programada'),
  (9422, 9203, -5, time '10:00', 'programada'),
  (9423, 9203, -4, time '10:00', 'cancelada'),
  (9424, 9203, 3, time '10:00', 'programada'),
  (9425, 9203, -10, time '15:00', 'noAsistio'),
  (9426, 9201, -10, time '15:00', 'programada'),
  (9431, 9204, -6, time '11:00', 'completada'),
  (9432, 9204, -5, time '11:00', 'completada'),
  (9433, 9204, -4, time '11:00', 'programada'),
  (9441, 9205, -6, time '12:00', 'completada'),
  (9442, 9205, -5, time '12:00', 'completada'),
  (9443, 9205, -4, time '12:00', 'programada'),
  (9451, 9206, -8, time '14:00', 'completada'),
  (9452, 9206, -5, time '14:00', 'completada'),
  (9453, 9206, -4, time '14:00', 'completada'),
  (9454, 9206, -3, time '14:00', 'noAsistio'),
  (9455, 9206, -2, time '14:00', 'cancelada'),
  (9456, 9206, -1, time '14:00', 'completada'),
  (9457, 9206, -6, time '14:00', 'completada')
) as v(id, cliente, n, h, estado);
-- Una cita completada que empezó un segundo antes del inicio del ciclo del 9206.
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9458, 9001, 9206, pg_temp.dia(-5, '14:00') - interval '1 second', pg_temp.dia(-5, '14:00'), 'completada');
-- Cita del negocio B.
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9470, 9002, 9208, pg_temp.dia(-2, '10:00'), pg_temp.dia(-2, '11:00'), 'programada');
-- La cita 9456 reclamó un premio: no suma visita.
insert into public.premios (id, negocio_id, cliente_id, promocion_id, ganado_el, reclamado_el, cita_reclamo_id)
  overriding system value values
  (9461, 9001, 9206, 9102, pg_temp.dia(-9, '14:00'), pg_temp.dia(-1, '14:00'), 9456);

-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. Cómo se cuentan las visitas.
select is(privado.contar_visitas(9001, 9206), 2, 'cuentan las completadas desde el inicio del ciclo, sin la de reclamo, la anterior al ciclo ni las no asistidas o canceladas');
select is(privado.contar_visitas(9001, 9207), 0, 'un cliente sin citas tiene 0 visitas');
select is(privado.contar_visitas(9001, 9208), 0, 'un cliente de otro negocio da 0');
update public.clientes set fidelidad_desde = pg_temp.dia(-5, '14:00') where id = 9206;
select is(privado.contar_visitas(9001, 9206), 2, 'una cita que empieza justo en fidelidad_desde cuenta (>=)');
update public.clientes set fidelidad_desde = pg_temp.dia(-5, '14:00') + interval '1 microsecond' where id = 9206;
select is(privado.contar_visitas(9001, 9206), 1, 'un microsegundo después ya no cuenta esa cita');
update public.clientes set fidelidad_desde = null where id = 9206;
select is(privado.contar_visitas(9001, 9206), 5, 'sin fidelidad_desde cuentan todas las completadas menos la de reclamo');
update public.clientes set fidelidad_desde = pg_temp.dia(-5, '14:00') where id = 9206;

-- 2. Llegar a la meta (meta 3) gana un premio y reinicia el ciclo.
select lives_ok($$insert into _j select 'a1', public.marcar_estado(9001, 9401, 'completada')$$, 'completar la primera cita');
select ok((select v is null from _j where k = 'a1'), 'sin premio todavía: devuelve null');
select is((select estado from public.citas where id = 9401), 'completada', 'la cita queda completada');
select is(privado.contar_visitas(9001, 9201), 1, 'suma una visita');
select lives_ok($$insert into _j select 'a2', public.marcar_estado(9001, 9402, 'completada')$$, 'completar la segunda');
select is(privado.contar_visitas(9001, 9201), 2, 'suma otra visita');
select lives_ok($$insert into _j select 'a3', public.marcar_estado(9001, 9403, 'completada')$$, 'completar la tercera (la meta)');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'a3'), 9403::bigint, 'devuelve el premio ganado: lo ganó la cita 9403');
select is((select (v ->> 'ganado_el')::timestamptz from _j where k = 'a3'), pg_temp.dia(-4, '08:00'), 'ganado_el es el inicio de la cita que lo ganó');
select is((select v ->> 'reclamado_el' from _j where k = 'a3'), null, 'el premio queda pendiente');
select is((select (v ->> 'ciclo_desde_anterior')::timestamptz from _j where k = 'a3'), pg_temp.dia(-30, '00:00'), 'guarda el inicio del ciclo anterior');
select is((select (v ->> 'promocion_id')::bigint from _j where k = 'a3'), 9101::bigint, 'el premio es de la promoción del cliente');
select is((select fidelidad_desde from public.clientes where id = 9201), pg_temp.dia(-4, '09:00'), 'el ciclo reinicia al fin de la cita ganadora');
select is(privado.contar_visitas(9001, 9201), 0, 'el ciclo nuevo empieza en 0');
select is((select count(*) from privado.otorgar_premios_pendientes(9001, 9201)), 0::bigint, 'volver a otorgar no crea nada si no hay visitas suficientes');
select lives_ok($$insert into _j select 'a4', public.marcar_estado(9001, 9404, 'completada')$$, 'completar una cita del ciclo nuevo');
select is(privado.contar_visitas(9001, 9201), 1, 'cuenta 1 en el ciclo nuevo');

-- 3. No asistió no suma; corregir entre estados.
select lives_ok($$insert into _j select 'a5', public.marcar_estado(9001, 9404, 'noAsistio')$$, 'pasar de completada a no asistió');
select is(privado.contar_visitas(9001, 9201), 0, 'no asistió no suma');
select is((select count(*) from public.premios where cliente_id = 9201), 1::bigint, 'el premio de otra cita no se toca');
select lives_ok($$insert into _j select 'a6', public.marcar_estado(9001, 9404, 'completada')$$, 'volver a completada');
select is(privado.contar_visitas(9001, 9201), 1, 'vuelve a sumar (completada, no asistió, completada = 1 visita)');

-- 4. Deshacer la cita que ganó el premio.
select lives_ok($$insert into _j select 'a7', public.marcar_estado(9001, 9403, 'noAsistio')$$, 'corregir la cita ganadora a no asistió');
select is((select count(*) from public.premios where cliente_id = 9201), 0::bigint, 'se borra el premio que ganó');
select is((select fidelidad_desde from public.clientes where id = 9201), pg_temp.dia(-30, '00:00'), 'el ciclo vuelve a ciclo_desde_anterior');
select is(privado.contar_visitas(9001, 9201), 3, 'las visitas del ciclo restaurado vuelven a contar');
select lives_ok($$insert into _j select 'a8', public.marcar_estado(9001, 9403, 'completada')$$, 'completar otra vez la cita 9403');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'a8'), 9403::bigint, 'gana otra vez el premio (la tercera por inicio)');
select is(privado.contar_visitas(9001, 9201), 1, 'queda 1 visita en el ciclo nuevo');

-- 5. Varias metas y premios: el 9202 tiene meta 1.
select lives_ok($$insert into _j select 'b1', public.marcar_estado(9001, 9411, 'completada')$$, 'meta 1: la primera cita gana');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'b1'), 9411::bigint, 'premio ganado por 9411');
select lives_ok($$insert into _j select 'b2', public.marcar_estado(9001, 9412, 'completada')$$, 'la segunda también gana');
select is((select (v ->> 'ciclo_desde_anterior')::timestamptz from _j where k = 'b2'), pg_temp.dia(-6, '10:00'), 'su ciclo anterior empezaba al fin de la primera');
select is((select count(*) from public.premios where cliente_id = 9202), 2::bigint, 'dos premios pendientes');

-- 6. Usar un premio: reclama el más antiguo y no cuenta como visita.
select lives_ok($$insert into _j select 'b3', public.marcar_estado(9001, 9413, 'completada', true)$$, 'completar usando un premio');
select ok((select v is null from _j where k = 'b3'), 'usar un premio no gana otro: devuelve null');
select is((select cita_reclamo_id from public.premios where cita_ganada_id = 9411), 9413::bigint, 'reclamó el premio más antiguo');
select is((select reclamado_el from public.premios where cita_ganada_id = 9411), pg_temp.dia(-4, '09:00'), 'reclamado_el es el inicio de la cita');
select is((select reclamado_el from public.premios where cita_ganada_id = 9412), null, 'el otro premio sigue pendiente');
select is(privado.contar_visitas(9001, 9202), 0, 'la cita que reclamó no cuenta como visita');
select is((select estado from public.citas where id = 9413), 'completada', 'la cita queda completada');

-- 7. Deshacer la cita que reclamó: el premio vuelve a pendiente.
select lives_ok($$insert into _j select 'b4', public.marcar_estado(9001, 9413, 'noAsistio')$$, 'corregir la cita de reclamo a no asistió');
select is((select reclamado_el from public.premios where cita_ganada_id = 9411), null, 'el premio vuelve a pendiente');
select is((select cita_reclamo_id from public.premios where cita_ganada_id = 9411), null, 'ya no apunta a la cita');
select is((select count(*) from public.premios where cliente_id = 9202), 2::bigint, 'no se perdió ningún premio');

-- 8. No se puede cambiar una cita si ya se ganaron otros premios.
select lives_ok($$insert into _j select 'b5', public.marcar_estado(9001, 9413, 'completada')$$, 'completar sin usar premio gana el tercero');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'b5'), 9413::bigint, 'premio ganado por 9413');
select throws_ok($$select public.marcar_estado(9001, 9411, 'noAsistio')$$, 'P0001', 'premios_posteriores', 'falla: después de ese premio se ganaron otros');
select throws_ok($$select public.marcar_estado(9001, 9412, 'noAsistio')$$, 'P0001', 'premios_posteriores', 'falla también con el segundo premio');
select is((select estado from public.citas where id = 9411), 'completada', 'la cita no cambió tras la falla');
select is((select count(*) from public.premios where cliente_id = 9202), 3::bigint, 'los premios siguen intactos tras la falla');

-- 9. No se puede cambiar una cita cuyo premio ya se reclamó.
select lives_ok($$insert into _j select 'b6', public.marcar_estado(9001, 9414, 'completada', true)$$, 'usar el premio más antiguo (el de 9411)');
select is((select cita_reclamo_id from public.premios where cita_ganada_id = 9411), 9414::bigint, 'se reclamó el premio de 9411');
select throws_ok($$select public.marcar_estado(9001, 9411, 'noAsistio')$$, 'P0001', 'premio_reclamado', 'falla: el premio de esa cita ya se reclamó');
select is((select estado from public.citas where id = 9411), 'completada', 'la cita sigue completada');

-- 10. Deshacer el último premio ganado restaura el ciclo.
select lives_ok($$insert into _j select 'b7', public.marcar_estado(9001, 9413, 'noAsistio')$$, 'corregir la última cita ganadora');
select is((select count(*) from public.premios where cliente_id = 9202), 2::bigint, 'se borra solo el último premio');
select is((select fidelidad_desde from public.clientes where id = 9202), pg_temp.dia(-5, '10:00'), 'el ciclo vuelve al fin de la cita 9412');
select is(privado.contar_visitas(9001, 9202), 0, 'la cita de reclamo 9414 sigue sin contar');
select lives_ok($$insert into _j select 'b8', public.marcar_estado(9001, 9414, 'noAsistio')$$, 'corregir la cita de reclamo');
select is((select count(*) from public.premios where cliente_id = 9202 and reclamado_el is null), 2::bigint, 'los dos premios quedan pendientes');

-- 11. Reglas sobre el estado de la cita.
select throws_ok($$select public.marcar_estado(9001, 9421, 'completada', true)$$, 'P0001', 'sin_premios_pendientes', 'usar premio sin premios pendientes falla');
select is((select estado from public.citas where id = 9421), 'programada', 'la cita sigue programada tras la falla');
select lives_ok($$insert into _j select 'c2', public.marcar_estado(9001, 9421, 'completada')$$, 'completar un cliente sin promoción');
select ok((select v is null from _j where k = 'c2'), 'sin promoción no hay premio');
select lives_ok($$insert into _j select 'c3', public.marcar_estado(9001, 9422, 'noAsistio')$$, 'marcar no asistió una cita programada');
select is((select estado from public.citas where id = 9422), 'noAsistio', 'queda como no asistió');
select is(privado.contar_visitas(9001, 9203), 1, 'solo la completada suma');
select lives_ok($$insert into _j select 'c4', public.marcar_estado(9001, 9421, 'completada')$$, 'marcar el mismo estado otra vez');
select ok((select v is null from _j where k = 'c4'), 'marcar el mismo estado devuelve null');
select is(privado.contar_visitas(9001, 9203), 1, 'y no cambia nada');
select throws_ok($$select public.marcar_estado(9001, 9423, 'completada')$$, 'P0001', 'cita_cancelada', 'una cita cancelada no se puede completar');
select throws_ok($$select public.marcar_estado(9001, 9423, 'noAsistio')$$, 'P0001', 'cita_cancelada', 'una cita cancelada no se puede marcar no asistió');
select throws_ok($$select public.marcar_estado(9001, 9424, 'completada')$$, 'P0001', 'cita_no_empieza', 'una cita que aún no empieza no se puede completar');
select throws_ok($$select public.marcar_estado(9001, 9424, 'noAsistio')$$, 'P0001', 'cita_no_empieza', 'una cita que aún no empieza no se puede marcar no asistió');
select is((select estado from public.citas where id = 9424), 'programada', 'la cita futura sigue programada');
select throws_ok($$select public.marcar_estado(9001, 9421, 'cancelada')$$, 'P0001', 'estado_invalido', 'cancelada no es un estado válido aquí');
select throws_ok($$select public.marcar_estado(9001, 9421, 'programada')$$, 'P0001', 'estado_invalido', 'programada no es un estado válido aquí');
select throws_ok($$select public.marcar_estado(9001, 9421, null)$$, 'P0001', 'estado_invalido', 'un estado nulo no es válido');
select throws_ok($$select public.marcar_estado(9001, 88888, 'completada')$$, 'P0001', 'cita_no_existe', 'una cita que no existe falla');
select throws_ok($$select public.marcar_estado(9001, 9470, 'completada')$$, 'P0001', 'cita_no_existe', 'una cita de otro negocio falla');
select throws_ok($$select public.marcar_estado(9001, 9425, 'completada')$$, 'P0001', 'hora_no_disponible', 'una cita que no asistió no puede volver a completada si otra ocupó su hora');
select is((select estado from public.citas where id = 9425), 'noAsistio', 'sigue como no asistió');

-- 12. Con visitas de sobra: el premio se gana en la cita N-ésima y devuelve el último.
select lives_ok($$insert into _j select 'd1', public.marcar_estado(9001, 9433, 'completada')$$, 'meta 2 con dos visitas previas y una nueva');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'd1'), 9432::bigint, 'el premio lo ganó la segunda cita, no la recién completada');
select is((select (v ->> 'ganado_el')::timestamptz from _j where k = 'd1'), pg_temp.dia(-5, '11:00'), 'ganado_el es el inicio de esa cita');
select is((select fidelidad_desde from public.clientes where id = 9204), pg_temp.dia(-5, '12:00'), 'el ciclo reinicia al fin de la segunda cita');
select is(privado.contar_visitas(9001, 9204), 1, 'la visita de sobra se conserva');
select lives_ok($$insert into _j select 'e1', public.marcar_estado(9001, 9443, 'completada')$$, 'meta 1 con dos visitas previas sin premio y una nueva');
select is((select count(*) from public.premios where cliente_id = 9205), 3::bigint, 'se acumulan 3 premios (uno por visita)');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'e1'), 9443::bigint, 'devuelve el último premio creado');
select is((select (v ->> 'id')::bigint from _j where k = 'e1'), (select max(id) from public.premios where cliente_id = 9205), 'es el de id más alto');
select is(array(select cita_ganada_id from public.premios where cliente_id = 9205 order by ganado_el), array[9441, 9442, 9443]::bigint[], 'cada premio lo ganó una cita distinta, en orden');
select is((select fidelidad_desde from public.clientes where id = 9205), pg_temp.dia(-4, '13:00'), 'el ciclo reinicia al fin de la última');
select is(privado.contar_visitas(9001, 9205), 0, 'sin visitas de sobra');

-- 13. El usuario B no puede usar la función sobre el negocio A.
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select public.marcar_estado(9001, 9401, 'noAsistio')$$, 'P0001', 'sin_acceso', 'B no puede marcar citas de A');
select throws_ok($$select public.marcar_estado(9002, 9401, 'noAsistio')$$, 'P0001', 'cita_no_existe', 'B tampoco con su propio negocio: la cita no es de ahí');
select throws_ok($$select public.marcar_estado(9999, 9401, 'noAsistio')$$, 'P0001', 'sin_acceso', 'un negocio que no existe también da sin_acceso');
select is((select estado from public.citas where id = 9401), null, 'B no ve las citas de A');
select is(privado.contar_visitas(9001, 9206), 0, 'B no ve visitas de A (la seguridad por filas lo oculta)');

-- 14. Sin sesión (anon) no se puede ejecutar nada.
set local role anon;
select throws_ok($$select public.marcar_estado(9001, 9401, 'completada')$$, '42501', null, 'anon no puede marcar_estado');
select throws_ok($$select privado.contar_visitas(9001, 9201)$$, '42501', null, 'anon no puede usar contar_visitas');
select throws_ok($$select * from privado.otorgar_premios_pendientes(9001, 9201)$$, '42501', null, 'anon no puede usar otorgar_premios_pendientes');

reset role;
select * from finish();
rollback;
