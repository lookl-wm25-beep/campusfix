$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Get-Command node.exe -ErrorAction Stop | Out-Null
$npm = (Get-Command npm.cmd -ErrorAction Stop).Source
Push-Location (Join-Path $projectRoot 'backend')
try {
    if (-not (Test-Path 'node_modules/express/package.json')) {
        & $npm ci
        if ($LASTEXITCODE -ne 0) { throw 'Backend dependency installation failed.' }
    }
} finally { Pop-Location }
& (Join-Path $PSScriptRoot 'start-local.ps1') -Background -SkipPhonePreview
