# Funciones compartidas por alta_negocio.ps1 y reiniciar_contrasena.ps1.
# Lee config/supabase.<entorno>.json y config/admin.<entorno>.json, y llama
# a la Edge Function "admin-cuentas" mandando el cuerpo en UTF-8.

function Leer-Config([string]$Entorno) {
    $config = Join-Path $PSScriptRoot '..\..\config'
    $archivoSupabase = Join-Path $config "supabase.$Entorno.json"
    $archivoAdmin = Join-Path $config "admin.$Entorno.json"
    foreach ($a in @($archivoSupabase, $archivoAdmin)) {
        if (-not (Test-Path $a)) { throw "Falta el archivo $a" }
    }
    $sb = Get-Content $archivoSupabase -Raw -Encoding UTF8 | ConvertFrom-Json
    $ad = Get-Content $archivoAdmin -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $sb.SUPABASE_URL -or -not $ad.ADMIN_TOKEN) {
        throw 'Los archivos de config no tienen SUPABASE_URL o ADMIN_TOKEN.'
    }
    return @{ Url = $sb.SUPABASE_URL.TrimEnd('/'); Clave = $sb.SUPABASE_PUBLISHABLE_KEY; Token = $ad.ADMIN_TOKEN }
}

function Confirmar-Produccion([string]$Texto) {
    Write-Host 'Vas a tocar PRODUCCIÓN.' -ForegroundColor Yellow
    $escrito = Read-Host "Escribe '$Texto' para confirmar"
    if ($escrito -ne $Texto) { throw 'No coincide. Se canceló.' }
}

# Devuelve el objeto de respuesta o lanza un error con el mensaje en español.
function Llamar-AdminCuentas($Cfg, [hashtable]$Datos) {
    $json = $Datos | ConvertTo-Json -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $cabeceras = @{ 'x-admin-token' = $Cfg.Token; 'apikey' = $Cfg.Clave }
    try {
        return Invoke-RestMethod -Uri "$($Cfg.Url)/functions/v1/admin-cuentas" -Method Post `
            -Headers $cabeceras -ContentType 'application/json; charset=utf-8' -Body $bytes
    } catch {
        $mensaje = $_.Exception.Message
        $resp = $_.Exception.Response
        if ($resp) {
            try {
                $lector = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
                $e = $lector.ReadToEnd() | ConvertFrom-Json
                $mensaje = "$($e.mensaje) [$($e.error)] (HTTP $([int]$resp.StatusCode))"
            } catch { }
        }
        throw $mensaje
    }
}

function Mostrar-Contrasena([string]$Correo, [string]$Contrasena) {
    Write-Host "  Correo:               $Correo"
    Write-Host "  Contraseña temporal:  $Contrasena" -ForegroundColor Cyan
    Write-Host 'Entrégala en persona; la app pedirá cambiarla al entrar.' -ForegroundColor Yellow
    Write-Host 'No se volverá a mostrar.'
}
