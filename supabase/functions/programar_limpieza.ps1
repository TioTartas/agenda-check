# Guarda en Vault la dirección de la Edge Function "limpiar-adjuntos" para que
# el trabajo diario de pg_cron la pueda llamar. Se corre una vez por proyecto,
# después de subir las migraciones y publicar la función:
#   supabase functions deploy limpiar-adjuntos --no-verify-jwt --use-api --remote=<ref>
#
# Lee la dirección del proyecto de config/supabase.<entorno>.json (fuera de git).
#
# Uso: .\programar_limpieza.ps1 [-Entorno dev|prod]

param([ValidateSet('dev', 'prod')][string]$Entorno = 'dev')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_comun.ps1')
try {
    $archivo = Join-Path $PSScriptRoot "..\..\config\supabase.$Entorno.json"
    if (-not (Test-Path $archivo)) { throw "Falta el archivo $archivo" }
    $url = "$((Get-Content $archivo -Raw -Encoding UTF8 | ConvertFrom-Json).SUPABASE_URL)".TrimEnd('/')
    if ($url -notmatch '^https://([a-z0-9]+)\.supabase\.co$') { throw 'SUPABASE_URL no es válida.' }
    $ref = $Matches[1]
    if ($Entorno -eq 'prod') { Confirmar-Produccion 'produccion' }
    $destino = "$url/functions/v1/limpiar-adjuntos"
    $sql = "select case when exists (select 1 from vault.secrets where name = 'limpieza_url') " +
        "then (select vault.update_secret(id, '$destino')::text from vault.secrets where name = 'limpieza_url') " +
        "else vault.create_secret('$destino', 'limpieza_url')::text end is not null as listo"
    & 'C:\src\supabase\supabase.exe' db query $sql "--remote=$ref" --yes | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Falló la consulta.' }
    Write-Host "Listo: la limpieza diaria de $Entorno quedó configurada." -ForegroundColor Green
} catch {
    Write-Host "No se pudo: $_" -ForegroundColor Red
    exit 1
}
