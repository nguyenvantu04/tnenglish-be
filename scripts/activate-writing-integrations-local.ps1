param([switch]$Activate)
# Khởi chạy lại CHỈ Gateway/API đã xác minh identity, giữ nguyên Java/classpath/config arguments đang dùng.
# Không in command line; các tiến trình của IntelliJ khác không bị chạm. Source hiện tại phải đã package thành công.
$ErrorActionPreference='Stop'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class WritingArgv {
 [DllImport("shell32.dll",SetLastError=true)] static extern IntPtr CommandLineToArgvW([MarshalAs(UnmanagedType.LPWStr)]string s,out int n);
 [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr p);
 public static string[] Parse(string s){int n;IntPtr p=CommandLineToArgvW(s,out n);if(p==IntPtr.Zero)throw new Exception("argv unavailable");try{var a=new string[n];for(int i=0;i<n;i++)a[i]=Marshal.PtrToStringUni(Marshal.ReadIntPtr(p,i*IntPtr.Size));return a;}finally{LocalFree(p);}}
}
'@
$root=Split-Path -Parent $PSScriptRoot
$directory=Join-Path $root '.local\writing-cutover'
New-Item -ItemType Directory -Force $directory|Out-Null
$targets=@(@{Port=8080;Main='com.example.tnenglish.gateway.GatewayApplication';Name='gateway'},@{Port=8081;Main='com.example.tnenglish.TnenglishApplication';Name='api'})
$launches=@()
foreach($target in $targets){
 $ids=@(Get-NetTCPConnection -LocalPort $target.Port -State Listen -ErrorAction Stop|Select-Object -ExpandProperty OwningProcess -Unique)
 if($ids.Count -ne 1){throw 'Unexpected listener count; refusing cutover.'}
 $process=Get-CimInstance Win32_Process -Filter "ProcessId=$($ids[0])"
 $argv=[WritingArgv]::Parse($process.CommandLine)
 if($argv -notcontains $target.Main){throw 'Unexpected process identity; refusing cutover.'}
 $filtered=@($argv|Select-Object -Skip 1|Where-Object{$_ -notmatch '^-agentlib:jdwp=' -and $_ -notmatch '^-javaagent:.*idea_rt\.jar'})
 # Các launcher mới không phụ thuộc IntelliJ; không tái mở debugger/IDE port.
 Write-Output ("Ready "+$target.Name+" port="+$target.Port+" pid="+$process.ProcessId+" args="+$filtered.Count+"; values suppressed.")
 $launches+=@{Id=$process.ProcessId;Executable=$process.ExecutablePath;Args=$filtered;Name=$target.Name;Port=$target.Port}
}
if(-not $Activate){Write-Output 'Preflight only; pass -Activate after packaging.';exit 0}
foreach($launch in $launches){
 # Bảo toàn lệnh khởi chạy trong file local bị gitignore, không in ra log.
 $launch|ConvertTo-Json -Depth 4|Set-Content (Join-Path $directory ($launch.Name+'-launch.json')) -Encoding UTF8
 Stop-Process -Id $launch.Id -Force
 $arguments=($launch.Args|ForEach-Object{'"'+($_ -replace '"','\"')+'"'}) -join ' '
 $process=Start-Process -FilePath $launch.Executable -ArgumentList $arguments -WorkingDirectory $root -RedirectStandardOutput (Join-Path $directory ($launch.Name+'.log')) -RedirectStandardError (Join-Path $directory ($launch.Name+'.err.log')) -PassThru
 Write-Output ('Started '+$launch.Name+' pid='+$process.Id+' port='+$launch.Port+'; configuration preserved, log values suppressed.')
}
