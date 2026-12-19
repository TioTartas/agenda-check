begin;
create extension if not exists pgtap with schema extensions;
select plan(113);

-- Ayudantes (solo viven en esta sesión). Todas las fechas son relativas a now()
-- y se calculan en la zona horaria del negocio, para que las pruebas no caduquen.
-- dia(n, hora): n días después de hoy (hora local de la zona) a esa hora.
create function pg_temp.dia(n integer, h time, zona text default 'America/Mexico_City')
returns timestamptz language sql stable as $f$
  select (((now() at time zone zona)::date + n) + h) at time zone zona
$f$;
-- Dónde se guardan los ids que devuelven las funciones.
create temp table _r (k text primary key, v bigint);
grant all on _r to authenticated, anon;

-- Preparación. Negocio 9001 (usuario A) y negocio 9002 (usuario B).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B');
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 9001, 'dueno'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno');
-- Promociones: 9111 y 9112 con meta 20 (se editan), 9113 meta 3, 9114 de B,
-- 9115 inactiva, 9116 meta 2.
insert into public.promociones (id, negocio_id, nombre, visitas_necesarias, tipo_premio, descuento_porcentaje, activa)
  overriding system value values
  (9111, 9001, 'E1', 20, 'servicioGratis', null, true),
  (9112, 9001, 'E2', 20, 'servicioGratis', null, true),
  (9113, 9001, 'Meta 3', 3, 'servicioGratis', null, true),
  (9114, 9002, 'De B', 1, 'servicioGratis', null, true),
  (9115, 9001, 'Inactiva', 1, 'servicioGratis', null, false),
  (9116, 9001, 'Meta 2', 2, 'descuento', 30, true);
insert into public.clientes (id, negocio_id, nombre, promocion_id, fidelidad_desde) overriding system value values
  (9301, 9001, 'Cliente 9301', 9111, null),
  (9302, 9001, 'Cliente 9302', 9111, null),
  (9303, 9001, 'Cliente 9303', 9111, null),
  (9304, 9001, 'Cliente 9304', 9112, null),
  (9311, 9001, 'Cliente 9311', null, null),
  (9312, 9001, 'Cliente 9312', null, null),
  (9313, 9001, 'Cliente 9313', null, null),
  (9314, 9001, 'Cliente 9314', 9113, pg_temp.dia(-20, '00:00')),
  (9330, 9001, 'Cliente 9330', null, null),
  (9331, 9001, 'Cliente 9331', null, null),
  (9340, 9001, 'Cliente 9340', null, null),
  (9390, 9002, 'Cliente de B', null, null);
-- Citas completadas directo en la tabla: cliente, cuántas, hora de inicio.
-- La última es de ayer y las demás un día antes cada una; duran 1 hora.
-- Cada cliente tiene su hora para que sus citas no se encimen.
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value
  select 100000 + v.cliente * 100 + k, 9001, v.cliente,
         pg_temp.dia(k - v.total - 1, v.h), pg_temp.dia(k - v.total - 1, v.h) + interval '1 hour', 'completada'
  from (values
    (9301, 5, time '08:00'), (9302, 10, time '09:00'), (9303, 11, time '10:00'),
    (9304, 5, time '11:00'), (9311, 3, time '12:00'), (9312, 7, time '13:00'),
    (9313, 3, time '14:00'), (9314, 1, time '18:00'), (9340, 2, time '17:00')
  ) as v(cliente, total, h), generate_series(1, v.total) as k;
-- Citas para reclamar premios (cliente 9330 a las 15:00, 9331 a las 16:00).
insert into public.citas (id, negocio_id, cliente_id, inicio, fin, estado) overriding system value values
  (9531, 9001, 9330, pg_temp.dia(-5, '15:00'), pg_temp.dia(-5, '16:00'), 'completada'),
  (9532, 9001, 9330, pg_temp.dia(-4, '15:00'), pg_temp.dia(-4, '16:00'), 'completada'),
  (9533, 9001, 9330, pg_temp.dia(-3, '15:00'), pg_temp.dia(-3, '16:00'), 'programada'),
  (9534, 9001, 9330, pg_temp.dia(-2, '15:00'), pg_temp.dia(-2, '16:00'), 'completada'),
  (9536, 9001, 9330, pg_temp.dia(-1, '15:00'), pg_temp.dia(-1, '16:00'), 'completada'),
  (9535, 9001, 9331, pg_temp.dia(-2, '16:00'), pg_temp.dia(-2, '17:00'), 'completada');
insert into public.premios (id, negocio_id, cliente_id, promocion_id, ganado_el, cita_ganada_id, reclamado_el, cita_reclamo_id)
  overriding system value values
  (9631, 9001, 9330, 9116, pg_temp.dia(-4, '15:00'), 9532, null, null),
  (9632, 9001, 9330, 9116, pg_temp.dia(-6, '15:00'), null, null, null),
  (9634, 9001, 9330, 9116, pg_temp.dia(-7, '15:00'), null, pg_temp.dia(-1, '15:00'), 9536),
  (9690, 9002, 9390, 9114, pg_temp.dia(-1, '10:00'), null, null, null);

-- Actuar como el usuario A.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);

-- 1. crear_promocion.
select lives_ok($$insert into _r select 'p1', public.crear_promocion(9001, '  Cada 5  ', 5, 'servicioGratis', 40)$$, 'crear una promoción de servicio gratis');
select is((select nombre from public.promociones where id = (select v from _r where k = 'p1')), 'Cada 5', 'el nombre se limpia con trim');
select is((select visitas_necesarias from public.promociones where id = (select v from _r where k = 'p1')), 5, 'guarda las visitas necesarias');
select is((select descuento_porcentaje from public.promociones where id = (select v from _r where k = 'p1')), null, 'servicio gratis no guarda porcentaje aunque se mande');
select ok((select activa from public.promociones where id = (select v from _r where k = 'p1')), 'nace activa');
select is((select negocio_id from public.promociones where id = (select v from _r where k = 'p1')), 9001::bigint, 'es del negocio indicado');
select lives_ok($$insert into _r select 'p2', public.crear_promocion(9001, 'Descuento', 3, 'descuento', 30)$$, 'crear una promoción con descuento');
select is((select descuento_porcentaje from public.promociones where id = (select v from _r where k = 'p2')), 30, 'guarda el porcentaje');
select lives_ok($$insert into _r select 'p3', public.crear_promocion(9001, 'Todo', 1, 'descuento', 100)$$, 'se permite el 100%');
select throws_ok($$select public.crear_promocion(9001, '   ', 5, 'servicioGratis')$$, 'P0001', 'nombre_vacio', 'falla: nombre en blanco');
select throws_ok($$select public.crear_promocion(9001, null, 5, 'servicioGratis')$$, 'P0001', 'nombre_vacio', 'falla: nombre nulo');
select throws_ok($$select public.crear_promocion(9001, 'X', 0, 'servicioGratis')$$, 'P0001', 'visitas_invalidas', 'falla: 0 visitas');
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'descuento')$$, 'P0001', 'descuento_invalido', 'falla: descuento sin porcentaje');
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'descuento', 0)$$, 'P0001', 'descuento_invalido', 'falla: descuento de 0%');
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'descuento', 101)$$, 'P0001', 'descuento_invalido', 'falla: descuento de 101%');
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'regalo')$$, 'P0001', 'tipo_premio_invalido', 'falla: tipo de premio desconocido');
select is((select count(*) from public.promociones where negocio_id = 9001), 8::bigint, 'las fallas no dejaron nada guardado (5 previas + 3 creadas)');

-- 2. editar_promocion: aplica a todos sus clientes y otorga premios pendientes.
select lives_ok($$select public.editar_promocion(9001, 9111, '  Frecuente ', 5, 'servicioGratis')$$, 'editar la meta de 20 a 5');
select is((select nombre from public.promociones where id = 9111), 'Frecuente', 'el nombre se limpia con trim');
select is((select visitas_necesarias from public.promociones where id = 9111), 5, 'cambia la meta');
select is((select count(*) from public.premios where cliente_id = 9301), 1::bigint, '5 visitas con meta 5: 1 premio');
select is((select count(*) from public.premios where cliente_id = 9302), 2::bigint, '10 visitas con meta 5: 2 premios');
select is((select count(*) from public.premios where cliente_id = 9303), 2::bigint, '11 visitas con meta 5: 2 premios');
select is(privado.contar_visitas(9001, 9301), 0, '5 visitas: el ciclo queda en 0');
select is(privado.contar_visitas(9001, 9302), 0, '10 visitas: el ciclo queda en 0');
select is(privado.contar_visitas(9001, 9303), 1, '11 visitas: queda 1 en el ciclo');
select is(array(select ganado_el from public.premios where cliente_id = 9303 order by ganado_el), array[pg_temp.dia(-7, '10:00'), pg_temp.dia(-2, '10:00')], 'ganado_el es el inicio de la cita 5 y de la 10');
select is((select ciclo_desde_anterior from public.premios where cliente_id = 9303 and ganado_el = pg_temp.dia(-7, '10:00')), null, 'el primer premio no tenía ciclo anterior');
select is((select ciclo_desde_anterior from public.premios where cliente_id = 9303 and ganado_el = pg_temp.dia(-2, '10:00')), pg_temp.dia(-7, '11:00'), 'el segundo premio guarda el fin de la cita que ganó el primero');
select is((select fidelidad_desde from public.clientes where id = 9303), pg_temp.dia(-2, '11:00'), 'el ciclo reinicia al fin de la cita 10');
select is((select count(*) from public.premios where cliente_id = 9304), 0::bigint, 'los clientes de otra promoción no ganan nada');
select lives_ok($$select public.editar_promocion(9001, 9111, 'Frecuente', 10, 'servicioGratis')$$, 'editar a una meta mayor');
select is((select count(*) from public.premios where cliente_id in (9301, 9302, 9303)), 5::bigint, 'una meta mayor no quita premios ganados');
select lives_ok($$select public.editar_promocion(9001, 9112, 'Desc', 3, 'descuento', 25)$$, 'cambiar a descuento');
select is((select tipo_premio || ':' || descuento_porcentaje from public.promociones where id = 9112), 'descuento:25', 'guarda tipo y porcentaje');
select is((select count(*) from public.premios where cliente_id = 9304), 1::bigint, '5 visitas con meta 3: 1 premio');
select is(privado.contar_visitas(9001, 9304), 2, 'quedan 2 visitas en el ciclo');
select lives_ok($$select public.editar_promocion(9001, 9112, 'Gratis', 3, 'servicioGratis', 25)$$, 'volver a servicio gratis');
select is((select descuento_porcentaje from public.promociones where id = 9112), null, 'servicio gratis borra el porcentaje');
select throws_ok($$select public.editar_promocion(9001, 9112, '', 3, 'servicioGratis')$$, 'P0001', 'nombre_vacio', 'editar falla: nombre vacío');
select throws_ok($$select public.editar_promocion(9001, 9112, 'X', 0, 'servicioGratis')$$, 'P0001', 'visitas_invalidas', 'editar falla: 0 visitas');
select throws_ok($$select public.editar_promocion(9001, 9112, 'X', 3, 'descuento', 150)$$, 'P0001', 'descuento_invalido', 'editar falla: descuento de 150%');
select is((select nombre from public.promociones where id = 9112), 'Gratis', 'las fallas no cambiaron nada');
select throws_ok($$select public.editar_promocion(9001, 99999, 'X', 3, 'servicioGratis')$$, 'P0001', 'promocion_no_existe', 'editar falla: la promoción no existe');
select throws_ok($$select public.editar_promocion(9001, 9114, 'X', 3, 'servicioGratis')$$, 'P0001', 'promocion_no_existe', 'editar falla: promoción de otro negocio');

-- 3. suscribir_cliente.
select lives_ok($$select public.suscribir_cliente(9001, 9311, 9116, true)$$, 'suscribir conservando 3 visitas con meta 2');
select is((select promocion_id from public.clientes where id = 9311), 9116::bigint, 'queda suscrito');
select is((select count(*) from public.premios where cliente_id = 9311), 1::bigint, 'gana un premio');
select is((select ganado_el from public.premios where cliente_id = 9311), pg_temp.dia(-2, '12:00'), 'ganado_el es el inicio de la cita N-ésima');
select is((select fidelidad_desde from public.clientes where id = 9311), pg_temp.dia(-2, '13:00'), 'el ciclo reinicia al fin de esa cita');
select is(privado.contar_visitas(9001, 9311), 1, 'la visita de sobra se conserva');
select lives_ok($$select public.suscribir_cliente(9001, 9312, 9113, true)$$, 'suscribir conservando 7 visitas con meta 3');
select is(array(select ganado_el from public.premios where cliente_id = 9312 order by ganado_el), array[pg_temp.dia(-5, '13:00'), pg_temp.dia(-2, '13:00')], 'gana 2 premios, en la cita 3 y la 6');
select is(privado.contar_visitas(9001, 9312), 1, 'queda 1 visita en el ciclo');
select lives_ok($$select public.suscribir_cliente(9001, 9313, 9116, false)$$, 'suscribir sin conservar visitas');
select is((select count(*) from public.premios where cliente_id = 9313), 0::bigint, 'sin conservar no gana premios');
select is(privado.contar_visitas(9001, 9313), 0, 'el contador empieza en 0');
select ok((select fidelidad_desde between now() - interval '1 minute' and now() from public.clientes where id = 9313), 'fidelidad_desde es la hora del servidor');
select is((select fidelidad_desde from public.clientes where id = 9313), (select date_trunc('second', fidelidad_desde) from public.clientes where id = 9313), 'fidelidad_desde se recorta a segundos');
select is((select promocion_id from public.clientes where id = 9313), 9116::bigint, 'queda suscrito');
select lives_ok($$select public.suscribir_cliente(9001, 9314, 9116, true)$$, 'cambiar de promoción conservando visitas');
select is((select promocion_id from public.clientes where id = 9314), 9116::bigint, 'cambió de promoción');
select is((select fidelidad_desde from public.clientes where id = 9314), pg_temp.dia(-20, '00:00'), 'conservar visitas no mueve fidelidad_desde');
select throws_ok($$select public.suscribir_cliente(9001, 9313, 9115, true)$$, 'P0001', 'promocion_inactiva', 'falla: promoción inactiva');
select throws_ok($$select public.suscribir_cliente(9001, 9313, 99999, true)$$, 'P0001', 'promocion_no_existe', 'falla: la promoción no existe');
select throws_ok($$select public.suscribir_cliente(9001, 9313, 9114, true)$$, 'P0001', 'promocion_no_existe', 'falla: promoción de otro negocio');
select throws_ok($$select public.suscribir_cliente(9001, 99999, 9113, true)$$, 'P0001', 'cliente_no_existe', 'falla: el cliente no existe');
select throws_ok($$select public.suscribir_cliente(9001, 9390, 9113, true)$$, 'P0001', 'cliente_no_existe', 'falla: cliente de otro negocio');
select is((select promocion_id from public.clientes where id = 9313), 9116::bigint, 'las fallas no cambiaron al cliente');

-- 4. Desuscribir y quitar una promoción siguen siendo un update normal.
select lives_ok($$update public.clientes set promocion_id = null where id = 9314$$, 'desuscribir con un update directo');
select is((select promocion_id from public.clientes where id = 9314), null, 'queda sin promoción');
select is(privado.contar_visitas(9001, 9314), 1, 'las visitas no se tocan');
select lives_ok($$update public.promociones set activa = false where id = 9113$$, 'quitar una promoción con un update directo');
select is((select promocion_id from public.clientes where id = 9312), 9113::bigint, 'los clientes suscritos la conservan');

-- 5. reclamar_premio.
select throws_ok($$select public.reclamar_premio(9001, 99999, 9531)$$, 'P0001', 'premio_no_existe', 'falla: el premio no existe');
select throws_ok($$select public.reclamar_premio(9001, 9690, 9531)$$, 'P0001', 'premio_no_existe', 'falla: premio de otro negocio');
select throws_ok($$select public.reclamar_premio(9001, 9634, 9531)$$, 'P0001', 'premio_ya_reclamado', 'falla: el premio ya estaba reclamado');
select throws_ok($$select public.reclamar_premio(9001, 9632, 99999)$$, 'P0001', 'cita_no_existe', 'falla: la cita no existe');
select throws_ok($$select public.reclamar_premio(9001, 9632, 9535)$$, 'P0001', 'cita_de_otro_cliente', 'falla: la cita es de otro cliente');
select throws_ok($$select public.reclamar_premio(9001, 9632, 9533)$$, 'P0001', 'cita_no_completada', 'falla: la cita no está completada');
select throws_ok($$select public.reclamar_premio(9001, 9632, 9532)$$, 'P0001', 'cita_no_valida', 'falla: la cita ganó un premio');
select throws_ok($$select public.reclamar_premio(9001, 9632, 9536)$$, 'P0001', 'cita_no_valida', 'falla: la cita ya reclamó otro premio');
select is((select reclamado_el from public.premios where id = 9632), null, 'las fallas no reclamaron nada');
select lives_ok($$select public.reclamar_premio(9001, 9632, 9531)$$, 'reclamar un premio en una cita libre');
select is((select reclamado_el from public.premios where id = 9632), pg_temp.dia(-5, '15:00'), 'reclamado_el es el inicio de la cita');
select is((select cita_reclamo_id from public.premios where id = 9632), 9531::bigint, 'guarda la cita de reclamo');
select throws_ok($$select public.reclamar_premio(9001, 9632, 9534)$$, 'P0001', 'premio_ya_reclamado', 'no se puede reclamar dos veces');
select throws_ok($$select public.reclamar_premio(9001, 9631, 9531)$$, 'P0001', 'cita_no_valida', 'una cita no reclama dos premios');
select lives_ok($$select public.reclamar_premio(9001, 9631, 9534)$$, 'reclamar el otro premio en otra cita');
select is(privado.contar_visitas(9001, 9330), 1, 'las citas que reclamaron no cuentan como visita (solo la que ganó un premio)');

-- 6. reiniciar_fidelidad.
select is(privado.contar_visitas(9001, 9340), 2, 'antes de reiniciar hay 2 visitas');
select lives_ok($$select public.reiniciar_fidelidad(9001, 9340)$$, 'reiniciar el contador');
select is(privado.contar_visitas(9001, 9340), 0, 'el contador queda en 0');
select ok((select fidelidad_desde between now() - interval '1 minute' and now() from public.clientes where id = 9340), 'fidelidad_desde es la hora del servidor');
select is((select fidelidad_desde from public.clientes where id = 9340), (select date_trunc('second', fidelidad_desde) from public.clientes where id = 9340), 'se recorta a segundos');
select is((select count(*) from public.citas where cliente_id = 9340 and estado = 'completada'), 2::bigint, 'el historial se conserva');
select throws_ok($$select public.reiniciar_fidelidad(9001, 99999)$$, 'P0001', 'cliente_no_existe', 'falla: el cliente no existe');
select throws_ok($$select public.reiniciar_fidelidad(9001, 9390)$$, 'P0001', 'cliente_no_existe', 'falla: cliente de otro negocio');

-- 7. El usuario B no puede usar las funciones sobre el negocio A.
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'servicioGratis')$$, 'P0001', 'sin_acceso', 'B no puede crear promociones en A');
select throws_ok($$select public.editar_promocion(9001, 9111, 'X', 5, 'servicioGratis')$$, 'P0001', 'sin_acceso', 'B no puede editar promociones de A');
select throws_ok($$select public.suscribir_cliente(9001, 9313, 9116, true)$$, 'P0001', 'sin_acceso', 'B no puede suscribir clientes de A');
select throws_ok($$select public.reclamar_premio(9001, 9631, 9534)$$, 'P0001', 'sin_acceso', 'B no puede reclamar premios de A');
select throws_ok($$select public.reiniciar_fidelidad(9001, 9313)$$, 'P0001', 'sin_acceso', 'B no puede reiniciar clientes de A');
select throws_ok($$select public.crear_promocion(9999, 'X', 5, 'servicioGratis')$$, 'P0001', 'sin_acceso', 'un negocio que no existe también da sin_acceso');
select throws_ok($$select public.editar_promocion(9002, 9111, 'X', 5, 'servicioGratis')$$, 'P0001', 'promocion_no_existe', 'B no edita una promoción de A usando su propio negocio');
select throws_ok($$select public.suscribir_cliente(9002, 9390, 9111, true)$$, 'P0001', 'promocion_no_existe', 'B no usa una promoción de A en su cliente');
select is((select count(*) from public.promociones where id = 9111), 0::bigint, 'B no ve las promociones de A');

-- 8. Sin sesión (anon) no se puede ejecutar nada.
set local role anon;
select throws_ok($$select public.crear_promocion(9001, 'X', 5, 'servicioGratis')$$, '42501', null, 'anon no puede crear_promocion');
select throws_ok($$select public.editar_promocion(9001, 9111, 'X', 5, 'servicioGratis')$$, '42501', null, 'anon no puede editar_promocion');
select throws_ok($$select public.suscribir_cliente(9001, 9313, 9116, true)$$, '42501', null, 'anon no puede suscribir_cliente');
select throws_ok($$select public.reclamar_premio(9001, 9631, 9534)$$, '42501', null, 'anon no puede reclamar_premio');
select throws_ok($$select public.reiniciar_fidelidad(9001, 9313)$$, '42501', null, 'anon no puede reiniciar_fidelidad');
select throws_ok($$select privado.validar_promocion('X', 5, 'servicioGratis', null)$$, '42501', null, 'anon no puede usar validar_promocion');

reset role;
select * from finish();
rollback;
