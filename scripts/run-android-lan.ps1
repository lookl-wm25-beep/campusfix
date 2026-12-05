param(
    [string]$DeviceId,
    [string]$InterfaceAlias,
    [ValidateRange(1, 65535)][int]$Port = 3000,
    [switch]$PrintOnly
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

# Use an active physical adapter rather than a VPN or virtual machine adapter.
$adapters = @(Get-NetAdapter -Physical | Where-Object Status -eq 'Up')
if ($InterfaceAlias) {
    $adapters = @($adapters | Where-Object Name -eq $InterfaceAlias)
}
$candidates = @(foreach ($adapter in $adapters) {
    $config = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex
    if (-not $config.IPv4DefaultGateway) { continue }
    $ipInterface = Get-NetIPInterface -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4
    $routes = @(Get-NetRoute -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue)
    if (-not $routes.Count) { continue }
    $routeMetric = ($routes | Measure-Object RouteMetric -Minimum).Minimum
    foreach ($address in $config.IPv4Address) {
        if ($address.IPAddress -match '^(127\.|169\.254\.|0\.)') { continue }
        [pscustomobject]@{
            Address = $address.IPAddress
            Adapter = $adapter.Name
            Metric = [int]$ipInterface.InterfaceMetric + [int]$routeMetric
        }
    }
})
if (-not $candidates.Count) {
    throw 'No active physical IPv4 network with a gateway was found. Connect to Wi-Fi or Ethernet. If supplied, check -InterfaceAlias.'
}
$selected = $candidates | Sort-Object Metric, Adapter, Address | Select-Object -First 1

$envFile = Join-Path $projectRoot 'backend/.env'
if (-not $PSBoundParameters.ContainsKey('Port') -and (Test-Path -LiteralPath $envFile)) {
    $portLine = Get-Content -LiteralPath $envFile | Where-Object { $_ -match '^PORT=\d+$' } | Select-Object -First 1
    if ($portLine) {
        $Port = [int]($portLine -replace '^PORT=', '')
        if ($Port -lt 1 -or $Port -gt 65535) { throw 'Invalid PORT in backend/.env.' }
    }
}
$apiUrl = 'http://{0}:{1}' -f $selected.Address, $Port
Write-Host "Network: $($selected.Adapter)"
Write-Host "API_URL: $apiUrl"
if ($candidates.Count -gt 1) {
    Write-Host 'Multiple addresses found. Use -InterfaceAlias to select the network shared with your phone.'
}
if ($PrintOnly) { return }
if (-not $DeviceId) {
    throw 'Provide -DeviceId from flutter devices. Use a physical Android device connected by USB with USB debugging enabled.'
}

$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
$flutter = if ($flutterCommand) { $flutterCommand.Source } else { $null }
if (-not $flutter) {
    $properties = Join-Path $projectRoot 'android/local.properties'
    if (Test-Path -LiteralPath $properties) {
        $sdkLine = Get-Content -LiteralPath $properties | Where-Object { $_ -like 'flutter.sdk=*' } | Select-Object -First 1
        if ($sdkLine) {
            $sdkRoot = ($sdkLine -replace '^flutter.sdk=', '').Replace('\\', '\').Replace('\:', ':')
            $flutter = Join-Path $sdkRoot 'bin/flutter.bat'
        }
    }
}
if (-not $flutter -or -not (Test-Path -LiteralPath $flutter)) {
    throw 'Flutter was not found. Add Flutter to PATH or configure android/local.properties for this computer.'
}

try {
    $health = Invoke-RestMethod -Uri "$apiUrl/health" -TimeoutSec 5
    if ($health.status -ne 'ok') { throw 'Unexpected health response.' }
} catch {
    throw "Backend is unavailable at $apiUrl. Start PostgreSQL and backend (npm start); ensure HOST=0.0.0.0 in backend/.env."
}

Push-Location $projectRoot
try {
    $deviceOutput = & $flutter devices --machine
    if ($LASTEXITCODE -ne 0) { throw 'Flutter could not list devices.' }
    $devices = ($deviceOutput -join "`n") | ConvertFrom-Json
    $device = $devices | Where-Object { $_.id -eq $DeviceId } | Select-Object -First 1
    if (-not $device -or $device.targetPlatform -notlike 'android*' -or $device.emulator) {
        throw 'DeviceId must identify a connected physical Android phone. For an emulator use API_URL=http://10.0.2.2:3000.'
    }
    Write-Host 'Keep the phone on the selected network. After changing Wi-Fi, stop this run and run this script again.'
    & $flutter run -d $DeviceId "--dart-define=API_URL=$apiUrl"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter run failed. See the output above.' }
} finally {
    Pop-Location
}
