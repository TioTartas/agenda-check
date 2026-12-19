# Da de alta un negocio y la cuenta de su dueño con una contraseña temporal
# (no se manda ningún correo). Llama a la Edge Function "admin-cuentas".
#
# Necesita en config/ (fuera de git), según el entorno:
#   config/supabase.<entorno>.json  con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY
#   config/admin.<entorno>.json     con ADMIN_TOKEN
#
# Uso: .\alta_negocio.ps1 -Negocio "Uñas Ana" -Correo "x@y.com" [-Entorno dev|prod] [-ZonaHoraria America/Mexico_City]

param(
    [Parameter(Mandatory = $true)][string]$Negocio,
    [Parameter(Mandatory = $true)][string]$Correo,
    [ValidateSet('dev', 'prod')][string]$Entorno = 'dev',
    [string]$ZonaHoraria
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_comun.ps1')
try {
    $cfg = Leer-Config $Entorno
    if ($Entorno -eq 'prod') { Confirmar-Produccion $Negocio }
    $datos = @{ accion = 'alta_negocio'; negocio = $Negocio; correo = $Correo }
    if ($ZonaHoraria) { $datos.zona_horaria = $ZonaHoraria }
    $r = Llamar-AdminCuentas $cfg $datos
    Write-Host "Listo: negocio '$Negocio' creado (id $($r.negocio_id))." -ForegroundColor Green
    Mostrar-Contrasena $r.correo $r.contrasena_temporal
} catch {
    Write-Host "No se pudo: $_" -ForegroundColor Red
    exit 1
}
