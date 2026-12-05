param(
    [string]$DatabaseHost = 'localhost',
    [int]$DatabasePort = 5432,
    [string]$AdminUser = 'postgres'
)
$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.env')) {
    throw 'backend/.env already exists. Edit its DATABASE_URL to use an existing database, then run npm run migrate and npm run seed.'
}
$secret = Read-Host 'PostgreSQL administrator password (input is hidden)' -AsSecureString
$pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
$previous = @{}
foreach ($key in @('PGHOST','PGPORT','PGUSER','PGPASSWORD')) { $previous[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
try {
    $env:PGHOST = $DatabaseHost
    $env:PGPORT = [string]$DatabasePort
    $env:PGUSER = $AdminUser
    $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    Push-Location $PSScriptRoot
    try {
        node src/setup-local.js
        if ($LASTEXITCODE -ne 0) { throw 'Local database setup failed. See the message above.' }
        npm run migrate
        if ($LASTEXITCODE -ne 0) { throw 'Schema migration failed.' }
        npm run seed
        if ($LASTEXITCODE -ne 0) { throw 'Seed failed.' }
        Write-Host 'CampusFix is ready. Demo login password is the SEED_PASSWORD in backend/.env. Run npm start.'
    } finally { Pop-Location }
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process') }
}
