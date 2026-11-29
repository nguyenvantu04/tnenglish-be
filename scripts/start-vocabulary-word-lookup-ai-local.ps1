param([string]$Root = (Split-Path -Parent $PSScriptRoot))
# Chỉ khởi động Vocabulary; không package, migration, thay DB hay tự dừng listener.
$ErrorActionPreference='Stop'
$root=(Resolve-Path $Root).Path
if (@(Get-NetTCPConnection -LocalPort 8085 -State Listen -ErrorAction SilentlyContinue).Count -gt 0) { throw 'Port 8085 is already occupied; no process changed.' }
# Nạp cấu hình local hiện có vào environment, không đưa secrets vào argv hoặc log.
foreach ($line in [IO.File]::ReadAllLines("$root\.env")) {
  if ($line -match '^\s*([A-Z][A-Z0-9_]*)\s*=(.*)$') {
    $name=$Matches[1]; $value=$Matches[2].Trim()
    if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) { $value=$value.Substring(1,$value.Length-2) }
    [Environment]::SetEnvironmentVariable($name,$value,'Process')
  }
}
# Chỉ bật tra từ; không thay công tắc tạo bài đọc hoặc ghi .env. Dùng bộ text provider local hiện có.
$env:VOCABULARY_WORD_LOOKUP_AI_ENABLED='true'
$env:VOCABULARY_WORD_LOOKUP_AI_BASE_URL=$env:SPEAKING_TEXT_BASE_URL
$env:VOCABULARY_WORD_LOOKUP_AI_API_KEY=$env:SPEAKING_TEXT_API_KEY
$env:VOCABULARY_WORD_LOOKUP_AI_MODEL=$env:SPEAKING_TEXT_MODEL
if (-not $env:VOCABULARY_WORD_LOOKUP_AI_BASE_URL -or -not $env:VOCABULARY_WORD_LOOKUP_AI_API_KEY -or -not $env:VOCABULARY_WORD_LOOKUP_AI_MODEL) { throw 'Incomplete existing text provider; not starting.' }
$jar="$root\services\vocabulary-service\target\tnenglish-vocabulary-service-0.0.1-SNAPSHOT.jar"
if (-not (Test-Path $jar)) { throw 'Missing packaged vocabulary JAR.' }
Set-Location $root
Write-Output 'Starting vocabulary only; existing .env; Hibernate validate; SQL init never; credentials suppressed.'
& java '-Dfile.encoding=UTF-8' -jar $jar '--server.port=8085' '--spring.jpa.hibernate.ddl-auto=validate' '--spring.sql.init.mode=never'
exit $LASTEXITCODE
