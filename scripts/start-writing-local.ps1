param([switch]$ReplaceWriting)
# Chỉ khởi chạy Writing; không dừng service khác. Không in credential hoặc đưa key vào argv.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$text=Get-Content "$root\services\speaking-service\src\main\resources\application.yaml" -Raw
function Setting([string]$key) {
 $m=[regex]::Match($text,'(?m)^\s*'+[regex]::Escape($key)+':\s*\$\{([A-Z0-9_]+):([^\r\n}]*)\}\s*$')
 if (-not $m.Success) { throw 'Cannot resolve existing text provider.' }
 $value=[Environment]::GetEnvironmentVariable($m.Groups[1].Value)
 if ($value) { return $value };return $m.Groups[2].Value
}
if (-not $env:WRITING_AI_BASE_URL) { $env:WRITING_AI_BASE_URL=Setting 'text-base-url' }
if (-not $env:WRITING_AI_API_KEY) { $env:WRITING_AI_API_KEY=Setting 'text-api-key' }
if (-not $env:WRITING_AI_MODEL) { $env:WRITING_AI_MODEL=Setting 'text-model' }
if (-not $env:WRITING_AI_BASE_URL -or -not $env:WRITING_AI_API_KEY -or -not $env:WRITING_AI_MODEL) { throw 'Incomplete Writing provider configuration.' }
$env:WRITING_AI_ENABLED='true';$env:WRITING_WORKER_ENABLED='true';$env:WRITING_ADDRESS='127.0.0.1'
$jar="$root\services\writing-service\target\tnenglish-writing-service-0.0.1-SNAPSHOT.jar"
if (-not (Test-Path $jar)) { throw 'Package Writing before starting.' }
$listeners=@(Get-NetTCPConnection -LocalPort 8088 -State Listen -ErrorAction SilentlyContinue)
$processIds=@($listeners|Select-Object -ExpandProperty OwningProcess -Unique)
foreach ($processId in $processIds) {
 $process=Get-CimInstance Win32_Process -Filter "ProcessId=$processId"
 if ($process.CommandLine -notmatch 'com\.example\.tnenglish\.writingservice\.WritingApplication|tnenglish-writing-service[^ ]*\.jar') { throw 'Port 8088 belongs to another process.' }
 if (-not $ReplaceWriting) { throw 'Writing is already running; -ReplaceWriting required.' }
}
foreach ($processId in $processIds) { Stop-Process -Id $processId -Force }
Set-Location $root
Write-Output 'Starting local Writing on 8088 with configured text provider; credentials suppressed.'
& 'C:\Program Files\Java\jdk-21.0.11\bin\java.exe' '-Dfile.encoding=UTF-8' -jar $jar
exit $LASTEXITCODE
