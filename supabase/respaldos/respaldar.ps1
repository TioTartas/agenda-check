# Descarga una copia de los datos de todos los negocios a un archivo JSON.
# Solo lee: no cambia nada en el servidor. Se restaura con restaurar.ps1.
#
# Incluye las tablas de la app y el correo de cada cuenta. NO incluye
# contraseñas, fotos de citas (se borran a los 7 días) ni el logo.
# El archivo tiene datos de clientes: no lo compartas ni lo subas al repo.
#
# Uso: .\respaldar.ps1 [-Entorno dev|prod] [-Carpeta C:\ruta]

param(
    [ValidateSet('dev', 'prod')][string]$Entorno = 'dev',
    [string]$Carpeta = (Join-Path $HOME 'AgendaCheck_respaldos')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_comun.ps1')
try {
    $proyecto = Leer-Proyecto $Entorno
    $tablas = 'negocios', 'miembros', 'promociones', 'clientes', 'servicios', 'citas',
        'cita_servicios', 'cita_adjuntos', 'premios', 'horarios_base', 'bloqueos', 'ajustes'
    $partes = $tablas | ForEach-Object {
        "'$_', (select coalesce(jsonb_agg(to_jsonb(t)), '[]') from public.$_ t)"
    }
    # Una sola consulta: todas las tablas salen del mismo instante.
    $sql = "select jsonb_build_object(
  'app', 'AgendaCheck-nube', 'formato', 1, 'entorno', '$Entorno', 'creado_en', now(),
  'migracion', (select max(version) from supabase_migrations.schema_migrations),
  'usuarios', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'email', u.email)), '[]') from auth.users u),
  'tablas', jsonb_build_object($($partes -join ', '))
)::text as respaldo;"
    $r = Correr-Sql $proyecto $sql -SoloLectura
    if ($r.Codigo -ne 0) { throw "Falló la consulta. $($r.Errores)" }
    $texto = (@($r.Salida | ConvertFrom-Json))[0].respaldo
    # Se lee de vuelta antes de guardarlo: un archivo a medias no cuenta.
    $datos = $texto | ConvertFrom-Json
    if ($datos.app -ne 'AgendaCheck-nube' -or @($datos.tablas.negocios).Count -eq 0) {
        throw 'La copia salió vacía o incompleta.'
    }
    $destino = Join-Path $Carpeta $Entorno
    New-Item -ItemType Directory -Force $destino | Out-Null
    $archivo = Join-Path $destino "respaldo_$(Get-Date -Format 'yyyy-MM-dd_HHmmss').json"
    [System.IO.File]::WriteAllText($archivo, $texto, $Utf8)
    Write-Host "Listo: copia de $Entorno guardada." -ForegroundColor Green
    foreach ($n in @($datos.tablas.negocios)) {
        $cuenta = { param($t) @($datos.tablas.$t | Where-Object { $_.negocio_id -eq $n.id }).Count }
        Write-Host ("  {0} (id {1}): {2} clientes, {3} citas, {4} servicios, {5} premios" -f
            $n.nombre, $n.id, (& $cuenta 'clientes'), (& $cuenta 'citas'), (& $cuenta 'servicios'), (& $cuenta 'premios'))
    }
    Write-Host "  $archivo"
} catch {
    Write-Host "No se pudo: $_" -ForegroundColor Red
    exit 1
}
