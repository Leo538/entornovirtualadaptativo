[CmdletBinding()]
param([switch]$ActualizarCatalogo)
$ErrorActionPreference = 'Stop'
$envLocal = Join-Path $PSScriptRoot '.env'
if (-not (Test-Path -LiteralPath $envLocal)) {
    $valores = @(
        "POSTGRES_PASSWORD=$([guid]::NewGuid().ToString('N'))"
        "ALUMNO10_PASSWORD=$([guid]::NewGuid().ToString('N').Substring(0,12))"
        "ALUMNO11_PASSWORD=$([guid]::NewGuid().ToString('N').Substring(0,12))"
        'POSTGRES_PORT=55432'
        'API_PORT=5180'
    )
    [IO.File]::WriteAllLines($envLocal, $valores, [Text.UTF8Encoding]::new($false))
}

$directorio = Join-Path $PSScriptRoot 'datos'
if (-not (Test-Path -LiteralPath $directorio)) {
    New-Item -ItemType Directory -Path $directorio | Out-Null
}
$catalogo = Join-Path $directorio 'LECTURAS_TIPOLOGIAS_TEXTUALES.json'
if ($ActualizarCatalogo -or -not (Test-Path -LiteralPath $catalogo)) {
    $url = 'https://raw.githubusercontent.com/Papuxking/virtual-world-reading-ai-backend/main/LECTURAS_TIPOLOGIAS_TEXTUALES.json'
    $datos = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 60
    $memoria = [IO.MemoryStream]::new()
    $datos.RawContentStream.CopyTo($memoria)
    $bytes = $memoria.ToArray()
    $json = [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
    if (-not ($json.readings | Where-Object id -eq 20)) { throw 'Falta la lectura 20.' }
    [IO.File]::WriteAllBytes($catalogo, $bytes)
}
Write-Host 'Configuracion local lista. Las claves de prueba estan en services/api/.env.'
