param([string]$Root = (Split-Path -Parent $PSScriptRoot), [switch]$ReplaceReading)
# Chỉ khởi động Reading; không tự biên dịch, không gọi AI, không thay DB.
# Cấu hình provider hiện có được nạp vào môi trường con, không in key hoặc đưa key vào argv.
$ErrorActionPreference='Stop'
$root=(Resolve-Path $Root).Path
$text=Get-Content "$root\services\speaking-service\src\main\resources\application.yaml" -Raw
function Setting([string]$key) {
    $m=[regex]::Match($text,'(?m)^\s*'+[regex]::Escape($key)+':\s*\$\{([A-Z0-9_]+):([^\r\n}]*)\}\s*$')
    if (-not $m.Success) { throw ('Cannot resolve provider setting: '+$key) }
    $value=[Environment]::GetEnvironmentVariable($m.Groups[1].Value)
    if ($value) { return $value }
    return $m.Groups[2].Value
}
$env:READING_AI_BASE_URL=Setting 'text-base-url'
$env:READING_AI_API_KEY=Setting 'text-api-key'
$env:READING_AI_MODEL=Setting 'text-model'
$env:READING_AI_ENABLED='true'
if (-not $env:READING_AI_BASE_URL -or -not $env:READING_AI_API_KEY -or -not $env:READING_AI_MODEL) { throw 'Incomplete provider configuration.' }
$jar="$root\services\reading-service\target\tnenglish-reading-service-0.0.1-SNAPSHOT.jar"
if (-not (Test-Path $jar)) { throw 'Package Reading before starting this runner.' }
$listeners=@(Get-NetTCPConnection -LocalPort 8087 -State Listen -ErrorAction SilentlyContinue)
$processIds=@($listeners | Select-Object -ExpandProperty OwningProcess -Unique)
foreach ($processId in $processIds) {
    $process=Get-CimInstance Win32_Process -Filter "ProcessId=$processId"
    if ($process.CommandLine -notmatch 'com\.example\.tnenglish\.readingservice\.ReadingApplication|tnenglish-reading-service[^ ]*\.jar') {
        throw 'Port 8087 is owned by a non-Reading process. Refusing to stop it.'
    }
    if (-not $ReplaceReading) { throw 'Reading is running. Explicit -ReplaceReading is required.' }
}
# Dừng sau khi đã xác minh TẤT CẢ listener và artifact; không dừng IntelliJ/service khác.
foreach ($processId in $processIds) { Stop-Process -Id $processId -Force }
Write-Output 'Starting Reading on 127.0.0.1:8087 with the existing text provider (credentials suppressed).'
Set-Location $root
& java '-Dfile.encoding=UTF-8' -jar $jar '--server.port=8087'
exit $LASTEXITCODE
