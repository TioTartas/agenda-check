begin;
create extension if not exists pgtap with schema extensions;
select plan(138);

-- Ayudantes (solo viven en esta sesión).
-- Archivos de prueba y resultados: k = nombre, d = datos.
create temp table _arch (k text primary key, d jsonb);
grant all on _arch to authenticated, anon;
create function pg_temp.ok() returns jsonb language sql stable as $f$
  select d from _arch where k = 'ok'
$f$;
-- Sube el archivo k al negocio n.
create function pg_temp.subir(k text, n bigint default 9001) returns jsonb language sql as $f$
  select public.importar_respaldo(n, (select a.d from _arch a where a.k = $1))
$f$;
-- Nombre, ajustes y total de filas de datos del negocio n, en un texto.
create function pg_temp.estado(n bigint) returns text language sql stable as $f$
  select (select nombre from public.negocios where id = n) || '|'
    || coalesce((select string_agg(clave || '=' || valor, ',' order by clave)
                 from public.ajustes where negocio_id = n), '') || '|'
    || ((select count(*) from public.servicios where negocio_id = n)
      + (select count(*) from public.horarios_base where negocio_id = n)
      + (select count(*) from public.bloqueos where negocio_id = n)
      + (select count(*) from public.promociones where negocio_id = n)
      + (select count(*) from public.clientes where negocio_id = n)
      + (select count(*) from public.citas where negocio_id = n)
      + (select count(*) from public.cita_servicios where negocio_id = n)
      + (select count(*) from public.premios where negocio_id = n))::text
$f$;
create function pg_temp.inicial() returns text language sql as $f$
  select 'Negocio A|color_principal=#000000,color_texto_claro=#ABCDEF,modo=oscuro|0'
$f$;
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

-- Preparación. Negocio 9001 (dueño A, empleado E), 9002 (dueño B) y otros de A.
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'usuario.a@prueba.test'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'usuario.b@prueba.test'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'usuario.e@prueba.test');
insert into public.negocios (id, nombre) overriding system value values
  (9001, 'Negocio A'), (9002, 'Negocio B'),
  (9011, 'Negocio 9011'), (9012, 'Negocio 9012'), (9013, 'Negocio 9013'),
  (9014, 'Negocio 9014'), (9015, 'Negocio 9015'),
  (9020, 'Negocio 9020'), (9021, 'Negocio 9021');
insert into public.miembros (usuario_id, negocio_id, rol)
  select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', n, 'dueno'
  from unnest(array[9001, 9011, 9012, 9013, 9014, 9015, 9020, 9021]) as n;
insert into public.miembros (usuario_id, negocio_id, rol) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 9002, 'dueno'),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 9001, 'empleado');
-- Ajustes previos del negocio 9001: el archivo los sobrescribe (no son datos).
insert into public.ajustes (negocio_id, clave, valor) values
  (9001, 'modo', 'oscuro'), (9001, 'color_principal', '#000000'),
  (9001, 'color_texto_claro', '#ABCDEF');
-- Negocios con algo: un horario, un cliente, un servicio, un bloqueo, una promoción.
insert into public.horarios_base (negocio_id, dia_semana, hora_inicio_minutos, hora_fin_minutos)
  values (9011, 1, 540, 1080);
insert into public.clientes (negocio_id, nombre) values (9012, 'Ya existe');
insert into public.servicios (negocio_id, nombre, duracion_minutos) values (9013, 'Ya existe', 30);
insert into public.bloqueos (negocio_id, inicio, fin) values (9014, now(), now() + interval '1 hour');
insert into public.promociones (negocio_id, nombre, visitas_necesarias, tipo_premio)
  values (9015, 'Ya existe', 3, 'servicioGratis');

-- El archivo bueno, en el formato del servidor. Los ids del archivo (88xxxx) no
-- se parecen a los de las secuencias.
insert into _arch (k, d) values ('ok', '{
 "nombre": "  Estudio Nuevo  ",
 "ajustes": [{"clave": "modo", "valor": "claro"}, {"clave": "color_principal", "valor": "#112233"}],
 "servicios": [
  {"id": 880001, "nombre": "Corte", "duracion_minutos": 60, "precio": 250.5, "activo": true},
  {"id": 880002, "nombre": "Tinte", "duracion_minutos": 30, "precio": null, "activo": false}],
 "horarios_base": [
  {"id": 1, "dia_semana": 1, "hora_inicio_minutos": 540, "hora_fin_minutos": 1080, "abierto": true},
  {"id": 2, "dia_semana": 7, "hora_inicio_minutos": 0, "hora_fin_minutos": 0, "abierto": false}],
 "bloqueos": [
  {"id": 1, "inicio": "2026-12-24T06:00:00.000Z", "fin": "2026-12-25T06:00:00.000Z", "motivo": "Navidad", "serie_id": null, "todo_el_dia": true}],
 "promociones": [
  {"id": 880101, "nombre": "Cada 2", "visitas_necesarias": 2, "tipo_premio": "descuento", "descuento_porcentaje": 20, "activa": true, "creada_en": "2026-01-01T00:00:00.000Z"}],
 "clientes": [
  {"id": 880201, "nombre": "Ana", "telefono": "555", "cumpleanos": "1990-05-03", "notas": null, "fidelidad_desde": "2026-10-01T00:00:00.000Z", "promocion_id": 880101, "creada_en": "2026-01-02T00:00:00.000Z"},
  {"id": 880202, "nombre": "Bea", "telefono": null, "cumpleanos": null, "notas": "nota de Bea", "fidelidad_desde": null, "promocion_id": null, "creada_en": "2026-01-03T00:00:00.000Z"}],
 "citas": [
  {"id": 880301, "cliente_id": 880201, "inicio": "2026-11-01T16:00:00.000Z", "fin": "2026-11-01T17:00:00.000Z", "estado": "completada", "notas": "nota uno"},
  {"id": 880302, "cliente_id": 880201, "inicio": "2026-11-01T17:00:00.000Z", "fin": "2026-11-01T18:00:00.000Z", "estado": "programada", "notas": "nota dos"},
  {"id": 880303, "cliente_id": 880202, "inicio": "2026-11-01T17:30:00.000Z", "fin": "2026-11-01T18:30:00.000Z", "estado": "cancelada", "notas": "cancelada"},
  {"id": 880304, "cliente_id": 880202, "inicio": "2026-11-01T16:30:00.000Z", "fin": "2026-11-01T17:30:00.000Z", "estado": "noAsistio", "notas": "no asistio"}],
 "cita_servicios": [
  {"cita_id": 880301, "servicio_id": 880001, "orden": 0, "duracion_minutos": 60, "precio": 250.5},
  {"cita_id": 880301, "servicio_id": 880002, "orden": 1, "duracion_minutos": 30, "precio": null},
  {"cita_id": 880302, "servicio_id": 880001, "orden": 0, "duracion_minutos": 60, "precio": 250.5},
  {"cita_id": 880303, "servicio_id": 880002, "orden": 0, "duracion_minutos": 30, "precio": null},
  {"cita_id": 880304, "servicio_id": 880002, "orden": 0, "duracion_minutos": 30, "precio": null}],
 "premios": [
  {"cliente_id": 880201, "promocion_id": 880101, "ganado_el": "2026-11-01T17:00:00.000Z", "cita_ganada_id": 880301, "ciclo_desde_anterior": "2026-01-01T00:00:00.000Z", "reclamado_el": "2026-11-01T18:00:00.000Z", "cita_reclamo_id": 880302},
  {"cliente_id": 880201, "promocion_id": 880101, "ganado_el": "2026-11-02T17:00:00.000Z", "cita_ganada_id": null, "ciclo_desde_anterior": null, "reclamado_el": null, "cita_reclamo_id": null}]
}'::jsonb);

-- Variantes dañadas del archivo bueno.
insert into _arch (k, d) values
  -- Referencias a ids que no están en el archivo.
  ('rota_cita_cliente', jsonb_set(pg_temp.ok(), '{citas,0,cliente_id}', '999999')),
  ('rota_cita_sin_cliente', jsonb_set(pg_temp.ok(), '{citas,0,cliente_id}', 'null')),
  ('rota_cs_cita', jsonb_set(pg_temp.ok(), '{cita_servicios,0,cita_id}', '999999')),
  ('rota_cs_servicio', jsonb_set(pg_temp.ok(), '{cita_servicios,0,servicio_id}', '999999')),
  ('rota_cliente_promocion', jsonb_set(pg_temp.ok(), '{clientes,0,promocion_id}', '999999')),
  ('rota_premio_cliente', jsonb_set(pg_temp.ok(), '{premios,0,cliente_id}', '999999')),
  ('rota_premio_promocion', jsonb_set(pg_temp.ok(), '{premios,0,promocion_id}', '999999')),
  ('rota_premio_ganada', jsonb_set(pg_temp.ok(), '{premios,0,cita_ganada_id}', '999999')),
  ('rota_premio_reclamo', jsonb_set(pg_temp.ok(), '{premios,0,cita_reclamo_id}', '999999')),
  -- Ids repetidos.
  ('repetido_servicio', jsonb_set(pg_temp.ok(), '{servicios}', (pg_temp.ok() -> 'servicios') || (pg_temp.ok() -> 'servicios' -> 0))),
  ('repetido_cliente', jsonb_set(pg_temp.ok(), '{clientes}', (pg_temp.ok() -> 'clientes') || (pg_temp.ok() -> 'clientes' -> 0))),
  ('repetido_cita', jsonb_set(pg_temp.ok(), '{citas}', (pg_temp.ok() -> 'citas') || (pg_temp.ok() -> 'citas' -> 0))),
  -- Datos con formato inválido o que la base rechaza.
  ('inv_duracion_texto', jsonb_set(pg_temp.ok(), '{servicios,0,duracion_minutos}', '"abc"')),
  ('inv_duracion_cero', jsonb_set(pg_temp.ok(), '{servicios,0,duracion_minutos}', '0')),
  ('inv_duracion_enorme', jsonb_set(pg_temp.ok(), '{servicios,0,duracion_minutos}', '99999999999')),
  ('inv_precio', jsonb_set(pg_temp.ok(), '{servicios,0,precio}', '-5')),
  ('inv_fecha', jsonb_set(pg_temp.ok(), '{citas,0,inicio}', '"no-es-fecha"')),
  ('inv_cumple', jsonb_set(pg_temp.ok(), '{clientes,0,cumpleanos}', '"1990-13-45"')),
  ('inv_estado', jsonb_set(pg_temp.ok(), '{citas,0,estado}', '"rara"')),
  ('inv_nombre_nulo', jsonb_set(pg_temp.ok(), '{clientes,0,nombre}', 'null')),
  ('inv_fin', jsonb_set(pg_temp.ok(), '{citas,0,fin}', '"2026-11-01T16:00:00.000Z"')),
  ('inv_tipo_premio', jsonb_set(pg_temp.ok(), '{promociones,0,tipo_premio}', '"regalo"')),
  ('inv_dia_repetido', jsonb_set(pg_temp.ok(), '{horarios_base,1,dia_semana}', '1')),
  ('inv_premio_cita_repetida', jsonb_set(pg_temp.ok(), '{premios,1,cita_ganada_id}', '880301')),
  ('inv_servicio_repetido_en_cita', jsonb_set(pg_temp.ok(), '{cita_servicios,1,servicio_id}', '880001')),
  -- Forma general.
  ('forma_arreglo', '[]'::jsonb),
  ('forma_lista', jsonb_set(pg_temp.ok(), '{servicios}', '5')),
  ('forma_elemento', jsonb_set(pg_temp.ok(), '{servicios}', '[5]')),
  ('forma_nombre', jsonb_set(pg_temp.ok(), '{nombre}', '[1]')),
  -- Ajustes y nombre.
  ('ajuste_clave', jsonb_set(pg_temp.ok(), '{ajustes}', '[{"clave": "logo", "valor": "x"}]')),
  ('ajuste_repetido', jsonb_set(pg_temp.ok(), '{ajustes}', '[{"clave": "modo", "valor": "claro"}, {"clave": "modo", "valor": "oscuro"}]')),
  ('nombre_largo', jsonb_set(pg_temp.ok(), '{nombre}', to_jsonb(repeat('x', 41)))),
  -- Citas encimadas: una programada sobre una completada...
  ('encimada', jsonb_set(jsonb_set(pg_temp.ok(), '{citas,1,inicio}', '"2026-11-01T16:30:00.000Z"'), '{citas,1,fin}', '"2026-11-01T17:30:00.000Z"')),
  -- ...y una larga que cubre otras dos que no se encimaban entre sí.
  ('encimada_larga', jsonb_set(pg_temp.ok(), '{citas}', (pg_temp.ok() -> 'citas') || '[{"id": 880399, "cliente_id": 880201, "inicio": "2026-11-01T10:00:00.000Z", "fin": "2026-11-01T22:00:00.000Z", "estado": "programada", "notas": null}]'::jsonb));

-- Volumen: 5000 citas con un servicio cada una.
insert into _arch (k, d) values ('volumen', jsonb_build_object(
  'servicios', jsonb_build_array(jsonb_build_object('id', 1, 'nombre', 'Servicio', 'duracion_minutos', 30, 'precio', 100, 'activo', true)),
  'clientes', jsonb_build_array(jsonb_build_object('id', 1, 'nombre', 'Cliente', 'creada_en', '2026-01-01T00:00:00.000Z')),
  'citas', (select jsonb_agg(jsonb_build_object('id', g, 'cliente_id', 1,
              'inicio', to_jsonb('2026-01-01T00:00:00Z'::timestamptz + g * interval '1 hour'),
              'fin', to_jsonb('2026-01-01T00:00:00Z'::timestamptz + g * interval '1 hour' + interval '30 minutes'),
              'estado', 'completada', 'notas', null)) from generate_series(1, 5000) as g),
  'cita_servicios', (select jsonb_agg(jsonb_build_object('cita_id', g, 'servicio_id', 1,
              'orden', 0, 'duracion_minutos', 30, 'precio', 100)) from generate_series(1, 5000) as g)
));
-- Un archivo con solo el nombre en blanco.
insert into _arch (k, d) values ('vacio', '{"nombre": "   "}'::jsonb);

-- Actuar como el dueño A, con el límite de tiempo del rol authenticated.
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);
set local statement_timeout = '8s';

-- 1. Respaldo dañado: referencias rotas. Tras cada fallo no queda nada.
select is(pg_temp.estado(9001), pg_temp.inicial(), 'punto de partida: negocio vacío con sus ajustes');
select throws_ok($$select pg_temp.subir('rota_cita_cliente')$$, 'P0001', 'respaldo_danado', 'cita con cliente que no existe en el archivo');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cita con cliente roto: no queda nada');
select throws_ok($$select pg_temp.subir('rota_cita_sin_cliente')$$, 'P0001', 'respaldo_danado', 'cita sin cliente');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cita sin cliente: no queda nada');
select throws_ok($$select pg_temp.subir('rota_cs_cita')$$, 'P0001', 'respaldo_danado', 'servicio de cita con cita que no existe');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'servicio de cita con cita rota: no queda nada');
select throws_ok($$select pg_temp.subir('rota_cs_servicio')$$, 'P0001', 'respaldo_danado', 'servicio de cita con servicio que no existe');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'servicio de cita con servicio roto: no queda nada');
select throws_ok($$select pg_temp.subir('rota_cliente_promocion')$$, 'P0001', 'respaldo_danado', 'cliente con promoción que no existe (opcional, no nula)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cliente con promoción rota: no queda nada');
select throws_ok($$select pg_temp.subir('rota_premio_cliente')$$, 'P0001', 'respaldo_danado', 'premio con cliente que no existe');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'premio con cliente roto: no queda nada');
select throws_ok($$select pg_temp.subir('rota_premio_promocion')$$, 'P0001', 'respaldo_danado', 'premio con promoción que no existe');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'premio con promoción rota: no queda nada');
select throws_ok($$select pg_temp.subir('rota_premio_ganada')$$, 'P0001', 'respaldo_danado', 'premio con cita ganada que no existe (opcional, no nula)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'premio con cita ganada rota: no queda nada');
select throws_ok($$select pg_temp.subir('rota_premio_reclamo')$$, 'P0001', 'respaldo_danado', 'premio con cita de reclamo que no existe (opcional, no nula)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'premio con cita de reclamo rota: no queda nada');

-- 2. Ids repetidos.
select throws_ok($$select pg_temp.subir('repetido_servicio')$$, 'P0001', 'respaldo_danado', 'id de servicio repetido');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'servicio repetido: no queda nada');
select throws_ok($$select pg_temp.subir('repetido_cliente')$$, 'P0001', 'respaldo_danado', 'id de cliente repetido');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cliente repetido: no queda nada');
select throws_ok($$select pg_temp.subir('repetido_cita')$$, 'P0001', 'respaldo_danado', 'id de cita repetido');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cita repetida: no queda nada');

-- 3. Datos con formato inválido o que la base rechaza.
select throws_ok($$select pg_temp.subir('inv_duracion_texto')$$, 'P0001', 'respaldo_danado', 'duración que no es número');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'duración en texto: no queda nada');
select throws_ok($$select pg_temp.subir('inv_duracion_cero')$$, 'P0001', 'respaldo_danado', 'duración de 0 (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'duración 0: no queda nada');
select throws_ok($$select pg_temp.subir('inv_duracion_enorme')$$, 'P0001', 'respaldo_danado', 'número fuera de rango');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'número enorme: no queda nada');
select throws_ok($$select pg_temp.subir('inv_precio')$$, 'P0001', 'respaldo_danado', 'precio negativo (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'precio negativo: no queda nada');
select throws_ok($$select pg_temp.subir('inv_fecha')$$, 'P0001', 'respaldo_danado', 'fecha que no es fecha');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'fecha inválida: no queda nada');
select throws_ok($$select pg_temp.subir('inv_cumple')$$, 'P0001', 'respaldo_danado', 'cumpleaños que no existe');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cumpleaños inválido: no queda nada');
select throws_ok($$select pg_temp.subir('inv_estado')$$, 'P0001', 'respaldo_danado', 'estado de cita desconocido (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'estado desconocido: no queda nada');
select throws_ok($$select pg_temp.subir('inv_nombre_nulo')$$, 'P0001', 'respaldo_danado', 'cliente sin nombre (not null)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cliente sin nombre: no queda nada');
select throws_ok($$select pg_temp.subir('inv_fin')$$, 'P0001', 'respaldo_danado', 'cita que termina cuando empieza (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cita sin duración: no queda nada');
select throws_ok($$select pg_temp.subir('inv_tipo_premio')$$, 'P0001', 'respaldo_danado', 'tipo de premio desconocido (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'tipo de premio desconocido: no queda nada');
select throws_ok($$select pg_temp.subir('inv_dia_repetido')$$, 'P0001', 'respaldo_danado', 'dos horarios del mismo día (unique)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'día repetido: no queda nada');
select throws_ok($$select pg_temp.subir('inv_premio_cita_repetida')$$, 'P0001', 'respaldo_danado', 'dos premios de la misma cita (unique)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'premio con cita repetida: no queda nada');
select throws_ok($$select pg_temp.subir('inv_servicio_repetido_en_cita')$$, 'P0001', 'respaldo_danado', 'mismo servicio dos veces en una cita (unique)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'servicio repetido en cita: no queda nada');

-- 4. Forma general, ajustes y nombre.
select throws_ok($$select pg_temp.subir('forma_arreglo')$$, 'P0001', 'respaldo_danado', 'los datos no son un objeto');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'datos que no son objeto: no queda nada');
select throws_ok($$select public.importar_respaldo(9001, null)$$, 'P0001', 'respaldo_danado', 'datos nulos');
select throws_ok($$select pg_temp.subir('forma_lista')$$, 'P0001', 'respaldo_danado', 'una lista que no es arreglo');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'lista que no es arreglo: no queda nada');
select throws_ok($$select pg_temp.subir('forma_elemento')$$, 'P0001', 'respaldo_danado', 'un elemento que no es objeto');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'elemento que no es objeto: no queda nada');
select throws_ok($$select pg_temp.subir('forma_nombre')$$, 'P0001', 'respaldo_danado', 'nombre que no es texto');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'nombre que no es texto: no queda nada');
select throws_ok($$select pg_temp.subir('ajuste_clave')$$, 'P0001', 'respaldo_danado', 'ajuste con clave desconocida (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'ajuste desconocido: no cambió nada (ni nombre ni ajustes)');
select throws_ok($$select pg_temp.subir('ajuste_repetido')$$, 'P0001', 'respaldo_danado', 'ajuste repetido');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'ajuste repetido: no cambió nada');
select throws_ok($$select pg_temp.subir('nombre_largo')$$, 'P0001', 'respaldo_danado', 'nombre de más de 40 caracteres (check)');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'nombre largo: no cambió nada');
select is(pg_temp.detalle($$select pg_temp.subir('inv_fecha')$$), 'No se pudo subir el respaldo: los datos están dañados. No se guardó nada.', 'respaldo dañado: texto en español');

-- 5. Citas encimadas.
select throws_ok($$select pg_temp.subir('encimada')$$, 'P0001', 'citas_encimadas', 'programada encimada con completada');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'citas encimadas: no queda nada (ni nombre ni ajustes)');
select throws_ok($$select pg_temp.subir('encimada_larga')$$, 'P0001', 'citas_encimadas', 'una cita larga que cubre otras dos');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'cita larga encimada: no queda nada');
select is(pg_temp.detalle($$select pg_temp.subir('encimada')$$), 'El respaldo tiene citas encimadas. No se guardó nada.', 'citas encimadas: texto en español');

-- 6. Quién puede subir.
select throws_ok($$select public.importar_respaldo(99999, '{}'::jsonb)$$, 'P0001', 'sin_acceso', 'un negocio que no existe');
select throws_ok($$select pg_temp.subir('ok', 9002)$$, 'P0001', 'sin_acceso', 'A no puede subir al negocio de B');
select is((select count(*) from public.clientes where negocio_id = 9002), 0::bigint, 'nada se subió al negocio de B');
select is(pg_temp.detalle($$select pg_temp.subir('ok', 9002)$$), 'No tienes acceso a este negocio.', 'sin acceso: texto en español');
select set_config('request.jwt.claims', json_build_object('sub', 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'role', 'authenticated')::text, true);
select throws_ok($$select pg_temp.subir('ok')$$, 'P0001', 'sin_acceso', 'un empleado (miembro no dueño) no puede subir');
select is(pg_temp.estado(9001), pg_temp.inicial(), 'empleado: no cambió nada');
select set_config('request.jwt.claims', json_build_object('sub', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role', 'authenticated')::text, true);
select throws_ok($$select pg_temp.subir('ok')$$, 'P0001', 'sin_acceso', 'B no puede subir al negocio de A');
select set_config('request.jwt.claims', json_build_object('sub', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role', 'authenticated')::text, true);
select is(pg_temp.estado(9001), pg_temp.inicial(), 'B: no cambió nada');

-- 7. Negocio que ya tiene datos.
select throws_ok($$select pg_temp.subir('ok', 9011)$$, 'P0001', 'negocio_no_vacio', 'negocio con un horario');
select throws_ok($$select pg_temp.subir('ok', 9012)$$, 'P0001', 'negocio_no_vacio', 'negocio con un cliente');
select throws_ok($$select pg_temp.subir('ok', 9013)$$, 'P0001', 'negocio_no_vacio', 'negocio con un servicio');
select throws_ok($$select pg_temp.subir('ok', 9014)$$, 'P0001', 'negocio_no_vacio', 'negocio con un bloqueo');
select throws_ok($$select pg_temp.subir('ok', 9015)$$, 'P0001', 'negocio_no_vacio', 'negocio con una promoción');
select is(pg_temp.detalle($$select pg_temp.subir('ok', 9012)$$), 'Este negocio ya tiene datos. El respaldo solo se puede subir a un negocio vacío.', 'negocio no vacío: texto en español');
select is(pg_temp.estado(9012), 'Negocio 9012||1', 'negocio con datos: no cambió ni el nombre ni los ajustes ni las filas');

-- 8. Éxito en el negocio 9001 (vacío, con ajustes previos).
select lives_ok($$insert into _arch select 'res', pg_temp.subir('ok')$$, 'subir un respaldo completo');
select is((select d from _arch where k = 'res'), '{"servicios": 2, "horarios_base": 2, "bloqueos": 1, "promociones": 1, "clientes": 2, "citas": 4, "cita_servicios": 5, "premios": 2}'::jsonb, 'devuelve los conteos de lo insertado');
select is((select count(*) from public.servicios where negocio_id = 9001), 2::bigint, 'servicios insertados');
select is((select count(*) from public.horarios_base where negocio_id = 9001), 2::bigint, 'horarios insertados');
select is((select count(*) from public.bloqueos where negocio_id = 9001), 1::bigint, 'bloqueos insertados');
select is((select count(*) from public.promociones where negocio_id = 9001), 1::bigint, 'promociones insertadas');
select is((select count(*) from public.clientes where negocio_id = 9001), 2::bigint, 'clientes insertados');
select is((select count(*) from public.citas where negocio_id = 9001), 4::bigint, 'citas insertadas');
select is((select count(*) from public.cita_servicios where negocio_id = 9001), 5::bigint, 'servicios de cita insertados');
select is((select count(*) from public.premios where negocio_id = 9001), 2::bigint, 'premios insertados');
-- Ids nuevos: nunca los del archivo.
select is((select count(*) from public.servicios where id in (880001, 880002)), 0::bigint, 'los servicios tienen ids nuevos');
select is((select count(*) from public.promociones where id = 880101), 0::bigint, 'la promoción tiene id nuevo');
select is((select count(*) from public.clientes where id in (880201, 880202)), 0::bigint, 'los clientes tienen ids nuevos');
select is((select count(*) from public.citas where id between 880301 and 880399), 0::bigint, 'las citas tienen ids nuevos');
-- Relaciones, comprobadas por nombre.
select is((select p.nombre from public.clientes c join public.promociones p on p.id = c.promocion_id where c.negocio_id = 9001 and c.nombre = 'Ana'), 'Cada 2', 'Ana sigue suscrita a su promoción');
select is((select promocion_id from public.clientes where negocio_id = 9001 and nombre = 'Bea'), null, 'Bea sigue sin promoción');
select is((select string_agg(ci.notas, ',' order by ci.inicio) from public.citas ci join public.clientes c on c.id = ci.cliente_id where ci.negocio_id = 9001 and c.nombre = 'Ana'), 'nota uno,nota dos', 'las citas de Ana son las suyas');
select is((select string_agg(ci.notas, ',' order by ci.inicio) from public.citas ci join public.clientes c on c.id = ci.cliente_id where ci.negocio_id = 9001 and c.nombre = 'Bea'), 'no asistio,cancelada', 'las citas de Bea son las suyas');
select is((select string_agg(s.nombre, ',' order by cs.orden) from public.cita_servicios cs join public.servicios s on s.id = cs.servicio_id join public.citas ci on ci.id = cs.cita_id where ci.negocio_id = 9001 and ci.notas = 'nota uno'), 'Corte,Tinte', 'la cita uno tiene sus dos servicios en orden');
select is((select string_agg(s.nombre, ',') from public.cita_servicios cs join public.servicios s on s.id = cs.servicio_id join public.citas ci on ci.id = cs.cita_id where ci.negocio_id = 9001 and ci.notas = 'nota dos'), 'Corte', 'la cita dos tiene su servicio');
select is((select string_agg(s.nombre, ',') from public.cita_servicios cs join public.servicios s on s.id = cs.servicio_id join public.citas ci on ci.id = cs.cita_id where ci.negocio_id = 9001 and ci.notas = 'cancelada'), 'Tinte', 'la cita cancelada tiene su servicio');
select is((select g.notas || '/' || r.notas || '/' || c.nombre || '/' || p.nombre from public.premios pr join public.citas g on g.id = pr.cita_ganada_id join public.citas r on r.id = pr.cita_reclamo_id join public.clientes c on c.id = pr.cliente_id join public.promociones p on p.id = pr.promocion_id where pr.negocio_id = 9001), 'nota uno/nota dos/Ana/Cada 2', 'el premio reclamado apunta a sus citas, cliente y promoción');
select is((select count(*) from public.premios pr join public.clientes c on c.id = pr.cliente_id where pr.negocio_id = 9001 and c.nombre = 'Ana' and pr.cita_ganada_id is null and pr.reclamado_el is null), 1::bigint, 'el premio pendiente conserva sus nulos');
-- Valores, fechas y zonas.
select is((select precio from public.servicios where negocio_id = 9001 and nombre = 'Corte'), 250.50::numeric, 'el precio se conserva');
select is((select precio from public.servicios where negocio_id = 9001 and nombre = 'Tinte'), null, 'un precio vacío sigue vacío');
select is((select activo from public.servicios where negocio_id = 9001 and nombre = 'Tinte'), false, 'un servicio inactivo sigue inactivo');
select is((select duracion_minutos || '/' || precio from public.cita_servicios cs join public.citas ci on ci.id = cs.cita_id where ci.negocio_id = 9001 and ci.notas = 'nota dos'), '60/250.50', 'duración y precio de la cita se conservan');
select is((select inicio from public.citas where negocio_id = 9001 and notas = 'nota uno'), '2026-11-01T16:00:00Z'::timestamptz, 'el inicio de la cita es el mismo instante');
select is((select fin from public.citas where negocio_id = 9001 and notas = 'nota uno'), '2026-11-01T17:00:00Z'::timestamptz, 'el fin de la cita es el mismo instante');
select is((select inicio from public.bloqueos where negocio_id = 9001), '2026-12-24T06:00:00Z'::timestamptz, 'el inicio del bloqueo es el mismo instante');
select is((select todo_el_dia from public.bloqueos where negocio_id = 9001), true, 'el bloqueo de todo el día se conserva');
select is((select cumpleanos from public.clientes where negocio_id = 9001 and nombre = 'Ana'), '1990-05-03'::date, 'el cumpleaños es la misma fecha');
select is((select creada_en from public.clientes where negocio_id = 9001 and nombre = 'Ana'), '2026-01-02T00:00:00Z'::timestamptz, 'creada_en se conserva');
select is((select fidelidad_desde from public.clientes where negocio_id = 9001 and nombre = 'Ana'), '2026-10-01T00:00:00Z'::timestamptz, 'fidelidad_desde se conserva');
select is((select abierto from public.horarios_base where negocio_id = 9001 and dia_semana = 7), false, 'el día cerrado sigue cerrado');
select is((select zona_horaria from public.negocios where id = 9001), 'America/Mexico_City', 'la zona horaria del negocio no se toca');
-- Estados: las canceladas y las que no asistieron pueden encimarse.
select is((select count(*) from public.citas where negocio_id = 9001 and estado in ('cancelada', 'noAsistio')), 2::bigint, 'las citas canceladas y no asistidas encimadas sí pasan');
select is((select count(*) from public.citas where negocio_id = 9001 and estado in ('programada', 'completada')), 2::bigint, 'las citas contiguas (se tocan en el borde) pasan');
-- Nombre y ajustes.
select is((select nombre from public.negocios where id = 9001), 'Estudio Nuevo', 'el nombre se aplica sin espacios sobrantes');
select is((select string_agg(clave || '=' || valor, ',' order by clave) from public.ajustes where negocio_id = 9001), 'color_principal=#112233,color_texto_claro=#ABCDEF,modo=claro', 'los ajustes del archivo sobrescriben y los demás se conservan');

-- 9. Una segunda subida al mismo negocio se rechaza y no cambia nada.
select throws_ok($$select pg_temp.subir('ok')$$, 'P0001', 'negocio_no_vacio', 'segunda subida: negocio ya con datos');
select is((select count(*) from public.citas where negocio_id = 9001), 4::bigint, 'segunda subida: no duplicó citas');
select is((select count(*) from public.clientes where negocio_id = 9001), 2::bigint, 'segunda subida: no duplicó clientes');

-- 10. Un archivo casi vacío: las listas que faltan cuentan como vacías.
select is(pg_temp.subir('vacio', 9021), '{"servicios": 0, "horarios_base": 0, "bloqueos": 0, "promociones": 0, "clientes": 0, "citas": 0, "cita_servicios": 0, "premios": 0}'::jsonb, 'un archivo sin listas devuelve ceros');
select is((select nombre from public.negocios where id = 9021), 'Negocio 9021', 'un nombre en blanco no cambia el del negocio');

-- 11. Volumen: 5000 citas dentro del límite de tiempo.
select lives_ok($$insert into _arch select 'res_volumen', pg_temp.subir('volumen', 9020)$$, 'subir 5000 citas con un servicio cada una');
select is((select d ->> 'citas' from _arch where k = 'res_volumen'), '5000', 'devuelve 5000 citas');
-- Sin join a propósito (RLS por fila lo vuelve lentísimo); la llave foránea garantiza que la cita existe.
select is((select count(distinct cs.cita_id) from public.cita_servicios cs where cs.negocio_id = 9020), 5000::bigint, 'cada cita quedó con su servicio');

-- 12. Sin sesión (anon) no se puede ejecutar.
reset role;
set local role anon;
select throws_ok($$select public.importar_respaldo(9001, '{}'::jsonb)$$, '42501', null, 'anon no puede importar_respaldo');
select throws_ok($$select privado.respaldo_danado()$$, '42501', null, 'anon no puede usar respaldo_danado');
select throws_ok($$select privado.mapa_ids_respaldo('[]'::jsonb, 'public.clientes')$$, '42501', null, 'anon no puede usar mapa_ids_respaldo');

reset role;
select * from finish();
rollback;
