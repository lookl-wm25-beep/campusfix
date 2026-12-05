param([string]$LanIp = '192.168.100.30')
$ErrorActionPreference = 'Stop'
[void][System.Net.IPAddress]::Parse($LanIp)
$projectRoot = Split-Path -Parent $PSScriptRoot
$certRoot = Join-Path $projectRoot '.local/https'
New-Item -ItemType Directory -Force -Path $certRoot | Out-Null
$openssl = 'C:/Program Files/Git/usr/bin/openssl.exe'
if (-not (Test-Path $openssl)) { throw 'OpenSSL from Git for Windows is required.' }
Push-Location $certRoot
try {
    if (-not (Test-Path 'rootCA.pem')) {
        & $openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 3650 -keyout rootCA-key.pem -out rootCA.pem -subj '/CN=CampusFix Local Development CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign'
        if ($LASTEXITCODE -ne 0) { throw 'CA generation failed.' }
    }
    & $openssl req -new -newkey rsa:2048 -nodes -keyout server-key.pem -out server.csr -subj "/CN=$LanIp"
    if ($LASTEXITCODE -ne 0) { throw 'Server key generation failed.' }
    @"
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=IP:$LanIp,IP:127.0.0.1,DNS:localhost
"@ | Set-Content -Encoding ascii server.ext
    & $openssl x509 -req -in server.csr -CA rootCA.pem -CAkey rootCA-key.pem -CAcreateserial -out server.pem -days 365 -sha256 -extfile server.ext
    if ($LASTEXITCODE -ne 0) { throw 'Certificate signing failed.' }
    & $openssl x509 -in rootCA.pem -outform der -out campusfix-ca.cer
    if ($LASTEXITCODE -ne 0) { throw 'Certificate export failed.' }
} finally { Pop-Location }
Write-Host "Certificates ready in $certRoot. Only share campusfix-ca.cer, never private key files."
