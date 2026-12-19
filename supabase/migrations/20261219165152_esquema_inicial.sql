-- Esquema inicial de Agenda Check en Postgres (Supabase).
-- Pasa las tablas de Drift (lib/datos/tablas.dart) a Postgres con multiempresa:
-- cada fila de datos pertenece a un negocio (negocio_id).

-- Necesaria para la restricción de citas encimadas (igualdad + rangos en gist).
create extension if not exists btree_gist with schema extensions;

-- Funciones auxiliares: no se exponen por la Data API.
create schema if not exists privado;
grant usage on schema privado to authenticated;

-- ---------------------------------------------------------------------------
-- Funciones y triggers genéricos
-- ---------------------------------------------------------------------------

-- Falla si la zona horaria no existe.
create function privado.validar_zona_horaria()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  perform pg_catalog.now() at time zone new.zona_horaria;
  return new;
end;
$$;

-- Un registro nunca se puede mover a otro negocio.
create function privado.impedir_cambio_negocio()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.negocio_id <> old.negocio_id then
    raise exception 'No se puede cambiar el negocio de un registro';
  end if;
  return new;
end;
$$;

-- Máximo 5 imágenes por cita.
create function privado.limitar_adjuntos()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_total integer;
begin
  -- Bloquea la cita para que dos inserciones a la vez no se salten el límite.
  perform 1 from public.citas where id = new.cita_id for update;
  select pg_catalog.count(*) into v_total
    from public.cita_adjuntos
    where cita_id = new.cita_id;
  if v_total >= 5 then
    raise exception 'Una cita no puede tener más de 5 imágenes';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Negocios y miembros
-- ---------------------------------------------------------------------------

-- Negocios: cada cliente de la app tiene uno o más.
create table public.negocios (
  id bigint generated always as identity primary key,
  nombre text not null
    check (char_length(btrim(nombre)) between 1 and 40),
  zona_horaria text not null default 'America/Mexico_City',
  creado_en timestamptz not null default now()
);

create trigger negocios_validar_zona_horaria
  before insert or update on public.negocios
  for each row execute function privado.validar_zona_horaria();

-- Miembros: qué usuario pertenece a qué negocio y con qué rol.
create table public.miembros (
  usuario_id uuid not null references auth.users (id) on delete cascade,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  rol text not null check (rol in ('dueno', 'empleado')),
  creado_en timestamptz default now(),
  primary key (usuario_id, negocio_id)
);
create index miembros_negocio on public.miembros (negocio_id);

-- ---------------------------------------------------------------------------
-- Tablas de datos del negocio
-- ---------------------------------------------------------------------------

-- Promociones del catálogo: tras N visitas el cliente gana un premio.
create table public.promociones (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  nombre text not null
    check (char_length(btrim(nombre)) >= 1 and char_length(nombre) <= 100),
  visitas_necesarias integer not null check (visitas_necesarias >= 1),
  tipo_premio text not null check (tipo_premio in ('servicioGratis', 'descuento')),
  -- Solo para descuentos (1 a 100); null para servicio gratis.
  descuento_porcentaje integer
    check (descuento_porcentaje between 1 and 100),
  activa boolean not null default true,
  creada_en timestamptz not null default now(),
  unique (negocio_id, id)
);

-- Clientes: cada persona a la que se atiende.
create table public.clientes (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  nombre text not null check (char_length(nombre) <= 100),
  telefono text check (char_length(telefono) <= 30),
  cumpleanos date,
  notas text check (char_length(notas) <= 2000),
  -- Fecha del último reinicio del contador de fidelidad (null = nunca).
  fidelidad_desde timestamptz,
  -- Promoción a la que está suscrito (null = ninguna).
  promocion_id bigint,
  creada_en timestamptz not null default now(),
  unique (negocio_id, id),
  foreign key (negocio_id, promocion_id)
    references public.promociones (negocio_id, id)
);
create index clientes_negocio on public.clientes (negocio_id);
create index clientes_promocion on public.clientes (negocio_id, promocion_id);

-- Servicios del catálogo (corte, consulta, sesión, etc.).
create table public.servicios (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  nombre text not null check (char_length(nombre) <= 100),
  duracion_minutos integer not null check (duracion_minutos between 1 and 1440),
  precio numeric(10, 2) check (precio >= 0),
  activo boolean not null default true,
  unique (negocio_id, id)
);

-- Citas: un cliente, uno o más servicios (ver cita_servicios), un inicio y un fin.
create table public.citas (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  cliente_id bigint not null,
  inicio timestamptz not null,
  fin timestamptz not null,
  estado text not null default 'programada'
    check (estado in ('programada', 'completada', 'cancelada', 'noAsistio')),
  notas text check (char_length(notas) <= 2000),
  check (fin > inicio),
  unique (negocio_id, id),
  foreign key (negocio_id, cliente_id)
    references public.clientes (negocio_id, id),
  -- Dos citas activas del mismo negocio no se pueden encimar.
  -- Con '[)' tocarse en el borde (termina 10:00 y empieza 10:00) sí se permite.
  exclude using gist (
    negocio_id with =,
    tstzrange(inicio, fin, '[)') with &&
  ) where (estado in ('programada', 'completada'))
);
create index citas_negocio_inicio on public.citas (negocio_id, inicio);
create index citas_cliente on public.citas (negocio_id, cliente_id);

-- Premios ganados por los clientes (pendientes o reclamados).
create table public.premios (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  cliente_id bigint not null,
  promocion_id bigint not null,
  ganado_el timestamptz not null,
  -- Cita que completó el ciclo (null si se ganó al suscribirse).
  -- Una cita gana como mucho un premio.
  cita_ganada_id bigint unique,
  -- fidelidad_desde del cliente antes de ganar (para poder deshacer).
  ciclo_desde_anterior timestamptz,
  reclamado_el timestamptz,
  cita_reclamo_id bigint unique,
  unique (negocio_id, id),
  foreign key (negocio_id, cliente_id)
    references public.clientes (negocio_id, id),
  foreign key (negocio_id, promocion_id)
    references public.promociones (negocio_id, id),
  foreign key (negocio_id, cita_ganada_id)
    references public.citas (negocio_id, id),
  foreign key (negocio_id, cita_reclamo_id)
    references public.citas (negocio_id, id)
);
create index premios_cliente on public.premios (negocio_id, cliente_id);
create index premios_promocion on public.premios (negocio_id, promocion_id);
create index premios_cita_ganada on public.premios (negocio_id, cita_ganada_id);
create index premios_cita_reclamo on public.premios (negocio_id, cita_reclamo_id);

-- Servicios de cada cita, en el orden en que se marcaron. Guarda la duración y
-- el precio del servicio al momento de crear la cita.
create table public.cita_servicios (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  cita_id bigint not null,
  servicio_id bigint not null,
  -- Posición dentro de la cita (empieza en 0).
  orden integer not null check (orden >= 0),
  duracion_minutos integer not null check (duracion_minutos between 1 and 1440),
  precio numeric(10, 2) check (precio >= 0),
  unique (cita_id, servicio_id),
  foreign key (negocio_id, cita_id)
    references public.citas (negocio_id, id) on delete cascade,
  foreign key (negocio_id, servicio_id)
    references public.servicios (negocio_id, id)
);
create index cita_servicios_cita on public.cita_servicios (cita_id);
create index cita_servicios_cita_negocio on public.cita_servicios (negocio_id, cita_id);
create index cita_servicios_servicio on public.cita_servicios (negocio_id, servicio_id);

-- Imágenes adjuntas a una cita. Solo se guarda el nombre del archivo (único);
-- el archivo irá a Storage en otra fase.
create table public.cita_adjuntos (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  cita_id bigint not null,
  archivo text not null unique check (char_length(archivo) <= 200),
  creado_el timestamptz not null default now(),
  foreign key (negocio_id, cita_id)
    references public.citas (negocio_id, id) on delete cascade
);
create index cita_adjuntos_cita on public.cita_adjuntos (cita_id);
create index cita_adjuntos_cita_negocio on public.cita_adjuntos (negocio_id, cita_id);

create trigger cita_adjuntos_limite
  before insert on public.cita_adjuntos
  for each row execute function privado.limitar_adjuntos();

-- Horario base: un registro por día de la semana.
-- dia_semana: 1 = lunes ... 7 = domingo.
-- Las horas se guardan como minutos desde medianoche (9:00 = 540).
create table public.horarios_base (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  dia_semana integer not null check (dia_semana between 1 and 7),
  hora_inicio_minutos integer not null
    check (hora_inicio_minutos between 0 and 1440),
  hora_fin_minutos integer not null
    check (hora_fin_minutos between 0 and 1440),
  abierto boolean not null default true,
  unique (negocio_id, dia_semana),
  check ((not abierto) or hora_fin_minutos > hora_inicio_minutos)
);

-- Bloqueos: tiempos en los que no se puede dar cita (vacaciones, comida, etc.).
create table public.bloqueos (
  id bigint generated always as identity primary key,
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  inicio timestamptz not null,
  fin timestamptz not null,
  motivo text check (char_length(motivo) <= 200),
  -- Une los bloqueos creados juntos por repetición (null = bloqueo suelto).
  serie_id text check (char_length(serie_id) <= 40),
  todo_el_dia boolean not null default false,
  check (fin > inicio)
);
create index bloqueos_negocio_inicio on public.bloqueos (negocio_id, inicio);

-- Ajustes del negocio (clave/valor): modo y colores del tema.
-- El nombre vive en negocios.nombre y el logo irá a Storage.
create table public.ajustes (
  negocio_id bigint not null references public.negocios (id) on delete cascade,
  clave text not null check (
    clave in ('modo', 'color_principal', 'color_texto_claro', 'color_texto_oscuro')
  ),
  valor text not null check (char_length(valor) <= 100),
  primary key (negocio_id, clave)
);

-- ---------------------------------------------------------------------------
-- negocio_id nunca cambia
-- ---------------------------------------------------------------------------
create trigger promociones_no_cambiar_negocio before update on public.promociones
  for each row execute function privado.impedir_cambio_negocio();
create trigger clientes_no_cambiar_negocio before update on public.clientes
  for each row execute function privado.impedir_cambio_negocio();
create trigger servicios_no_cambiar_negocio before update on public.servicios
  for each row execute function privado.impedir_cambio_negocio();
create trigger citas_no_cambiar_negocio before update on public.citas
  for each row execute function privado.impedir_cambio_negocio();
create trigger premios_no_cambiar_negocio before update on public.premios
  for each row execute function privado.impedir_cambio_negocio();
create trigger cita_servicios_no_cambiar_negocio before update on public.cita_servicios
  for each row execute function privado.impedir_cambio_negocio();
create trigger cita_adjuntos_no_cambiar_negocio before update on public.cita_adjuntos
  for each row execute function privado.impedir_cambio_negocio();
create trigger horarios_base_no_cambiar_negocio before update on public.horarios_base
  for each row execute function privado.impedir_cambio_negocio();
create trigger bloqueos_no_cambiar_negocio before update on public.bloqueos
  for each row execute function privado.impedir_cambio_negocio();
create trigger ajustes_no_cambiar_negocio before update on public.ajustes
  for each row execute function privado.impedir_cambio_negocio();
create trigger miembros_no_cambiar_negocio before update on public.miembros
  for each row execute function privado.impedir_cambio_negocio();
