# Deja UN negocio exactamente como estaba en una copia de respaldar.ps1: borra
# sus datos actuales y pone los de la copia, con los mismos ids. Los demás
# negocios no se tocan. Todo o nada: si algo no cuadra, no cambia nada.
#
# Sin -Aplicar solo ensaya: hace todo, comprueba fila por fila y lo deshace.
# Con -Aplicar guarda antes una copia del estado actual y pide confirmar.
#
# Las cuentas no se crean: si no existen (proyecto nuevo), créalas antes con el
# mismo correo. Las fotos cuyo archivo ya no exista no se restauran.
#
# Uso: .\restaurar.ps1 -Archivo C:\ruta\respaldo.json -NegocioId 1 [-Entorno dev|prod] [-Aplicar]

param(
    [Parameter(Mandatory = $true)][string]$Archivo,
    [Parameter(Mandatory = $true)][long]$NegocioId,
    [ValidateSet('dev', 'prod')][string]$Entorno = 'dev',
    [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_comun.ps1')
try {
    $proyecto = Leer-Proyecto $Entorno
    $texto = [System.IO.File]::ReadAllText((Resolve-Path $Archivo).Path, $Utf8)
    $datos = $texto | ConvertFrom-Json
    if ($datos.app -ne 'AgendaCheck-nube' -or $datos.formato -ne 1) { throw 'El archivo no es una copia de respaldar.ps1.' }
    $negocio = @($datos.tablas.negocios | Where-Object { $_.id -eq $NegocioId })
    if ($negocio.Count -ne 1) { throw "La copia no tiene el negocio $NegocioId." }
    $nombre = $negocio[0].nombre
    Write-Host "Copia del $($datos.creado_en) ($($datos.entorno)), negocio '$nombre'."

    if ($Aplicar) {
        Write-Host "Se REEMPLAZARÁN los datos actuales de '$nombre' en $Entorno." -ForegroundColor Yellow
        $escrito = Read-Host "Escribe '$nombre' para confirmar"
        if ($escrito -ne $nombre) { throw 'No coincide. Se canceló.' }
        & (Join-Path $PSScriptRoot 'respaldar.ps1') -Entorno $Entorno
        if ($LASTEXITCODE -ne 0) { throw 'No se pudo guardar la copia previa. No se cambió nada.' }
    }

    # Delimitadores al azar: ningún texto de la copia puede cerrarlos.
    $marca = 'r' + [guid]::NewGuid().ToString('N')
    $bloque = 'b' + [guid]::NewGuid().ToString('N')
    $ensayo = if ($Aplicar) { 'false' } else { 'true' }
    $sql = @'
do $BLOQUE$
declare
  d jsonb := $MARCA$DATOS$MARCA$::jsonb;
  n bigint := NEGOCIO;
  t text;
  v bigint;
  resumen text := '';
  orden text[] := array['servicios', 'horarios_base', 'bloqueos', 'promociones',
    'clientes', 'citas', 'cita_servicios', 'premios', 'ajustes'];
begin
  insert into public.negocios overriding system value
    select * from jsonb_populate_recordset(null::public.negocios, d #> '{tablas,negocios}') x
    where x.id = n
    on conflict (id) do update
      set nombre = excluded.nombre, zona_horaria = excluded.zona_horaria;
  -- Nadie más escribe en el negocio a la vez que otra restauración o subida.
  perform 1 from public.negocios where id = n for update;

  delete from public.cita_adjuntos where negocio_id = n;
  for i in reverse array_length(orden, 1)..1 loop
    execute format('delete from public.%I where negocio_id = $1', orden[i]) using n;
  end loop;

  foreach t in array orden loop
    execute format('insert into public.%1$I overriding system value
      select * from jsonb_populate_recordset(null::public.%1$I, $1) x where x.negocio_id = $2', t)
      using d #> array['tablas', t], n;
    get diagnostics v = row_count;
    resumen := resumen || t || '=' || v || ' ';
    -- Comprobación: lo que quedó es idéntico a la copia, en los dos sentidos.
    execute format('select count(*) from (
        (select * from public.%1$I where negocio_id = $2
         except all select * from jsonb_populate_recordset(null::public.%1$I, $1) x where x.negocio_id = $2)
        union all
        (select * from jsonb_populate_recordset(null::public.%1$I, $1) x where x.negocio_id = $2
         except all select * from public.%1$I where negocio_id = $2)) dif', t)
      into v using d #> array['tablas', t], n;
    if v <> 0 then
      raise exception 'La tabla % no quedó igual que la copia (% diferencias)', t, v;
    end if;
  end loop;

  insert into public.cita_adjuntos overriding system value
    select * from jsonb_populate_recordset(null::public.cita_adjuntos, d #> '{tablas,cita_adjuntos}') x
    where x.negocio_id = n and exists (
      select 1 from storage.objects o where o.bucket_id = 'adjuntos'
        and o.name = concat_ws('/', x.negocio_id, x.cita_id, x.archivo));

  -- La cuenta se busca por id y, en un proyecto nuevo, por correo.
  insert into public.miembros (usuario_id, negocio_id, rol, creado_en)
    select u.id, m.negocio_id, m.rol, m.creado_en
    from jsonb_populate_recordset(null::public.miembros, d #> '{tablas,miembros}') m
    join jsonb_to_recordset(d -> 'usuarios') as c(id uuid, email text) on c.id = m.usuario_id
    join auth.users u on u.id = c.id or lower(u.email) = lower(c.email)
    where m.negocio_id = n
    on conflict do nothing;
  select count(*) into v from public.miembros where negocio_id = n;
  resumen := resumen || 'miembros=' || v;

  -- Los ids nuevos siguen después de los restaurados.
  foreach t in array array['negocios', 'servicios', 'horarios_base', 'bloqueos', 'promociones',
      'clientes', 'citas', 'cita_servicios', 'cita_adjuntos', 'premios'] loop
    execute format('select setval(%L::regclass, greatest((select max(id) from public.%I),
        (select last_value from %s)))
      where exists (select 1 from public.%I)',
      pg_get_serial_sequence('public.' || t, 'id'), t,
      pg_get_serial_sequence('public.' || t, 'id'), t);
  end loop;

  if ENSAYO then
    -- El error deshace todo lo anterior.
    raise exception 'ENSAYO_CORRECTO %', resumen;
  end if;
end;
$BLOQUE$;
'@
    # DATOS va al final: el texto de los clientes nunca se vuelve a reemplazar.
    $sql = $sql.Replace('MARCA', $marca).Replace('BLOQUE', $bloque).Replace('NEGOCIO', "$NegocioId").Replace('if ENSAYO then', "if $ensayo then")
    $sql = $sql.Replace("`$$marca`$DATOS`$", "`$$marca`$$texto`$")
    $r = Correr-Sql $proyecto $sql
    $todo = $r.Salida + $r.Errores
    # Solo la primera línea del error: lo que sigue puede traer datos de clientes.
    $motivo = if ($todo -match 'ERROR:[^\r\n\\]{0,200}') { $Matches[0] } else { 'Revisa la conexión y la sesión de la CLI.' }
    if (-not $Aplicar) {
        if ($todo -notmatch 'ENSAYO_CORRECTO ((?:[a-z_]+=[0-9]+\s*)+)') { throw "El ensayo falló. $motivo" }
        Write-Host 'Ensayo correcto: la copia se puede restaurar. No se cambió nada.' -ForegroundColor Green
        Write-Host "  $(($Matches[1] -replace '\s+', ' ').Trim())"
    } else {
        if ($r.Codigo -ne 0) { throw "La restauración falló y no se cambió nada. $motivo" }
        Write-Host "Listo: '$nombre' quedó como en la copia." -ForegroundColor Green
    }
} catch {
    Write-Host "No se pudo: $_" -ForegroundColor Red
    exit 1
}
