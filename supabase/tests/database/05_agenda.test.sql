begin;
create extension if not exists pgtap with schema extensions;
select plan(85);

-- Ayudantes (solo viven en esta sesión). Todas las fechas son relativas a now()
-- y se calculan en la zona horaria del negocio, para que las pruebas no caduquen.
-- dia(n, hora): n días después de hoy (hora local de la zona) a esa hora.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- ahora15(): el último múltiplo de 15 minutos que ya pasó (empezó hace 0 a 15 min).
create function pg_temp.ahora15()
returns timestamptz language sql stable as $f$
  select to_timestamp(floor(extract(epoch from now()) / 900) * 900)
$f$;
-- Dónde se guardan los ids que devuelven las funciones.
create temp table _r (k text primary key, v bigint);
grant all on _r to authenticated, anon;

-- Preparación. Negocio 9001 (usuario A): jornada de 9:00 a 18:00 los 7 días.
-- Negocio 9002 (usuario B). Negocio 9003 (usuario A): abierto las 24 horas.
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B'), (9003, 'Negocio A 24h');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9001, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9003, 'dueno');
insert into public.clientes (id, negocio_id, nombre) overriding system value values
  (9201, 9001, 'Cliente A'), (9202, 9002, 'Cliente B'), (9203, 9003, 'Cliente 24h');
insert into public.servicios (id, negocio_id, nombre, duracion_minutos, precio)
  overriding system value values
  (9301, 9001, 'Largo', 60, 100.00),
  (9302, 9001, 'Medio', 30, 50.50),
  (9303, 9001, 'Corto', 15, null),
  (9304, 9002, 'De B', 60, 100.00),
  (9305, 9003, 'Corto 24h', 15, 10.00);
insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  select 9001, d, 540, 1080 from generate_series(1, 7) d;
insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  select 9003, d, 0, 1440 from generate_series(1, 7) d;
-- Día 2 (pasado mañana): cerrado. Día 5: la jornada empieza a las 9:10.
update public.horarios_base set abierto = false
  where negocio_id = 9001
    and dia_semana = extract(isodow from (now() at time zone 'America/Mexico_City')::date + 2)::integer;
update public.horarios_base set hora_inicio_minutos = 550
  where negocio_id = 9001
    and dia_semana = extract(isodow from (now() at time zone 'America/Mexico_City')::date + 5)::integer;
-- Bloqueo el día 3 de 13:00 a 14:00.
insert into public.bloqueos (id, negocio_id, inicio, fin) overriding system value values
  (9701, 9001, pg_temp.dia(3, '13:00'), pg_temp.dia(3, '14:00'));
-- Citas puestas directo en la tabla (las pasadas no se pueden crear con la función).
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9910, 9001, 9201, pg_temp.dia(6, '14:00'), pg_temp.dia(6, '15:00'), 'cancelada'),
  (9912, 9001, 9201, pg_temp.dia(6, '15:00'), pg_temp.dia(6, '16:00'), 'noAsistio'),
  (9913, 9001, 9201, pg_temp.dia(6, '11:00'), pg_temp.dia(6, '12:00'), 'completada'),
  (9911, 9001, 9201, pg_temp.dia(-1, '10:00'), pg_temp.dia(-1, '11:00'), 'completada'),
  (9920, 9002, 9202, pg_temp.dia(3, '10:00'), pg_temp.dia(3, '11:00'), 'programada');

-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. Crear una cita válida: dos servicios, notas con espacios y dos imágenes.
select lives_ok($$insert into _r select 'c1', public.crear_cita(9001, 9201, array[9301, 9302]::bigint[], pg_temp.dia(1, '10:00'), '  Nota  ', array['a1.jpg', 'a2.jpg'])$$, 'crear_cita válida devuelve un id');
select is((select fin - inicio from public.citas where id = (select v from _r where k = 'c1')), interval '90 minutes', 'el fin es el inicio más la suma de duraciones');
select is((select inicio from public.citas where id = (select v from _r where k = 'c1')), pg_temp.dia(1, '10:00'), 'el inicio es el pedido');
select is((select estado from public.citas where id = (select v from _r where k = 'c1')), 'programada', 'queda programada');
select is((select notas from public.citas where id = (select v from _r where k = 'c1')), 'Nota', 'las notas se limpian con trim');
select is((select cliente_id from public.citas where id = (select v from _r where k = 'c1')), 9201::bigint, 'guarda el cliente');
select is(array(select servicio_id from public.cita_servicios where cita_id = (select v from _r where k = 'c1') order by orden), array[9301, 9302]::bigint[], 'cita_servicios respeta el orden');
select is(array(select orden from public.cita_servicios where cita_id = (select v from _r where k = 'c1') order by orden), array[0, 1], 'el orden empieza en 0');
select is(array(select duracion_minutos from public.cita_servicios where cita_id = (select v from _r where k = 'c1') order by orden), array[60, 30], 'guarda la duración de cada servicio');
select is(array(select precio from public.cita_servicios where cita_id = (select v from _r where k = 'c1') order by orden), array[100.00, 50.50]::numeric[], 'guarda el precio de cada servicio');
select is(array(select archivo from public.cita_adjuntos where cita_id = (select v from _r where k = 'c1') order by id), array['a1.jpg', 'a2.jpg'], 'guarda los adjuntos');
select lives_ok($$insert into _r select 'c2', public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(1, '12:00'), '   ')$$, 'crear_cita con notas en blanco y servicio sin precio');
select is((select notas from public.citas where id = (select v from _r where k = 'c2')), null, 'notas en blanco quedan null');
select is((select precio from public.cita_servicios where cita_id = (select v from _r where k = 'c2')), null, 'un servicio sin precio guarda precio null');

-- 2. Fallas por la hora.
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(4, '08:30'))$$, 'P0001', 'hora_no_disponible', 'falla: empieza antes de la jornada');
select throws_ok($$select public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '17:30'))$$, 'P0001', 'hora_no_disponible', 'falla: termina después de la jornada');
select lives_ok($$insert into _r select 'c5', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '17:00'))$$, 'se permite terminar justo al cierre');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(2, '10:00'))$$, 'P0001', 'hora_no_disponible', 'falla: día cerrado');
select throws_ok($$select public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(3, '12:30'))$$, 'P0001', 'hora_no_disponible', 'falla: cruce con bloqueo');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(3, '13:45'))$$, 'P0001', 'hora_no_disponible', 'falla: cruce con el final del bloqueo');
select lives_ok($$insert into _r select 'c6', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(3, '12:00'))$$, 'se permite terminar justo cuando empieza el bloqueo');
select lives_ok($$insert into _r select 'c7', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(3, '14:00'))$$, 'se permite empezar justo cuando termina el bloqueo');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(1, '11:00'))$$, 'P0001', 'hora_no_disponible', 'falla: cruce con otra cita (al final)');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(1, '09:45'))$$, 'P0001', 'hora_no_disponible', 'falla: cruce con otra cita (al inicio)');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(1, '10:00'))$$, 'P0001', 'hora_no_disponible', 'falla: misma hora que otra cita');
select lives_ok($$insert into _r select 'c3', public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(1, '09:30'))$$, 'se permite tocar el inicio de otra cita');
select lives_ok($$insert into _r select 'c4', public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(1, '11:30'))$$, 'se permite tocar el final de otra cita');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(4, '10:10'))$$, 'P0001', 'hora_no_disponible', 'falla: fuera de la rejilla de 15 minutos');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(4, '10:00') + interval '30 seconds')$$, 'P0001', 'hora_no_disponible', 'falla: con segundos');
select lives_ok($$insert into _r select 'c8', public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(4, '11:15'))$$, 'se permite una hora de la rejilla');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(5, '10:00'))$$, 'P0001', 'hora_no_disponible', 'la rejilla cuenta desde la apertura (9:10): 10:00 no sirve');
select lives_ok($$insert into _r select 'c9', public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(5, '10:10'))$$, 'la rejilla cuenta desde la apertura (9:10): 10:10 sí sirve');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(5, '09:00'))$$, 'P0001', 'hora_no_disponible', 'falla: antes de la apertura de las 9:10');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(-1, '14:00'))$$, 'P0001', 'hora_no_disponible', 'falla: en el pasado');
select throws_ok($$select public.crear_cita(9003, 9203, array[9305]::bigint[], pg_temp.ahora15() - interval '30 minutes')$$, 'P0001', 'hora_no_disponible', 'falla: empezó hace más de 15 minutos');
select lives_ok($$insert into _r select 'c10', public.crear_cita(9003, 9203, array[9305]::bigint[], pg_temp.ahora15())$$, 'se permite una hora que empezó hace menos de 15 minutos');
select throws_ok($$select public.crear_cita(9003, 9203, array[9305]::bigint[], pg_temp.ahora15())$$, 'P0001', 'hora_no_disponible', 'la misma hora ya no se puede repetir');

-- 3. Citas que no ocupan tiempo y citas que sí.
select lives_ok($$insert into _r select 'c11', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(6, '14:00'))$$, 'se permite cruzar una cita cancelada');
select lives_ok($$insert into _r select 'c12', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(6, '15:00'))$$, 'se permite cruzar una cita que no asistió');
select throws_ok($$select public.crear_cita(9001, 9201, array[9302]::bigint[], pg_temp.dia(6, '11:15'))$$, 'P0001', 'hora_no_disponible', 'falla: cruce con una cita completada');

-- 4. Fallas por los datos.
select throws_ok($$select public.crear_cita(9001, 9201, array[]::bigint[], pg_temp.dia(4, '12:00'))$$, 'P0001', 'sin_servicios', 'falla: sin servicios');
select throws_ok($$select public.crear_cita(9001, 9201, array[9301, 9301]::bigint[], pg_temp.dia(4, '12:00'))$$, 'P0001', 'servicio_repetido', 'falla: servicio repetido');
select throws_ok($$select public.crear_cita(9001, 9201, array[9304]::bigint[], pg_temp.dia(4, '12:00'))$$, 'P0001', 'servicio_no_existe', 'falla: servicio de otro negocio');
select throws_ok($$select public.crear_cita(9001, 9201, array[9301, 99999]::bigint[], pg_temp.dia(4, '12:00'))$$, 'P0001', 'servicio_no_existe', 'falla: servicio que no existe');
select throws_ok($$select public.crear_cita(9001, 9202, array[9301]::bigint[], pg_temp.dia(4, '12:00'))$$, 'P0001', 'cliente_no_existe', 'falla: cliente de otro negocio');
select throws_ok($$select public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(6, '09:15'), null, array['1.jpg', '2.jpg', '3.jpg', '4.jpg', '5.jpg', '6.jpg'])$$, 'P0001', 'demasiadas_imagenes', 'falla: 6 adjuntos');
select is((select count(*) from public.citas where negocio_id = 9001 and inicio = pg_temp.dia(6, '09:15')), 0::bigint, 'la cita fallida no deja nada guardado');
select lives_ok($$insert into _r select 'c13', public.crear_cita(9001, 9201, array[9303]::bigint[], pg_temp.dia(6, '09:00'), null, array['1.jpg', '2.jpg', '3.jpg', '4.jpg', '5.jpg'])$$, 'se permiten 5 adjuntos');
select is((select count(*) from public.cita_adjuntos where cita_id = (select v from _r where k = 'c13')), 5::bigint, 'los 5 adjuntos quedan guardados');
select is((select count(*) from public.citas where negocio_id = 9001), (select 16::bigint), 'solo quedaron las citas válidas (4 directas + 12 creadas)');

-- 5. Reprogramar.
select lives_ok($$insert into _r select 'r1', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '09:00'))$$, 'preparar la cita a reprogramar');
select lives_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(4, '09:30'))$$, 'reprogramar a un horario que se cruza consigo misma');
select is((select inicio from public.citas where id = (select v from _r where k = 'r1')), pg_temp.dia(4, '09:30'), 'el inicio cambió');
select is((select fin - inicio from public.citas where id = (select v from _r where k = 'r1')), interval '60 minutes', 'conserva la duración');
select lives_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(1, '16:00'))$$, 'reprogramar a otro día');
select is((select fin from public.citas where id = (select v from _r where k = 'r1')), pg_temp.dia(1, '17:00'), 'el fin sigue a una hora del inicio');
select is((select estado from public.citas where id = (select v from _r where k = 'r1')), 'programada', 'sigue programada');
select throws_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(1, '10:30'))$$, 'P0001', 'hora_no_disponible', 'reprogramar falla si la hora está ocupada');
select throws_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(2, '10:00'))$$, 'P0001', 'hora_no_disponible', 'reprogramar falla en un día cerrado');
select throws_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(1, '17:30'))$$, 'P0001', 'hora_no_disponible', 'reprogramar falla fuera de la jornada');
select throws_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(-1, '12:00'))$$, 'P0001', 'hora_no_disponible', 'reprogramar falla en el pasado');
select is((select inicio from public.citas where id = (select v from _r where k = 'r1')), pg_temp.dia(1, '16:00'), 'tras las fallas la cita sigue donde estaba');
select throws_ok($$select public.reprogramar_cita(9001, 9910, pg_temp.dia(4, '12:00'))$$, 'P0001', 'cita_no_programada', 'reprogramar falla si está cancelada');
select throws_ok($$select public.reprogramar_cita(9001, 9913, pg_temp.dia(4, '12:00'))$$, 'P0001', 'cita_no_programada', 'reprogramar falla si está completada');
select throws_ok($$select public.reprogramar_cita(9001, 9912, pg_temp.dia(4, '12:00'))$$, 'P0001', 'cita_no_programada', 'reprogramar falla si no asistió');
select throws_ok($$select public.reprogramar_cita(9001, 88888, pg_temp.dia(4, '12:00'))$$, 'P0001', 'cita_no_existe', 'reprogramar falla si la cita no existe');
select throws_ok($$select public.reprogramar_cita(9001, 9920, pg_temp.dia(4, '12:00'))$$, 'P0001', 'cita_no_existe', 'reprogramar falla con una cita de otro negocio');

-- 6. Cancelar.
select lives_ok($$insert into _r select 'k1', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '14:00'))$$, 'preparar la cita a cancelar');
select lives_ok($$select public.cancelar_cita(9001, (select v from _r where k = 'k1'))$$, 'cancelar una cita programada');
select is((select estado from public.citas where id = (select v from _r where k = 'k1')), 'cancelada', 'queda cancelada');
select throws_ok($$select public.cancelar_cita(9001, (select v from _r where k = 'k1'))$$, 'P0001', 'cita_no_programada', 'cancelar falla si ya está cancelada');
select throws_ok($$select public.cancelar_cita(9001, 9911)$$, 'P0001', 'cita_no_programada', 'cancelar falla si está completada');
select throws_ok($$select public.cancelar_cita(9001, 9912)$$, 'P0001', 'cita_no_programada', 'cancelar falla si no asistió');
select throws_ok($$select public.cancelar_cita(9001, 88888)$$, 'P0001', 'cita_no_existe', 'cancelar falla si la cita no existe');
select throws_ok($$select public.cancelar_cita(9001, 9920)$$, 'P0001', 'cita_no_existe', 'cancelar falla con una cita de otro negocio');
select lives_ok($$insert into _r select 'k2', public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '14:00'))$$, 'una cita cancelada libera su hora');

-- 7. El usuario B no puede usar las funciones sobre el negocio A.
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '16:00'))$$, 'P0001', 'sin_acceso', 'B no puede crear citas en A');
select throws_ok($$select public.reprogramar_cita(9001, (select v from _r where k = 'r1'), pg_temp.dia(4, '16:00'))$$, 'P0001', 'sin_acceso', 'B no puede reprogramar citas de A');
select throws_ok($$select public.cancelar_cita(9001, (select v from _r where k = 'r1'))$$, 'P0001', 'sin_acceso', 'B no puede cancelar citas de A');
select throws_ok($$select public.crear_cita(9999, 9201, array[9301]::bigint[], pg_temp.dia(4, '16:00'))$$, 'P0001', 'sin_acceso', 'un negocio que no existe también da sin_acceso');
select is((select estado from public.citas where id = 9920), 'programada', 'B sigue viendo su propia cita');

-- 8. Sin sesión (anon) no se puede ejecutar nada.
set local role anon;
select throws_ok($$select public.crear_cita(9001, 9201, array[9301]::bigint[], pg_temp.dia(4, '16:00'))$$, '42501', null, 'anon no puede crear_cita');
select throws_ok($$select public.reprogramar_cita(9001, 1, pg_temp.dia(4, '16:00'))$$, '42501', null, 'anon no puede reprogramar_cita');
select throws_ok($$select public.cancelar_cita(9001, 1)$$, '42501', null, 'anon no puede cancelar_cita');
select throws_ok($$select privado.validar_horario(9001, pg_temp.dia(4, '16:00'), 60)$$, '42501', null, 'anon no puede usar validar_horario');

reset role;
select * from finish();
rollback;
