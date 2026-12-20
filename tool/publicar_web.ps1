# Compila la web y revisa que se pueda publicar. No sube nada: al terminar,
# la carpeta build\web se sube a mano al panel de Cloudflare Pages.
#
#   powershell -ExecutionPolicy Bypass -File tool\publicar_web.ps1 -Entorno dev
param(
    [ValidateSet('dev', 'prod')]
    [string]$Entorno = 'dev'
)
$ErrorActionPreference = 'Stop'

$raiz = Split-Path $PSScriptRoot -Parent
$salida = Join-Path $raiz 'build\web'
$config = Join-Path $raiz 'config'
$archivoConfig = Join-Path $config "supabase.$Entorno.json"

function Leer-Json([string]$Ruta) {
    if (-not (Test-Path $Ruta)) { throw "Falta el archivo $Ruta" }
    return Get-Content $Ruta -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Leer-Servidor($Datos) {
    if ("$($Datos.SUPABASE_URL)" -notmatch '^https://([a-z0-9]+\.supabase\.co)/?$') {
        throw 'SUPABASE_URL no es válida.'
    }
    return $Matches[1]
}

# 1. Todo lo que hay en este archivo viaja al navegador: solo los datos públicos.
$datos = Leer-Json $archivoConfig
$sobran = @($datos.PSObject.Properties.Name |
    Where-Object { $_ -notin 'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY' })
if ($sobran) { throw "supabase.$Entorno.json tiene datos que no deben publicarse: $($sobran -join ', ')" }
if ("$($datos.SUPABASE_PUBLISHABLE_KEY)" -notlike 'sb_publishable_*') {
    throw 'SUPABASE_PUBLISHABLE_KEY no es una clave pública.'
}
$servidor = Leer-Servidor $datos

# Textos que no pueden aparecer. Se leen antes de compilar, para no gastar la
# compilación si falta un archivo. Nunca se imprimen.
$prohibidos = @{}
foreach ($e in 'dev', 'prod') {
    $token = "$((Leer-Json (Join-Path $config "admin.$e.json")).ADMIN_TOKEN)"
    if (-not $token) { throw "admin.$e.json no tiene ADMIN_TOKEN." }
    $prohibidos["el token de administrador de $e"] = $token
    if ($e -ne $Entorno) {
        $otro = Leer-Servidor (Leer-Json (Join-Path $config "supabase.$e.json"))
        $prohibidos["la dirección de $e"] = $otro.Split('.')[0]
    }
}

# 2. Compilar desde cero, para no publicar restos de otra compilación.
if (Test-Path $salida) { Remove-Item $salida -Recurse -Force -Confirm:$false }
Push-Location $raiz
try {
    # --csp: sin código generado al vuelo, que _headers no permite.
    & flutter build web --release --csp --no-web-resources-cdn `
        "--dart-define-from-file=$archivoConfig" --dart-define=FUENTE_DATOS=nube
    if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación.' }
} finally {
    Pop-Location
}
Remove-Item (Join-Path $salida '.last_build_id') -Force -ErrorAction SilentlyContinue

# 3. Poner la dirección de Supabase en las cabeceras.
$cabeceras = Join-Path $salida '_headers'
$texto = [System.IO.File]::ReadAllText($cabeceras).Replace('SERVIDOR_SUPABASE', $servidor)
[System.IO.File]::WriteAllText($cabeceras, $texto, (New-Object System.Text.UTF8Encoding($false)))

# 4. Revisar lo que se va a publicar.
$problemas = @()
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$archivos = @(Get-ChildItem $salida -Recurse -File -Force)
foreach ($a in $archivos) {
    $nombre = $a.FullName.Substring($salida.Length + 1)
    if ($a.Length -gt 25MB) { $problemas += "$nombre pasa de 25 MiB" }
    $contenido = [System.IO.File]::ReadAllText($a.FullName, $latin1)
    foreach ($p in $prohibidos.GetEnumerator()) {
        if ($contenido.Contains($p.Value)) { $problemas += "$nombre contiene $($p.Key)" }
    }
    # El prefijo solo es de la librería de Supabase; con más texto es una clave.
    if ($contenido -cmatch 'sb_secret_[A-Za-z0-9_-]{8,}') { $problemas += "$nombre contiene una clave secreta" }
    # Las claves antiguas (anon y service_role) son tokens JWT.
    if ($contenido -cmatch 'eyJ[A-Za-z0-9_-]{15,}\.eyJ[A-Za-z0-9_-]{15,}') { $problemas += "$nombre contiene un token JWT" }
}
# El arrastre al panel acepta hasta 1000 archivos.
if ($archivos.Count -gt 1000) { $problemas += "Son $($archivos.Count) archivos; el panel acepta 1000" }
$codigo = [System.IO.File]::ReadAllText((Join-Path $salida 'main.dart.js'), $latin1)
if (-not $codigo.Contains($servidor)) { $problemas += "main.dart.js no apunta a $Entorno" }

if ($problemas) {
    $problemas | ForEach-Object { Write-Host "- $_" -ForegroundColor Red }
    throw 'NO publicar: hay problemas en build\web.'
}

$mb = [math]::Round(($archivos | Measure-Object Length -Sum).Sum / 1MB, 1)
Write-Host "Lista para publicar ($Entorno): $salida" -ForegroundColor Green
Write-Host "$($archivos.Count) archivos, $mb MB. Sin claves secretas."
