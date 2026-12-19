begin;
create extension if not exists pgtap with schema extensions;
select plan(42);

-- Ayudante (solo vive en esta sesión): dia(n, hora) = n días después de hoy a esa
-- hora local de la zona, para que las pruebas no caduquen.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- Dónde se guardan los resultados (jsonb) de las funciones.
create temp table _r (k text primary key, v jsonb);
grant all on _r to authenticated, anon;

-- Preparación. Negocio 9501 (usuario A), 9502 (usuario B) y 9503 (vacío, de A).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9501, 'Negocio A'), (9502, 'Negocio B'), (9503, 'Negocio vacío');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9501, 'dueno'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9503, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9502, 'dueno');
insert into public.servicios (id, negocio_id, nombre, duracion_minutos) overriding system value values
  (9601, 9501, 'Corte', 30),
  (9602, 9501, 'Barba', 30),
  (9603, 9501, 'Alisado', 30),
  (9604, 9501, 'Tinte', 30),
  (9605, 9501, 'Masaje', 30),
  (9611, 9502, 'Servicio B', 30);
-- Promociones: 9701 meta 3, 9702 meta 1 (negocio A) y 9704 meta 1 (negocio B).
insert into public.promociones (id, negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje)
  overriding system value values
  (9701, 9501, 'Meta 3', 3, 'servicioGratis', null),
  (9702, 9501, 'Meta 1', 1, 'servicioGratis', null),
  (9704, 9502, 'De B', 1, 'servicioGratis', null);
-- Clientes (cada uno con su hora para que sus citas no se encimen).
-- 9801 sin ciclo y con promoción; 9802 con ciclo; 9803 promoción y 0 visitas;
-- 9804 sin nada; 9805 una visita sin promoción; 9806 varios servicios.
insert into public.clientes (id, negocio_id, nombre, promocion_id, fidelidad_desde) overriding system value values
  (9801, 9501, 'Cliente 9801', 9701, null),
  (9802, 9501, 'Cliente 9802', 9701, pg_temp.dia(-5, '00:00')),
  (9803, 9501, 'Cliente 9803', 9702, null),
  (9804, 9501, 'Cliente 9804', null, null),
  (9805, 9501, 'Cliente 9805', null, null),
  (9806, 9501, 'Cliente 9806', null, null),
  (9807, 9502, 'Cliente 9807', 9704, null);
-- Citas puestas directo en la tabla. Cada fila: id, cliente, días desde hoy,
-- hora de inicio y estado (duran 1 hora).
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value
  select v.id, 9501, v.cliente, pg_temp.dia(v.n, v.h), pg_temp.dia(v.n, v.h) + interval '1 hour', v.estado
from (values
  (9811, 9801, -10, time '08:00', 'completada'),
  (9812, 9801, -9, time '08:00', 'completada'),
  (9813, 9801, -8, time '08:00', 'completada'),
  (9814, 9801, -7, time '08:00', 'completada'),
  (9815, 9801, -6, time '08:00', 'noAsistio'),
  (9816, 9801, -5, time '08:00', 'programada'),
  (9817, 9801, -4, time '08:00', 'cancelada'),
  (9821, 9802, -6, time '09:00', 'completada'),
  (9822, 9802, -4, time '09:00', 'completada'),
  (9823, 9802, -3, time '09:00', 'completada'),
  (9831, 9803, -3, time '10:00', 'cancelada'),
  (9841, 9805, -3, time '11:00', 'completada'),
  (9851, 9806, -20, time '14:00', 'completada'),
  (9852, 9806, -19, time '14:00', 'completada'),
  (9853, 9806, -18, time '14:00', 'completada'),
  (9854, 9806, -17, time '14:00', 'completada'),
  (9855, 9806, -16, time '14:00', 'completada'),
  (9857, 9806, -15, time '14:00', 'completada'),
  (9856, 9806, -14, time '14:00', 'completada'),
  (9858, 9806, -13, time '14:00', 'cancelada'),
  (9859, 9806, -12, time '14:00', 'noAsistio')
) as v(id, cliente, n, h, estado);
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9861, 9502, 9807, pg_temp.dia(-2, '10:00'), pg_temp.dia(-2, '11:00'), 'completada');
-- Servicios de las citas (orden = posición en la cita).
insert into public.cita_servicios (negocio_id, cita_id, servicio_id, orden, duracion_minutos) values
  (9501, 9811, 9601, 0, 30),
  (9501, 9812, 9601, 0, 30), (9501, 9812, 9602, 1, 30),
  (9501, 9813, 9605, 0, 30),
  (9501, 9814, 9601, 0, 30),
  (9501, 9815, 9601, 0, 30),
  (9501, 9851, 9601, 0, 30), (9501, 9851, 9602, 1, 30),
  (9501, 9852, 9601, 0, 30),
  (9501, 9853, 9602, 0, 30), (9501, 9853, 9603, 1, 30),
  (9501, 9854, 9603, 0, 30), (9501, 9854, 9604, 1, 30),
  (9501, 9855, 9604, 0, 30),
  (9501, 9857, 9601, 0, 30),
  (9501, 9856, 9605, 0, 30),
  (9501, 9858, 9605, 0, 30),
  (9501, 9859, 9605, 0, 30),
  (9502, 9861, 9611, 0, 30);
-- Premios. La cita 9814 y la 9856 reclamaron uno (no suman visita); 9903 y 9902
-- siguen pendientes.
insert into public.premios (id, negocio_id, cliente_id, promocion_id, ganado_el, reclamado_el, cita_reclamo_id)
  overriding system value
  select v.id, 9501, v.cliente, 9701, pg_temp.dia(v.n, '12:00'),
         case when v.reclamo is null then null else pg_temp.dia(v.m, '08:00') end, v.reclamo
from (values
  (9904, 9801, -12, -7, 9814),
  (9903, 9801, -11, 0, null),
  (9901, 9806, -30, -14, 9856),
  (9902, 9806, -29, 0, null)
) as v(id, cliente, n, m, reclamo);

-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

insert into _r select 'vis', public.visitas_por_cliente(9501);
insert into _r select 'r9801', public.resumen_fidelidad(9501, 9801);
insert into _r select 'r9802', public.resumen_fidelidad(9501, 9802);
insert into _r select 'r9803', public.resumen_fidelidad(9501, 9803);
insert into _r select 'r9805', public.resumen_fidelidad(9501, 9805);
insert into _r select 'r9806', public.resumen_fidelidad(9501, 9806);
insert into _r select 'nadie', public.resumen_fidelidad(9501, 99999);
insert into _r select 'ajeno', public.resumen_fidelidad(9501, 9807);
insert into _r select 'vacio', public.visitas_por_cliente(9503);

-- 1. visitas_por_cliente.
select is(jsonb_typeof((select v from _r where k = 'vis')), 'array', 'devuelve un arreglo');
select is((select v from _r where k = 'vis'), '[{"cliente_id": 9801, "visitas": 3, "meta": 3}, {"cliente_id": 9802, "visitas": 2, "meta": 3}, {"cliente_id": 9803, "visitas": 0, "meta": 1}, {"cliente_id": 9805, "visitas": 1, "meta": null}, {"cliente_id": 9806, "visitas": 6, "meta": null}]'::jsonb, 'lista completa: solo con visitas o con promoción, ordenada por cliente');
select is((select e ->> 'visitas' from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id') = '9801'), '3', 'sin ciclo: cuentan las completadas, sin la de reclamo, no asistió, programada ni cancelada');
select is((select e ->> 'visitas' from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id') = '9802'), '2', 'con ciclo: la cita anterior a fidelidad_desde no cuenta');
select is((select e from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id') = '9803'), '{"cliente_id": 9803, "visitas": 0, "meta": 1}'::jsonb, 'con promoción y 0 visitas aparece con 0');
select is((select count(*) from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id') = '9804'), 0::bigint, 'un cliente sin nada no aparece');
select ok((select (e -> 'meta') = 'null'::jsonb from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id') = '9805'), 'sin promoción la meta es null');
select is((select count(*) from public.clientes c where c.negocio_id = 9501 and privado.contar_visitas(9501, c.id) is distinct from coalesce((select (e ->> 'visitas')::integer from _r, jsonb_array_elements(v) e where k = 'vis' and (e ->> 'cliente_id')::bigint = c.id), 0)), 0::bigint, 'coincide con privado.contar_visitas para todos los clientes');

-- 2. resumen_fidelidad del cliente 9801 (sin ciclo, con promoción, 1 pendiente).
select is((select v ->> 'visitas' from _r where k = 'r9801'), '3', 'resumen 9801: 3 visitas');
select is((select (v ->> 'ultima_visita')::timestamptz from _r where k = 'r9801'), pg_temp.dia(-7, '08:00'), 'la última visita incluye la cita de reclamo');
select ok((select (v -> 'contando_desde') = 'null'::jsonb from _r where k = 'r9801'), 'sin reinicio: contando_desde es null');
select is((select array(select f -> 'servicio' ->> 'nombre' from _r, jsonb_array_elements(v -> 'favoritos') f where k = 'r9801')), array['Corte', 'Barba', 'Masaje'], 'favoritos por veces y, en empate, por nombre; no cuentan no asistió');
select is((select array(select (f ->> 'veces')::integer from _r, jsonb_array_elements(v -> 'favoritos') f where k = 'r9801')), array[3, 1, 1], 'veces de cada favorito (la cita con dos servicios cuenta ambos)');
select is((select v -> 'promocion' ->> 'nombre' from _r where k = 'r9801'), 'Meta 3', 'incluye la promoción del cliente');
select is((select v ->> 'premios_pendientes' from _r where k = 'r9801'), '1', 'cuenta solo los premios sin reclamar');
select is((select (v ->> 'visitas')::integer from _r where k = 'r9801'), privado.contar_visitas(9501, 9801), 'las visitas coinciden con privado.contar_visitas');

-- 3. Cliente 9802 (con ciclo).
select is((select v ->> 'visitas' from _r where k = 'r9802'), '2', 'resumen 9802: la cita anterior al ciclo no cuenta');
select is((select (v ->> 'contando_desde')::timestamptz from _r where k = 'r9802'), pg_temp.dia(-5, '00:00'), 'contando_desde es el inicio del ciclo');
select is((select (v ->> 'ultima_visita')::timestamptz from _r where k = 'r9802'), pg_temp.dia(-3, '09:00'), 'la última visita es la más reciente completada');
select is((select v -> 'favoritos' from _r where k = 'r9802'), '[]'::jsonb, 'sin servicios en sus citas: favoritos vacío');

-- 4. Cliente 9803 (promoción y ninguna visita) y 9805 (sin promoción).
select is((select v ->> 'visitas' from _r where k = 'r9803'), '0', 'resumen 9803: 0 visitas');
select ok((select (v -> 'ultima_visita') = 'null'::jsonb from _r where k = 'r9803'), 'sin citas completadas: ultima_visita es null');
select is((select (v -> 'promocion' ->> 'visitas_necesarias')::integer from _r where k = 'r9803'), 1, 'la promoción trae sus datos');
select ok((select (v -> 'promocion') = 'null'::jsonb from _r where k = 'r9805'), 'sin promoción: promocion es null');
select is((select v ->> 'premios_pendientes' from _r where k = 'r9805'), '0', 'sin premios: 0 pendientes');

-- 5. Cliente 9806: varios servicios, empates y máximo 3.
select is((select v ->> 'visitas' from _r where k = 'r9806'), '6', 'resumen 9806: 6 visitas, sin la cita de reclamo');
select is((select array(select f -> 'servicio' ->> 'nombre' from _r, jsonb_array_elements(v -> 'favoritos') f where k = 'r9806')), array['Corte', 'Alisado', 'Barba'], 'orden por veces y luego nombre; Tinte empata pero queda fuera');
select is((select array(select (f ->> 'veces')::integer from _r, jsonb_array_elements(v -> 'favoritos') f where k = 'r9806')), array[3, 2, 2], 'veces de los favoritos');
select is((select jsonb_array_length(v -> 'favoritos') from _r where k = 'r9806'), 3, 'hasta 3 favoritos');
select is((select v -> 'favoritos' -> 0 -> 'servicio' ->> 'id' from _r where k = 'r9806'), '9601', 'el favorito trae la fila completa del servicio');
select is((select (v ->> 'ultima_visita')::timestamptz from _r where k = 'r9806'), pg_temp.dia(-14, '14:00'), 'la última visita es la de la cita de reclamo (todo el historial)');
select is((select v ->> 'premios_pendientes' from _r where k = 'r9806'), '1', 'un premio pendiente y uno reclamado');

-- 6. Cliente inexistente, de otro negocio y negocio vacío.
select is((select v from _r where k = 'nadie'), '{"visitas": 0, "ultima_visita": null, "contando_desde": null, "favoritos": [], "promocion": null, "premios_pendientes": 0}'::jsonb, 'un cliente que no existe da ceros, nulos y listas vacías');
select is((select v from _r where k = 'ajeno'), '{"visitas": 0, "ultima_visita": null, "contando_desde": null, "favoritos": [], "promocion": null, "premios_pendientes": 0}'::jsonb, 'un cliente de otro negocio también');
select is((select v from _r where k = 'vacio'), '[]'::jsonb, 'un negocio sin datos devuelve []');

-- 7. El usuario B no puede usar las funciones sobre el negocio A.
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select public.visitas_por_cliente(9501)$$, 'P0001', 'sin_acceso', 'B no puede leer las visitas de A');
select throws_ok($$select public.resumen_fidelidad(9501, 9801)$$, 'P0001', 'sin_acceso', 'B no puede leer el resumen de un cliente de A');
select throws_ok($$select public.resumen_fidelidad(9999, 9801)$$, 'P0001', 'sin_acceso', 'un negocio que no existe también da sin_acceso');
select is(public.visitas_por_cliente(9502), '[{"cliente_id": 9807, "visitas": 1, "meta": 1}]'::jsonb, 'B sí lee las visitas de su negocio');
select is((select public.resumen_fidelidad(9502, 9807) -> 'favoritos' -> 0 -> 'servicio' ->> 'nombre'), 'Servicio B', 'B sí lee el resumen de su cliente');

-- 8. Sin sesión (anon) no se puede ejecutar nada.
set local role anon;
select throws_ok($$select public.visitas_por_cliente(9501)$$, '42501', null, 'anon no puede usar visitas_por_cliente');
select throws_ok($$select public.resumen_fidelidad(9501, 9801)$$, '42501', null, 'anon no puede usar resumen_fidelidad');

reset role;
select * from finish();
rollback;
