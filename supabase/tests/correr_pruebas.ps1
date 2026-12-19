# Corre las pruebas pgTAP contra el proyecto de DESARROLLO sin Docker.
# Existe porque "supabase test db --remote" necesita Docker y aquí no hay.
# Cada archivo se transforma para que sus resultados se guarden en una tabla
# temporal y se lee todo con "supabase db query". Como el archivo hace "begin;"
# y nunca "commit", al terminar la conexión todo se deshace.
#
# Uso: .\correr_pruebas.ps1 [archivo1.test.sql archivo2.test.sql ...]

param([string[]]$Archivos)

$ErrorActionPreference = 'Continue'
$cli = 'C:\src\supabase\supabase.exe'
# A propósito solo se lee el archivo de DESARROLLO, para que nunca corra en producción.
$archivoConfig = Join-Path $PSScriptRoot '..\..\config\supabase.dev.json'
$proyecto = $null
if (Test-Path $archivoConfig) {
    try {
        $cfg = Get-Content $archivoConfig -Raw | ConvertFrom-Json
        if ("$($cfg.SUPABASE_URL)" -match '^https://([a-z0-9]+)\.supabase\.co') { $proyecto = $Matches[1] }
    } catch { }
}
if (-not $proyecto) {
    Write-Host 'Falta config/supabase.dev.json; ver fase 21 del plan' -ForegroundColor Red
    exit 1
}
$raiz = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not $Archivos -or $Archivos.Count -eq 0) {
    $Archivos = Get-ChildItem (Join-Path $raiz 'database') -Filter '*.test.sql' |
        Sort-Object Name | ForEach-Object { $_.FullName }
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$resumen = @()
$fallos = 0
$totalOk = 0

foreach ($archivo in $Archivos) {
    $nombre = Split-Path -Leaf $archivo
    Write-Host ""
    Write-Host "=== $nombre ===" -ForegroundColor Cyan

    # Versión transformada del archivo.
    $lineas = [System.IO.File]::ReadAllLines((Resolve-Path $archivo).Path, $utf8)
    $nuevas = New-Object System.Collections.Generic.List[string]
    $beginPuesto = $false
    foreach ($l in $lineas) {
        if ($l -match '^rollback;\s*$') { continue }
        if ($l -match '^select ') {
            $nuevas.Add('insert into _tap (t) ' + $l)
        } else {
            $nuevas.Add($l)
        }
        if (-not $beginPuesto -and $l -match '^begin;\s*$') {
            $beginPuesto = $true
            $nuevas.Add('create temp table _tap (ts timestamptz not null default clock_timestamp(), t text);')
            $nuevas.Add('grant all on _tap to authenticated, anon;')
        }
    }
    $nuevas.Add('select t from _tap order by ts;')
    $temporal = Join-Path $env:TEMP ("pgtap_" + [guid]::NewGuid().ToString('N') + '.sql')
    $errTemp = $temporal + '.err'
    [System.IO.File]::WriteAllLines($temporal, $nuevas, $utf8)

    $ok = 0; $noOk = 0; $plan = -1; $problema = $null
    try {
        $salida = & $cli db query "--remote=$proyecto" --yes -o json -f $temporal 2>$errTemp
        $codigo = $LASTEXITCODE
        $texto = ($salida | Out-String).Trim()
        $errores = ''
        if (Test-Path $errTemp) { $errores = (Get-Content $errTemp -Raw) }
        $json = $null
        try { $json = $texto | ConvertFrom-Json } catch { }
        if ($codigo -ne 0 -or $null -eq $json -or $null -eq $json.rows) {
            $problema = "La consulta falló (código $codigo): $texto $errores"
        } else {
            foreach ($fila in $json.rows) {
                $t = [string]$fila.t
                Write-Host $t
                if ($t -match '^not ok') { $noOk++ }
                elseif ($t -match '^ok') { $ok++ }
                elseif ($t -match '^1\.\.(\d+)') { $plan = [int]$Matches[1] }
            }
            if ($plan -lt 0) { $problema = 'No se encontró el plan (1..N).' }
            elseif ($plan -ne ($ok + $noOk)) {
                $problema = "El plan dice $plan pruebas pero se corrieron $($ok + $noOk)."
            }
        }
    } catch {
        $problema = "Error al correr: $($_.Exception.Message)"
    } finally {
        Remove-Item $temporal, $errTemp -ErrorAction SilentlyContinue
    }

    if ($problema) { Write-Host $problema -ForegroundColor Red }
    $bien = ($null -eq $problema) -and ($noOk -eq 0)
    if (-not $bien) { $fallos++ }
    $totalOk += $ok
    $resumen += [pscustomobject]@{ Archivo = $nombre; Ok = $ok; NoOk = $noOk; Estado = $(if ($bien) { 'PASA' } else { 'FALLA' }) }
}

Write-Host ""
Write-Host "=== Resumen ===" -ForegroundColor Cyan
$resumen | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Total ok: $totalOk. Archivos con fallos: $fallos."
if ($fallos -gt 0) { exit 1 }
exit 0
