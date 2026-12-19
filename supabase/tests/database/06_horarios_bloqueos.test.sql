begin;
create extension if not exists pgtap with schema extensions;
select plan(67);

-- Ayudantes (solo viven en esta sesión). Fechas relativas a now() en la zona dada.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- Fecha local de hoy más n días.
create function pg_temp.fecha(n integer, zona text default 'America/Mexico_City')
returns date language sql stable as $f$
  select (now() at time zone zona)::date + n
$f$;
-- Los 7 días con el mismo horario; con dia_malo (1 a 7) ese día queda con fin = inicio y abierto.
create function pg_temp.horarios(ini integer, fin integer, abierto boolean default true, dia_malo integer default null)
returns jsonb language sql stable as $f$
  select jsonb_agg(jsonb_build_object(
    'dia_semana', d, 'hora_inicio_minutos', ini,
    'hora_fin_minutos', case when d = dia_malo then ini else fin end,
    'abierto', case when d = dia_malo then true else abierto end) order by d)
  from generate_series(1, 7) d
$f$;
create temp table _r (k text primary key, v bigint);
grant all on _r to authenticated, anon;

-- Preparación: negocio 9001 (usuario A, hora de Ciudad de México), negocio 9002
-- (usuario B) y negocio 9003 (usuario A, hora de Nueva York).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre, zona_horaria) overriding system value values
  (9001, 'Negocio A', 'America/Mexico_City'),
  (9002, 'Negocio B', 'America/Mexico_City'),
  (9003, 'Negocio NY', 'America/New_York');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9001, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9003, 'dueno');
-- Un horario previo (lunes) para comprobar que se actualiza y no se duplica.
insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  values (9001, 1, 100, 200);

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. guardar_horarios: los 7 días se guardan (y el lunes previo se actualiza).
select lives_ok($$select public.guardar_horarios(9001, pg_temp.horarios(540, 1080))$$, 'guardar_horarios con los 7 días');
select is((select count(*) from public.horarios_base where negocio_id = 9001), 7::bigint, 'quedan 7 filas (el lunes no se duplicó)');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 540 and hora_fin_minutos = 1080 and abierto), 7::bigint, 'los 7 días tienen el horario nuevo');
select lives_ok($$select public.guardar_horarios(9001, (select jsonb_agg(case when (e.value ->> 'dia_semana')::int = 7 then jsonb_build_object('dia_semana', 7, 'hora_inicio_minutos', 0, 'hora_fin_minutos', 0, 'abierto', false) else e.value end) from jsonb_array_elements(pg_temp.horarios(600, 1200)) e))$$, 'un día cerrado puede llevar horas iguales');
select is((select abierto from public.horarios_base where negocio_id = 9001 and dia_semana = 7), false, 'el domingo quedó cerrado');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 600 and hora_fin_minutos = 1200), 6::bigint, 'los otros 6 días se actualizaron');

-- 2. Un día inválido hace que no se guarde ninguno.
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1020, true, 4))$$, 'P0001', 'horario_invalido', 'falla si un día abierto tiene fin <= inicio');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 480), 0::bigint, 'no se guardó ningún día del intento inválido');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 600 and hora_fin_minutos = 1200), 6::bigint, 'los horarios anteriores siguen igual');
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1020) - 0)$$, 'P0001', 'horario_invalido', 'falla con menos de 7 días');
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1020) || pg_temp.horarios(480, 1020))$$, 'P0001', 'horario_invalido', 'falla con más de 7 días');
select throws_ok($$select public.guardar_horarios(9001, jsonb_set(pg_temp.horarios(480, 1020), '{6,dia_semana}', '1'))$$, 'P0001', 'horario_invalido', 'falla con un día repetido');
select throws_ok($$select public.guardar_horarios(9001, jsonb_set(pg_temp.horarios(480, 1020), '{6,dia_semana}', '8'))$$, 'P0001', 'horario_invalido', 'falla con un día fuera de 1 a 7');
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1500))$$, 'P0001', 'horario_invalido', 'falla con minutos fuera de 0 a 1440');
select throws_ok($$select public.guardar_horarios(9001, jsonb_set(pg_temp.horarios(480, 1020), '{0,abierto}', '"si"'))$$, 'P0001', 'horario_invalido', 'falla con un campo de tipo equivocado');
select throws_ok($$select public.guardar_horarios(9001, jsonb_set(pg_temp.horarios(480, 1020), '{0,dia_semana}', '"x"'))$$, 'P0001', 'horario_invalido', 'falla con un día en texto');
select throws_ok($$select public.guardar_horarios(9001, jsonb_set(pg_temp.horarios(480, 1020), '{0,hora_fin_minutos}', '1020.5'))$$, 'P0001', 'horario_invalido', 'falla con minutos decimales');
select throws_ok($$select public.guardar_horarios(9001, '{"a": 1}'::jsonb)$$, 'P0001', 'horario_invalido', 'falla si no es un arreglo');
select throws_ok($$select public.guardar_horarios(9001, null)$$, 'P0001', 'horario_invalido', 'falla si es null');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 480), 0::bigint, 'tras todos los intentos inválidos no cambió nada');

-- 3. Bloqueo suelto.
select lives_ok($$insert into _r select 'b1', public.crear_bloqueo(9001, pg_temp.dia(3, '13:00'), pg_temp.dia(3, '14:30'), false, '  Comida  ')$$, 'crear_bloqueo suelto');
select is((select inicio from public.bloqueos where id = (select v from _r where k = 'b1')), pg_temp.dia(3, '13:00'), 'el bloqueo guarda el inicio');
select is((select fin from public.bloqueos where id = (select v from _r where k = 'b1')), pg_temp.dia(3, '14:30'), 'el bloqueo guarda el fin');
select is((select motivo from public.bloqueos where id = (select v from _r where k = 'b1')), 'Comida', 'el motivo se limpia con trim');
select is((select todo_el_dia from public.bloqueos where id = (select v from _r where k = 'b1')), false, 'no es de todo el día');
select is((select serie_id from public.bloqueos where id = (select v from _r where k = 'b1')), null, 'un bloqueo suelto no tiene serie');
select lives_ok($$insert into _r select 'b2', public.crear_bloqueo(9001, pg_temp.dia(5, '09:00'), pg_temp.dia(7, '18:00'))$$, 'crear_bloqueo de varios días');
select is((select motivo from public.bloqueos where id = (select v from _r where k = 'b2')), null, 'sin motivo queda null');
select throws_ok($$select public.crear_bloqueo(9001, pg_temp.dia(3, '14:00'), pg_temp.dia(3, '14:00'))$$, 'P0001', 'bloqueo_fin_invalido', 'falla si el fin es igual al inicio');
select throws_ok($$select public.crear_bloqueo(9001, pg_temp.dia(3, '14:00'), pg_temp.dia(3, '13:00'))$$, 'P0001', 'bloqueo_fin_invalido', 'falla si el fin es antes del inicio');
select throws_ok($$select public.crear_bloqueo(9001, null, pg_temp.dia(3, '13:00'))$$, 'P0001', 'bloqueo_invalido', 'falla si falta el inicio');
select is((select count(*) from public.bloqueos where negocio_id = 9001), 2::bigint, 'los bloqueos inválidos no dejaron nada');

-- 4. Bloqueo de todo el día: medianoche a medianoche en la zona del negocio.
select lives_ok($$insert into _r select 'b3', public.crear_bloqueo(9003, pg_temp.dia(3, '15:00', 'America/New_York'), pg_temp.dia(4, '22:00', 'America/New_York'), true, 'Vacaciones')$$, 'crear_bloqueo de todo el día (Nueva York)');
select is((select inicio from public.bloqueos where id = (select v from _r where k = 'b3')), pg_temp.dia(3, '00:00', 'America/New_York'), 'empieza a la medianoche local del primer día');
select is((select fin from public.bloqueos where id = (select v from _r where k = 'b3')), pg_temp.dia(5, '00:00', 'America/New_York'), 'termina a la medianoche local del día siguiente al último');
select is((select todo_el_dia from public.bloqueos where id = (select v from _r where k = 'b3')), true, 'queda marcado de todo el día');
select lives_ok($$insert into _r select 'b4', public.crear_bloqueo(9003, pg_temp.dia(2, '08:00', 'America/New_York'), pg_temp.dia(2, '08:00', 'America/New_York'), true)$$, 'todo el día con inicio y fin el mismo día');
select is((select fin from public.bloqueos where id = (select v from _r where k = 'b4')), pg_temp.dia(3, '00:00', 'America/New_York'), 'ese bloqueo dura hasta la medianoche siguiente');

-- 5. Serie repetida: lunes y miércoles durante 2 semanas y media.
select lives_ok($$insert into _r select 's1', public.crear_bloqueos_serie(9001, pg_temp.fecha(1), pg_temp.fecha(18), array[1, 3], 600, 660, ' Gimnasio ')$$, 'crear_bloqueos_serie');
select is((select v from _r where k = 's1'), (select count(*) from generate_series(pg_temp.fecha(1)::timestamp, pg_temp.fecha(18)::timestamp, interval '1 day') g where extract(isodow from g) in (1, 3)), 'devuelve cuántos bloqueos creó');
select is((select count(distinct serie_id) from public.bloqueos where motivo = 'Gimnasio'), 1::bigint, 'todos comparten el mismo serie_id');
select is((select count(*) from public.bloqueos where motivo = 'Gimnasio' and serie_id is not null), (select v from _r where k = 's1'), 'todos tienen serie_id');
select is((select count(*) from public.bloqueos where motivo = 'Gimnasio' and (inicio at time zone 'America/Mexico_City')::time = '10:00' and (fin at time zone 'America/Mexico_City')::time = '11:00' and extract(isodow from inicio at time zone 'America/Mexico_City') in (1, 3)), (select v from _r where k = 's1'), 'cada uno es de 10:00 a 11:00 hora del negocio, lunes o miércoles');
select is((select min((inicio at time zone 'America/Mexico_City')::date) >= pg_temp.fecha(1) and max((inicio at time zone 'America/Mexico_City')::date) <= pg_temp.fecha(18) from public.bloqueos where motivo = 'Gimnasio'), true, 'todos caen dentro del rango pedido');
select lives_ok($$insert into _r select 's2', public.crear_bloqueos_serie(9001, pg_temp.fecha(40), pg_temp.fecha(40), array[1, 2, 3, 4, 5, 6, 7], 1080, 1440)$$, 'serie de un día que termina a medianoche');
select is((select (fin at time zone 'America/Mexico_City') from public.bloqueos where serie_id is not null and motivo is null and inicio >= pg_temp.dia(40, '00:00')), (pg_temp.fecha(41))::timestamp, 'el fin de 1440 minutos es la medianoche siguiente');
select lives_ok($$insert into _r select 's3', public.crear_bloqueos_serie(9001, pg_temp.fecha(50), pg_temp.fecha(50), array[((extract(isodow from pg_temp.fecha(50))::int) % 7) + 1], 600, 660)$$, 'serie sin ningún día coincidente');
select is((select v from _r where k = 's3'), 0::bigint, 'devuelve 0 si ningún día coincide');
select is((select count(*) from public.bloqueos where inicio >= pg_temp.dia(49, '00:00') and inicio < pg_temp.dia(51, '00:00')), 0::bigint, 'y no crea nada');

-- 6. Series inválidas: no dejan nada.
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(70), array[]::integer[], 600, 660, 'Inválido')$$, 'P0001', 'bloqueo_sin_dias', 'falla sin días de la semana');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(70), array[1], 660, 660, 'Inválido')$$, 'P0001', 'bloqueo_hora_fin_invalida', 'falla si la hora de fin no es después de la de inicio');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(70), pg_temp.fecha(60), array[1], 600, 660, 'Inválido')$$, 'P0001', 'bloqueo_fechas_invalidas', 'falla si "hasta" es antes de "desde"');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(60 + 366), array[1], 600, 660, 'Inválido')$$, 'P0001', 'bloqueo_serie_muy_larga', 'falla si pasa de 1 año');
select lives_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), (pg_temp.fecha(60) + interval '1 year')::date, array[1], 600, 660, 'Un año justo')$$, 'un año justo sí se permite');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(70), array[1], -5, 660, 'Inválido')$$, 'P0001', 'bloqueo_invalido', 'falla con minutos fuera de rango');
select is((select count(*) from public.bloqueos where motivo = 'Inválido'), 0::bigint, 'ninguna serie inválida dejó bloqueos');

-- 7. Borrar bloqueos es un delete normal (RLS).
select lives_ok($$delete from public.bloqueos where id = (select v from _r where k = 'b1')$$, 'borrar un bloqueo suelto');
select is((select count(*) from public.bloqueos where id = (select v from _r where k = 'b1')), 0::bigint, 'el bloqueo ya no existe');
select lives_ok($$delete from public.bloqueos where serie_id = (select serie_id from public.bloqueos where motivo = 'Gimnasio' limit 1)$$, 'borrar toda una serie');
select is((select count(*) from public.bloqueos where motivo = 'Gimnasio'), 0::bigint, 'la serie ya no existe');

-- 8. El usuario B no puede usar las funciones sobre el negocio A.
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1020))$$, 'P0001', 'sin_acceso', 'B no puede guardar horarios de A');
select throws_ok($$select public.crear_bloqueo(9001, pg_temp.dia(8, '10:00'), pg_temp.dia(8, '11:00'))$$, 'P0001', 'sin_acceso', 'B no puede crear bloqueos en A');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(70), array[1], 600, 660)$$, 'P0001', 'sin_acceso', 'B no puede crear series de bloqueos en A');
select is((select count(*) from public.horarios_base where negocio_id = 9001 and hora_inicio_minutos = 480), 0::bigint, 'y no cambió nada');

-- 9. Sin sesión (anon) no se puede ejecutar nada.
set local role anon;
select throws_ok($$select public.guardar_horarios(9001, pg_temp.horarios(480, 1020))$$, '42501', null, 'anon no puede guardar_horarios');
select throws_ok($$select public.crear_bloqueo(9001, pg_temp.dia(8, '10:00'), pg_temp.dia(8, '11:00'))$$, '42501', null, 'anon no puede crear_bloqueo');
select throws_ok($$select public.crear_bloqueos_serie(9001, pg_temp.fecha(60), pg_temp.fecha(70), array[1], 600, 660)$$, '42501', null, 'anon no puede crear_bloqueos_serie');

reset role;
select * from finish();
rollback;
