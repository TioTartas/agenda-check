# Funciones compartidas por respaldar.ps1 y restaurar.ps1.
. (Join-Path $PSScriptRoot '..\functions\_comun.ps1')

$Cli = 'C:\src\supabase\supabase.exe'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

# Identificador del proyecto, sacado de config/supabase.<entorno>.json.
function Leer-Proyecto([string]$Entorno) {
    $archivo = Join-Path $PSScriptRoot "..\..\config\supabase.$Entorno.json"
    if (-not (Test-Path $archivo)) { throw "Falta el archivo $archivo" }
    $url = "$((Get-Content $archivo -Raw -Encoding UTF8 | ConvertFrom-Json).SUPABASE_URL)"
    if ($url -notmatch '^https://([a-z0-9]+)\.supabase\.co') { throw 'SUPABASE_URL no es válida.' }
    return $Matches[1]
}

# Corre un archivo SQL. Devuelve el código de salida y lo que escribió la CLI.
function Correr-Sql([string]$Proyecto, [string]$Sql, [switch]$SoloLectura) {
    $temporal = [System.IO.Path]::GetTempFileName()
    $errores = [System.IO.Path]::GetTempFileName()
    $antes = [Console]::OutputEncoding
    try {
        [System.IO.File]::WriteAllText($temporal, $Sql, $Utf8)
        [Console]::OutputEncoding = $Utf8
        $permiso = if ($SoloLectura) { '--read-only' } else { '--yes' }
        $ErrorActionPreference = 'Continue'
        $salida = & $Cli db query --file $temporal "--remote=$Proyecto" $permiso -o json --agent no 2> $errores
        $codigo = $LASTEXITCODE
        return @{
            Codigo  = $codigo
            Salida  = ($salida -join "`n")
            Errores = [System.IO.File]::ReadAllText($errores)
        }
    } finally {
        [Console]::OutputEncoding = $antes
        # Pueden llevar datos de clientes.
        Remove-Item $temporal, $errores -Force -ErrorAction SilentlyContinue
    }
}
