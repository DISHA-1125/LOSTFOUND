$ErrorActionPreference = 'Stop'
$url = 'http://localhost:8080'
$healthUrl = 'http://127.0.0.1:8080/api/health'

function Test-SilentPing {
    try {
        return (Invoke-RestMethod $healthUrl -TimeoutSec 2).status -eq 'ok'
    } catch {
        return $false
    }
}

if (-not (Test-SilentPing)) {
    if (-not (Test-Path (Join-Path $PSScriptRoot 'build/web/index.html'))) {
        throw 'Build the Flutter web app before starting Silent Ping.'
    }
    $data = Join-Path $PSScriptRoot 'data.local'
    New-Item $data -ItemType Directory -Force | Out-Null
    $node = (Get-Command node.exe).Source
    $errors = Join-Path $data 'server-error.log'
    $process = Start-Process -FilePath $node -ArgumentList 'server.mjs' `
        -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $data 'server.log') -RedirectStandardError $errors
    Set-Content -LiteralPath (Join-Path $data 'server.pid') -Value $process.Id
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        if (Test-SilentPing) { break }
        if ($process.HasExited) { throw (Get-Content -Raw $errors) }
        Start-Sleep -Milliseconds 250
    }
    if (-not (Test-SilentPing)) { throw "Silent Ping did not respond at $url." }
}

Write-Output "Silent Ping is running at $url"
