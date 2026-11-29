param([switch]$ReplaceAuth)
# Chỉ restart identity 8083 đã xác minh; giữ nguyên gateway và các service học.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$jar="$root\services\auth-service\target\tnenglish-auth-service-0.0.1-SNAPSHOT.jar"
if(-not(Test-Path $jar)){throw 'Package auth-service first.'}
$processIds=@(Get-NetTCPConnection -LocalPort 8083 -State Listen -ErrorAction SilentlyContinue|Select-Object -ExpandProperty OwningProcess -Unique)
foreach($processId in $processIds){
 $process=Get-CimInstance Win32_Process -Filter "ProcessId=$processId"
 if($process.CommandLine -notmatch 'com\.example\.tnenglish\.authservice\.AuthServiceApplication|tnenglish-auth-service[^ ]*\.jar'){throw 'Port 8083 belongs to a different process.'}
 if(-not $ReplaceAuth){throw 'Auth running; explicit -ReplaceAuth required.'}
}
$env:SERVER_PORT='8083';$env:SPRING_JPA_HIBERNATE_DDL_AUTO='none'
foreach($processId in $processIds){Stop-Process -Id $processId -Force}
Set-Location $root
Write-Output 'Starting local auth-service 8083; schema changes only through migration 114.'
& 'C:\Program Files\Java\jdk-21.0.11\bin\java.exe' '-Dfile.encoding=UTF-8' -jar $jar
exit $LASTEXITCODE
