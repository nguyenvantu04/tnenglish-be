param([switch]$ReplaceShadowing)
# Restart DUY NHẤT Shadowing 8082 đã xác minh danh tính; không đưa key vào argv/log.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$jar="$root\services\shadowing-service\target\tnenglish-shadowing-service-0.0.1-SNAPSHOT.jar"
if(-not(Test-Path $jar)){throw 'Package Shadowing first.'}
$processIds=@(Get-NetTCPConnection -LocalPort 8082 -State Listen -ErrorAction SilentlyContinue|Select-Object -ExpandProperty OwningProcess -Unique)
foreach($processId in $processIds){
 $process=Get-CimInstance Win32_Process -Filter "ProcessId=$processId"
 if($process.CommandLine -notmatch 'com\.example\.tnenglish\.shadowingservice\.ShadowingServiceApplication|tnenglish-shadowing-service[^ ]*\.jar'){throw 'Port 8082 belongs to a different process.'}
 if(-not $ReplaceShadowing){throw 'Shadowing running; explicit -ReplaceShadowing required.'}
}
$ffmpeg=Get-Command ffmpeg -ErrorAction Stop;$ffprobe=Get-Command ffprobe -ErrorAction Stop
$env:FFMPEG_PATH=$ffmpeg.Source;$env:FFPROBE_PATH=$ffprobe.Source
$env:PERSONAL_MEDIA_ROOT="$root\private-media\personal"
$env:SERVER_PORT='8082';$env:SPRING_JPA_HIBERNATE_DDL_AUTO='none'
foreach($processId in $processIds){Stop-Process -Id $processId -Force}
Set-Location $root
Write-Output 'Starting local Shadowing 8082 with personal-media module; other services unchanged.'
& 'C:\Program Files\Java\jdk-21.0.11\bin\java.exe' '-Dfile.encoding=UTF-8' -jar $jar
exit $LASTEXITCODE
