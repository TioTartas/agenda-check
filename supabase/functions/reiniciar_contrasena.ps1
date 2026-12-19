# Reinicia la contraseña de una cuenta con una contraseña temporal nueva
# (no se manda ningún correo). Llama a la Edge Function "admin-cuentas".
# La app pedirá cambiarla en el siguiente ingreso.
#
# Necesita en config/ (fuera de git), según el entorno:
#   config/supabase.<entorno>.json  con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY
#   config/admin.<entorno>.json     con ADMIN_TOKEN
#
# Uso: .\reiniciar_contrasena.ps1 -Correo "x@y.com" [-Entorno dev|prod]

param(
    [Parameter(Mandatory = $true)][string]$Correo,
    [ValidateSet('dev', 'prod')][string]$Entorno = 'dev'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_comun.ps1')
try {
    $cfg = Leer-Config $Entorno
    if ($Entorno -eq 'prod') { Confirmar-Produccion $Correo }
    $r = Llamar-AdminCuentas $cfg @{ accion = 'reiniciar_contrasena'; correo = $Correo }
    Write-Host 'Listo: contraseña reiniciada.' -ForegroundColor Green
    Mostrar-Contrasena $r.correo $r.contrasena_temporal
} catch {
    Write-Host "No se pudo: $_" -ForegroundColor Red
    exit 1
}
