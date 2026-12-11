param([switch]$Background, [switch]$SkipPhonePreview)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$localRoot = Join-Path $projectRoot '.local'
$pgCtl = Join-Path $localRoot 'pgsql/bin/pg_ctl.exe'
$dataRoot = Join-Path $localRoot 'pgdata'
if (-not (Test-Path -LiteralPath $pgCtl)) { throw 'Project-local PostgreSQL is not installed. See README.md for setup options.' }
# Git archives omit empty directories required by an existing PostgreSQL cluster.
# Recreate directories only; never initialize or overwrite the bundled data.
if (-not (Test-Path (Join-Path $dataRoot 'PG_VERSION'))) {
    throw 'Bundled PostgreSQL data is missing. Download the complete assignment.'
}
foreach ($directory in @(
    'pg_commit_ts', 'pg_dynshmem', 'pg_notify', 'pg_replslot', 'pg_serial',
    'pg_snapshots', 'pg_stat', 'pg_stat_tmp', 'pg_tblspc', 'pg_twophase',
    'pg_logical/mappings', 'pg_logical/snapshots', 'pg_wal/archive_status',
    'pg_wal/summaries'
)) {
    New-Item -ItemType Directory -Path (Join-Path $dataRoot $directory) -Force | Out-Null
}
& $pgCtl -D $dataRoot status | Out-Null
if ($LASTEXITCODE -ne 0) {
    $databaseLog = Join-Path $localRoot 'postgres.log'
    $process = Start-Process -FilePath $pgCtl -ArgumentList @('-D', ('"' + $dataRoot + '"'), '-l', ('"' + $databaseLog + '"'), '-w', 'start') -WindowStyle Hidden -PassThru
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) { throw 'PostgreSQL failed to start. Check .local/postgres.log.' }
}
if ($Background) {
    $backendRoot = Join-Path $projectRoot 'backend'
    if (-not $SkipPhonePreview -and (Select-String -Path (Join-Path $backendRoot '.env') -Pattern '^LOCAL_WEB_PREVIEW=1$' -Quiet)) {
        $phoneBundle = Join-Path $projectRoot 'build/mobile-web/main.dart.js'
        $phoneSources = @(Get-ChildItem (Join-Path $projectRoot 'lib'), (Join-Path $projectRoot 'web') -Recurse -File) + @(Get-Item (Join-Path $projectRoot 'pubspec.lock'), (Join-Path $PSScriptRoot 'build-phone-preview.ps1'), (Join-Path $backendRoot '.env'))
        if (-not (Test-Path $phoneBundle) -or ($phoneSources | Where-Object { $_.LastWriteTimeUtc -gt (Get-Item $phoneBundle).LastWriteTimeUtc } | Select-Object -First 1)) {
            & (Join-Path $PSScriptRoot 'build-phone-preview.ps1')
        }
    }
    $port = 3000
    $portLine = Get-Content (Join-Path $backendRoot '.env') | Where-Object { $_ -match '^PORT=\d+$' } | Select-Object -First 1
    if ($portLine) { $port = [int]($portLine -replace '^PORT=', '') }
    $healthUrl = "http://127.0.0.1:$port/health"
    function Test-BackendHealth {
        try { return (Invoke-RestMethod $healthUrl -TimeoutSec 2).status -eq 'ok' }
        catch { return $false }
    }
    if (Test-BackendHealth) {
        Write-Host "CampusFix backend already running on port $port."
        exit 0
    }
    if (Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
        throw "Port $port is occupied but the backend is unhealthy. Check the existing server before retrying."
    }
    $node = (Get-Command node.exe -ErrorAction Stop).Source
    $backendProcess = Start-Process -FilePath $node -ArgumentList @('--env-file=.env', 'src/server.js') -WorkingDirectory $backendRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $localRoot 'backend.log') -RedirectStandardError (Join-Path $localRoot 'backend-error.log') -PassThru
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        if (Test-BackendHealth) {
            Write-Host "CampusFix backend ready on port $port (PID $($backendProcess.Id))."
            exit 0
        }
        $backendProcess.Refresh()
        if ($backendProcess.HasExited) { break }
        Start-Sleep -Milliseconds 500
    }
    throw 'Backend did not become ready. See .local/backend-error.log.'
}
Push-Location (Join-Path $projectRoot 'backend')
try { npm start } finally { Pop-Location }
