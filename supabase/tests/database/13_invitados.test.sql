begin;
create extension if not exists pgtap with schema extensions;
select plan(49);

-- Ayudantes (solo viven en esta sesión). Todas las fechas son relativas a now()
-- y se calculan en la zona horaria del negocio, para que las pruebas no caduquen.
-- dia(n, hora): n días después de hoy (hora local de la zona) a esa hora.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- Dónde se guardan los ids (_r) y los premios en jsonb (_j) que devuelven las funciones.
create temp table _r (k text primary key, v bigint);
grant all on _r to authenticated, anon;
create temp table _j (k text primary key, v jsonb);
grant all on _j to authenticated, anon;
-- El detalle (texto en español) del error que da una consulta.
create function pg_temp.detalle(consulta text) returns text language plpgsql as $f$
declare
  d text;
begin
  execute consulta;
  return 'sin error';
exception when others then
  get stacked diagnostics d = pg_exception_detail;
  return d;
end;
$f$;

-- Preparación. Negocio 9001 (usuario A, jornada 9:00 a 18:00 todos los días),
-- negocio 9002 (usuario B) y negocios vacíos 9003 a 9005 de A (para importar).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B'),
  (9003, 'Negocio 9003'), (9004, 'Negocio 9004'), (9005, 'Negocio 9005');
insert into public.miembros (usuario_id, negocio_id, rol)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', n, 'dueno'
  from unnest(array[9001, 9003, 9004, 9005]) as n;
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno');
insert into public.servicios (id, negocio_id, nombre, duracion_minutos, precio)
  overriding system value values (9301, 9001, 'Corte', 60, 100.00);
insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  select 9001, d, 540, 1080 from generate_series(1, 7) d;
-- Promoción de meta 5. Clientes 9201 y 9202 (negocio A) y 9203 (negocio B).
insert into public.promociones (id, negocio_id, nombre, visitas_necesarias, tipo_premio)
  overriding system value values (9101, 9001, 'Meta 5', 5, 'servicioGratis');
insert into public.clientes (id, negocio_id, nombre, promocion_id, fidelidad_desde) overriding system value values
  (9201, 9001, 'Juan Lopez', 9101, pg_temp.dia(-30, '00:00')),
  (9202, 9001, 'Cliente nuevo', 9101, pg_temp.dia(-30, '00:00')),
  (9203, 9002, 'Cliente de B', null, null);
-- Citas puestas directo en la tabla (las pasadas no se pueden crear con la función).
-- 9401 a 9404: cuatro visitas de Juan. 9411 a 9416: invitados del negocio A
-- (9411, 9412, 9413, 9415, 9416 completadas; 9414, 9418 y 9419 programadas).
-- 9420: invitado del negocio B.
insert into public.citas (id, negocio_id, cliente_id, invitado_nombre, inicio, fin, estado) overriding system value
  select v.id, v.negocio, v.cliente, v.invitado, pg_temp.dia(v.n, v.h), pg_temp.dia(v.n, v.h) + interval '1 hour', v.estado
from (values
  (9401, 9001, 9201::bigint, null::text, -10, time '08:00', 'completada'),
  (9402, 9001, 9201, null, -9, time '08:00', 'completada'),
  (9403, 9001, 9201, null, -8, time '08:00', 'completada'),
  (9404, 9001, 9201, null, -7, time '08:00', 'completada'),
  (9411, 9001, null, 'Invitado 1', -6, time '10:00', 'completada'),
  (9412, 9001, null, 'Invitado 2', -5, time '10:00', 'completada'),
  (9413, 9001, null, 'Invitado 3', -4, time '10:00', 'completada'),
  (9414, 9001, null, 'Invitado 4', -3, time '10:00', 'programada'),
  (9415, 9001, null, 'Invitado 5', -2, time '10:00', 'completada'),
  (9416, 9001, null, 'Invitado 6', -1, time '10:00', 'completada'),
  (9418, 9001, null, 'Invitado 8', -6, time '12:00', 'programada'),
  (9419, 9001, null, 'Invitado 9', -5, time '12:00', 'programada'),
  (9420, 9002, null, 'Invitado de B', -2, time '10:00', 'completada')
) as v(id, negocio, cliente, invitado, n, h, estado);

-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. Crear citas de invitado.
select lives_ok($$insert into _r select 'i1', public.crear_cita(9001, null, array[9301]::bigint[], pg_temp.dia(1, '10:00'), null, '{}', '  Maria Perez  ')$$, 'crear_cita de invitado devuelve un id');
select is((select invitado_nombre from public.citas where id = (select v from _r where k = 'i1')), 'Maria Perez', 'el nombre del invitado se limpia con trim');
select ok((select cliente_id is null from public.citas where id = (select v from _r where k = 'i1')), 'la cita de invitado no tiene cliente');
select is((select count(*) from public.cita_servicios where cita_id = (select v from _r where k = 'i1')), 1::bigint, 'la cita de invitado guarda sus servicios');
select lives_ok($$insert into _r select 'c1', public.crear_cita(9001, 9202, array[9301]::bigint[], pg_temp.dia(1, '12:00'))$$, 'crear_cita con cliente sigue funcionando');
select ok((select invitado_nombre is null from public.citas where id = (select v from _r where k = 'c1')), 'la cita con cliente no guarda nombre de invitado');
select throws_ok($$select public.crear_cita(9001, 9202, array[9301]::bigint[], pg_temp.dia(1, '14:00'), null, '{}', 'Ana')$$, 'P0001', 'cliente_o_invitado', 'rechaza cliente e invitado a la vez');
select throws_ok($$select public.crear_cita(9001, null, array[9301]::bigint[], pg_temp.dia(1, '14:00'))$$, 'P0001', 'cliente_o_invitado', 'rechaza ni cliente ni invitado');
select throws_ok($$select public.crear_cita(9001, null, array[9301]::bigint[], pg_temp.dia(1, '14:00'), null, '{}', '   ')$$, 'P0001', 'invitado_sin_nombre', 'rechaza un nombre en blanco');
select is(pg_temp.detalle($$select public.crear_cita(9001, null, array[9301]::bigint[], pg_temp.dia(1, '14:00'), null, '{}', '   ')$$), 'Escribe el nombre del invitado.', 'nombre en blanco: texto en español');
select throws_ok($$select public.crear_cita(9002, null, array[9301]::bigint[], pg_temp.dia(1, '14:00'), null, '{}', 'Ana')$$, 'P0001', 'sin_acceso', 'A no puede crear citas de invitado en el negocio de B');
select throws_ok($$insert into public.citas (negocio_id, inicio, fin) values (9001, pg_temp.dia(3, '10:00'), pg_temp.dia(3, '11:00'))$$, '23514', null, 'la tabla rechaza una cita sin cliente ni invitado');
select throws_ok($$insert into public.citas (negocio_id, invitado_nombre, inicio, fin) values (9001, '  ', pg_temp.dia(3, '10:00'), pg_temp.dia(3, '11:00'))$$, '23514', null, 'la tabla rechaza un nombre de invitado en blanco');

-- 2. Marcar el estado de una cita de invitado: sin premios.
select lives_ok($$insert into _j select 'm1', coalesce(public.marcar_estado(9001, 9418, 'completada'), 'null'::jsonb)$$, 'completar una cita de invitado');
select is((select v from _j where k = 'm1'), 'null'::jsonb, 'no devuelve premio');
select is((select estado from public.citas where id = 9418), 'completada', 'la cita queda completada');
select is((select count(*) from public.premios where negocio_id = 9001), 0::bigint, 'no se creó ningún premio');
select throws_ok($$select public.marcar_estado(9001, 9419, 'completada', true)$$, 'P0001', 'invitado_sin_premios', 'usar premio en un invitado falla');
select is((select estado from public.citas where id = 9419), 'programada', 'tras el error la cita no cambió');
select lives_ok($$select public.marcar_estado(9001, 9418, 'noAsistio')$$, 'pasar de completada a no asistió en un invitado');
select is((select estado from public.citas where id = 9418), 'noAsistio', 'la cita queda como no asistió');

-- 3. Ligar una cita de invitado a un cliente: rechazos.
select throws_ok($$select public.ligar_cita_invitado(9001, 9414, 9201)$$, 'P0001', 'cita_no_completada', 'rechaza una cita programada');
select throws_ok($$select public.ligar_cita_invitado(9001, 9401, 9202)$$, 'P0001', 'cita_ya_ligada', 'rechaza una cita que ya tiene cliente');
select throws_ok($$select public.ligar_cita_invitado(9001, 9415, 9203)$$, 'P0001', 'cliente_no_existe', 'rechaza un cliente de otro negocio');
select throws_ok($$select public.ligar_cita_invitado(9001, 9415, 999999)$$, 'P0001', 'cliente_no_existe', 'rechaza un cliente que no existe');
select throws_ok($$select public.ligar_cita_invitado(9001, 9420, 9201)$$, 'P0001', 'cita_no_existe', 'rechaza una cita de otro negocio');
select throws_ok($$select public.ligar_cita_invitado(9001, 999999, 9201)$$, 'P0001', 'cita_no_existe', 'rechaza una cita que no existe');
select throws_ok($$select public.ligar_cita_invitado(9002, 9420, 9203)$$, 'P0001', 'sin_acceso', 'A no puede ligar citas del negocio de B');
select is((select count(*) from public.citas where id in (9411, 9412, 9413, 9415, 9416) and cliente_id is null), 5::bigint, 'tras los rechazos nada cambió');

-- 4. Ligar: cliente nuevo (la cita cuenta como su primera visita).
select is(privado.contar_visitas(9001, 9202), 0, 'el cliente nuevo empieza con 0 visitas');
select lives_ok($$insert into _j select 'l1', coalesce(public.ligar_cita_invitado(9001, 9415, 9202), 'null'::jsonb)$$, 'ligar la cita 9415 al cliente nuevo');
select is((select v from _j where k = 'l1'), 'null'::jsonb, 'una visita de cinco no gana premio');
select is((select cliente_id from public.citas where id = 9415), 9202::bigint, 'la cita queda ligada al cliente');
select ok((select invitado_nombre is null from public.citas where id = 9415), 'la cita ligada ya no tiene nombre de invitado');
select is(privado.contar_visitas(9001, 9202), 1, 'la cita ligada cuenta como 1 visita');
select is((select count(*) from public.citas where id in (9411, 9412, 9413, 9416) and cliente_id is null and invitado_nombre is not null), 4::bigint, 'solo cambió la cita indicada: las otras siguen de invitado');
select throws_ok($$select public.ligar_cita_invitado(9001, 9415, 9201)$$, 'P0001', 'cita_ya_ligada', 'no se puede ligar dos veces');

-- 5. Ligar a un cliente con 4 visitas y meta 5: gana el premio.
select is(privado.contar_visitas(9001, 9201), 4, 'Juan tiene 4 visitas');
select lives_ok($$insert into _j select 'l2', coalesce(public.ligar_cita_invitado(9001, 9416, 9201), 'null'::jsonb)$$, 'ligar la cita 9416 a Juan');
select is((select (v ->> 'cita_ganada_id')::bigint from _j where k = 'l2'), 9416::bigint, 'devuelve el premio ganado por la cita ligada');
select is((select count(*) from public.premios where negocio_id = 9001 and cliente_id = 9201), 1::bigint, 'Juan tiene un premio');
select is((select fidelidad_desde from public.clientes where id = 9201), (select fin from public.citas where id = 9416), 'el ciclo reinicia al fin de la cita ligada');
select throws_ok($$select public.reclamar_premio(9001, (select id from public.premios where cliente_id = 9201), 9412)$$, 'P0001', 'cita_de_otro_cliente', 'una cita de invitado no sirve para reclamar un premio');

-- 6. Importar un respaldo con citas de invitado.
select lives_ok($$select public.importar_respaldo(9003, '{
 "clientes": [{"id": 880201, "nombre": "Ana", "telefono": null, "cumpleanos": null, "notas": null, "fidelidad_desde": null, "promocion_id": null, "creada_en": "2026-01-02T00:00:00.000Z"}],
 "citas": [
  {"id": 880301, "cliente_id": 880201, "invitado_nombre": null, "inicio": "2026-11-01T16:00:00.000Z", "fin": "2026-11-01T17:00:00.000Z", "estado": "completada", "notas": null},
  {"id": 880302, "cliente_id": null, "invitado_nombre": "Rosa", "inicio": "2026-11-01T18:00:00.000Z", "fin": "2026-11-01T19:00:00.000Z", "estado": "completada", "notas": null}]
}'::jsonb)$$, 'importar un respaldo con una cita de invitado');
select is((select invitado_nombre from public.citas where negocio_id = 9003 and cliente_id is null), 'Rosa', 'la cita de invitado se importó con su nombre');
select is((select count(*) from public.citas where negocio_id = 9003), 2::bigint, 'se importaron las dos citas');
select throws_ok($$select public.importar_respaldo(9004, '{
 "citas": [{"id": 880301, "cliente_id": null, "inicio": "2026-11-01T16:00:00.000Z", "fin": "2026-11-01T17:00:00.000Z", "estado": "completada", "notas": null}]
}'::jsonb)$$, 'P0001', 'respaldo_danado', 'una cita sin cliente ni nombre de invitado es un respaldo dañado');
select throws_ok($$select public.importar_respaldo(9005, '{
 "citas": [{"id": 880301, "cliente_id": null, "invitado_nombre": "  ", "inicio": "2026-11-01T16:00:00.000Z", "fin": "2026-11-01T17:00:00.000Z", "estado": "completada", "notas": null}]
}'::jsonb)$$, 'P0001', 'respaldo_danado', 'un nombre de invitado en blanco es un respaldo dañado');

-- 7. Sin sesión (anon) no se puede ligar.
set local role anon;
select throws_ok($$select public.ligar_cita_invitado(9001, 9411, 9201)$$, '42501', null, 'anon no puede ligar_cita_invitado');

reset role;
select * from finish();
rollback;
