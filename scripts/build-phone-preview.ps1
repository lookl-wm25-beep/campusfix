$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sdkLine = Get-Content (Join-Path $projectRoot 'android/local.properties') | Where-Object { $_ -like 'flutter.sdk=*' } | Select-Object -First 1
if (-not $sdkLine) { throw 'Flutter SDK not configured in android/local.properties.' }
$sdkRoot = ($sdkLine -replace '^flutter.sdk=', '').Replace('\\', '\')
Push-Location $projectRoot
try {
    $googleLine = Get-Content (Join-Path $projectRoot 'backend/.env') | Where-Object { $_ -like 'GOOGLE_CLIENT_ID=*' } | Select-Object -First 1
    $googleClientId = ($googleLine -replace '^GOOGLE_CLIENT_ID=', '').Trim()
    & (Join-Path $sdkRoot 'bin/cache/dart-sdk/bin/dart.exe') (Join-Path $sdkRoot 'bin/cache/flutter_tools.snapshot') build web --release --no-pub --no-web-resources-cdn --base-href=/mobile/ --output=build/mobile-web "--dart-define=GOOGLE_CLIENT_ID=$googleClientId"
    if ($LASTEXITCODE -ne 0) { throw 'Phone preview build failed.' }
} finally { Pop-Location }
