param([Parameter(Mandatory=$true)][string]$Version,[Parameter(Mandatory=$true)][int]$FirstNumber,[string]$Server='localhost,1433')
# Export read-only: SMO chỉ Script schema; SqlConnection chỉ SELECT bảng catalog trong allowlist.
# Không nhận mật khẩu qua argv, không gọi bootstrap lên DB nguồn, không lấy hàng từ bảng cá nhân/provider.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
if($Version -notmatch '^20\d{6}_v\d+$' -or $FirstNumber -lt 148){throw 'Invalid immutable snapshot version/number'}
$out=Join-Path $root "dbchangelog/bootstrap_$Version"
if((Test-Path $out) -and @(Get-ChildItem $out -Force|Where-Object Name -ne '.gitattributes').Count){throw 'Snapshot exists; use a NEW version and SQL numbers'}
$dir='C:\Program Files\Microsoft SQL Server\160\COM'
Add-Type -TypeDefinition @'
using System; using System.IO; using System.Reflection;
public static class BootstrapExportResolver {
 public static void Install(string dir) { AppDomain.CurrentDomain.AssemblyResolve += (sender,args) => {
  var path=Path.Combine(dir,new AssemblyName(args.Name).Name+".dll");
  return File.Exists(path)?Assembly.LoadFrom(path):null;
 }; }
}
'@
[BootstrapExportResolver]::Install($dir)
foreach($name in @('Microsoft.Identity.Client','Microsoft.Identity.Client.Extensions.Msal','Azure.Core','Azure.Identity','Microsoft.Data.SqlClient','Microsoft.SqlServer.ConnectionInfo','Microsoft.SqlServer.Smo','Microsoft.SqlServer.SmoExtended','Microsoft.SqlServer.SqlEnum')){[void][Reflection.Assembly]::LoadFrom("$dir\$name.dll")}
$user=$env:DB_USERNAME;$password=$env:DB_PASSWORD
if(-not $user -or -not $password){throw 'Set DB_USERNAME/DB_PASSWORD in environment; never pass credentials on argv'}
$sc=New-Object Microsoft.SqlServer.Management.Common.ServerConnection
$sc.ServerInstance=$Server;$sc.LoginSecure=$false;$sc.Login=$user;$sc.Password=$password;$sc.TrustServerCertificate=$true;$sc.EncryptConnection=$true;$sc.StatementTimeout=120
$smo=New-Object Microsoft.SqlServer.Management.Smo.Server $sc
$b=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$b['Data Source']=$Server;$b['Initial Catalog']='master';$b['User ID']=$user;$b['Password']=$password;$b['Encrypt']=$true;$b['TrustServerCertificate']=$true
$conn=New-Object System.Data.SqlClient.SqlConnection $b.ConnectionString
function Query([string]$sql){$cmd=$conn.CreateCommand();$cmd.CommandTimeout=90;$cmd.CommandText=$sql;$dt=New-Object System.Data.DataTable;try{$r=$cmd.ExecuteReader();try{$dt.Load($r)}finally{$r.Dispose()}}finally{$cmd.Dispose()};return ,$dt}
function Q([string]$v){return '['+$v.Replace(']',']]')+']'}
function Literal($value){
 if($null -eq $value -or $value -is [DBNull]){return 'NULL'}
 if($value -is [bool]){if($value){return '1'}else{return '0'}}
 if($value -is [byte[]]){return '0x'+([BitConverter]::ToString($value).Replace('-',''))}
 if($value -is [datetime]){return "N'"+$value.ToString('yyyy-MM-ddTHH:mm:ss.fffffff',[Globalization.CultureInfo]::InvariantCulture)+"'"}
 if($value -is [datetimeoffset]){return "N'"+$value.ToString('o',[Globalization.CultureInfo]::InvariantCulture)+"'"}
 if($value -is [string] -or $value -is [guid]){return "N'"+([string]$value).Replace("'","''")+"'"}
 return ([IFormattable]$value).ToString($null,[Globalization.CultureInfo]::InvariantCulture)
}
$shared=@('cefr_levels','learning_goals','module_topics','topics','topic_sync_state','content_classifications','content_learning_goals')
$allow=@{
 tnenglish=@('categories','topics','topic_revision');tnenglish_auth=@();
 tnenglish_dictation=$shared+@('dictation_lessons','dictation_sentences','dictation_lesson_topics','practice_content_versions','practice_content_links');
 tnenglish_shadowing=$shared+@('shadowing_lessons','shadowing_sentences');
 tnenglish_vocabulary=$shared+@('categories','vocabulary_sets','word_sets','vocabularies','vocabulary_set_categories','vocabulary_collection_topics');
 tnenglish_speaking=$shared+@('speaking_scenarios','speaking_scenario_versions');
 tnenglish_reading=$shared+@('reading_lessons','reading_lesson_versions');
 tnenglish_writing=$shared+@('writing_lessons','writing_lesson_versions','writing_task_types')
}
# Sáu DB hiện hành, allowlist bên trên vẫn gắn logical module, không hợp nhất ownership.
$databases=@('tnenglish','tnenglish_auth','tnenglish_listening','tnenglish_vocabulary','tnenglish_speaking','tnenglish_literacy')
$manifest=[ordered]@{package_id="tnenglish-clean-$Version";snapshot_utc=[DateTime]::UtcNow.ToString('o');databases=@();policy='All application schema; allowlisted catalog rows only; private/history/provider rows empty; sanitized mutex/policy seeds'}
New-Item -ItemType Directory -Path $out -Force|Out-Null
try{
 $conn.Open()
 foreach($dbName in $databases){
  Write-Output "EXPORT_START $dbName"
  $conn.ChangeDatabase($dbName);$db=$smo.Databases[$dbName]
  if(-not $db){throw 'Source DB unavailable'}
  $names=Query "SELECT SCHEMA_NAME(schema_id) AS schema_name,name FROM sys.tables WHERE is_ms_shipped=0 AND name NOT LIKE 'zz[_]%' AND name NOT LIKE '%[_]backup%' AND name NOT LIKE 'classification_migration[_]%' AND name NOT LIKE 'level_migration[_]%' AND name NOT LIKE 'vocab_completion[_]%' AND name NOT LIKE 'vocab_import[_]%' AND name NOT IN ('bootstrap_installation','vocabulary_migration_control','service_database_migration') ORDER BY name"
  $extra=Query "SELECT name FROM sys.objects WHERE is_ms_shipped=0 AND type IN ('V','P','FN','IF','TF','SO','SN')"
  if($extra.Rows.Count){throw 'Non-table schema detected; review exporter coverage before continuing'}
  $tables=@($names.Rows|ForEach-Object{$db.Tables[[string]$_.name,[string]$_.schema_name]})
  if($tables.Count -ne $names.Rows.Count -or @($tables|Where-Object{$null -eq $_}).Count){throw 'Unresolved table/schema'}
  $scripter=New-Object Microsoft.SqlServer.Management.Smo.Scripter $smo
  $opts=$scripter.Options;$opts.ScriptSchema=$true;$opts.ScriptData=$false;$opts.DriAll=$true;$opts.Indexes=$true;$opts.Triggers=$true;$opts.NoCollation=$false;$opts.NoFileGroup=$true;$opts.WithDependencies=$false;$opts.IncludeDatabaseContext=$false;$opts.SchemaQualify=$true;$opts.ScriptBatchTerminator=$false;$opts.AnsiPadding=$true;$opts.ExtendedProperties=$true
  $urns=[Microsoft.SqlServer.Management.Sdk.Sfc.Urn[]]@($tables|ForEach-Object{$_.Urn})
  $schema=$scripter.Script($urns)
  $number=$FirstNumber+$manifest.databases.Count
  $file="${number}_bootstrap_${dbName}.sql"
  $entry=[ordered]@{database=$dbName;sql="dbchangelog/bootstrap_$Version/$file";collation=$db.Collation;tables=@();sha256=''}
  $sb=New-Object Text.StringBuilder
  [void]$sb.AppendLine("/* $number - Bootstrap sạch $dbName, gói $($manifest.package_id).`nChỉ DB mới/rỗng; từ chối DB đang dùng hoặc marker gói khác. Không nâng cấp/ghi đè.`nSchema giữ bảng nghiệp vụ; chỉ seed catalog allowlist. Không users/lịch sử/payment/API key.`nKhông BREAKING với DB hiện hữu vì guard từ chối trước khi ghi.`nRollback: lỗi tự rollback transaction DB này; DB rỗng có thể còn. Không tự DROP.`nNếu cần bỏ cài đặt, operator kiểm tra marker/tên DB, backup mọi dữ liệu mới rồi xử lý thủ công.`nKhông dùng bootstrap để rollback DB đã học hoặc đã chỉnh sửa. */")
  [void]$sb.AppendLine("SET NOCOUNT ON;`nSET XACT_ABORT ON;`n-- Các SET bắt buộc cho filtered index/computed index và INSERT tương thích SQL Server.`nSET ANSI_NULLS ON;`nSET QUOTED_IDENTIFIER ON;`nSET ANSI_PADDING ON;`nSET ANSI_WARNINGS ON;`nSET ARITHABORT ON;`nSET CONCAT_NULL_YIELDS_NULL ON;`nSET NUMERIC_ROUNDABORT OFF;`nUSE [master];`nGO`n-- Tạo DB nếu chưa có, giữ collation nguồn; không đổi collation DB đã tồn tại.`nIF DB_ID(N'$dbName') IS NULL EXEC(N'CREATE DATABASE [$dbName] COLLATE $($db.Collation)');`nGO`nUSE [$dbName];`nGO`n-- Guard fail-closed: chỉ cho DB rỗng, hoặc bỏ qua DB READY đúng gói.`nIF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL`nBEGIN`n DECLARE @ready bit=0;`n EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''$($manifest.package_id)'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;`n IF @ready<>1 THROW 51148,N'Marker bootstrap không hợp lệ; không ghi đè.',1;`n PRINT N'BOOTSTRAP_SKIP_READY $dbName';`n SET NOEXEC ON;`nEND`nELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0) THROW 51148,N'DB đã có bảng; cần migration, không chạy bootstrap.',1;`nGO`nBEGIN TRANSACTION;`nGO`n-- Marker và toàn bộ schema/seed cùng transaction; READY chỉ sau xác minh.`nCREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());`nINSERT dbo.bootstrap_installation(package_id,status) VALUES(N'$($manifest.package_id)',N'INSTALLING');`nGO")
  # SMO có thể chèn ANSI_PADDING OFF sau CREATE TABLE; filtered index kế tiếp cần ON.
  # SQL Server 2022 luôn tạo cột với ANSI_PADDING ON; giữ session ON cả schema/seed.
  foreach($schemaName in @($tables|ForEach-Object{$_.Schema}|Where-Object{$_ -ne 'dbo'}|Sort-Object -Unique)){
   if($schemaName -notin @('dictation','shadowing','reading','writing')){throw 'Unknown schema; review ownership before export'}
   [void]$sb.AppendLine("-- Tạo schema module trước DDL, không đổi default schema người dùng.`nIF SCHEMA_ID(N'$schemaName') IS NULL EXEC(N'CREATE SCHEMA $(Q $schemaName) AUTHORIZATION dbo');`nGO")
  }
  $index=0;foreach($batch in $schema){
   $index++
   $batch=[regex]::Replace($batch,'(?im)^SET ANSI_PADDING OFF\s*$','SET ANSI_PADDING ON')
   [void]$sb.AppendLine("-- Khối schema ${index}: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.`n$batch`nGO")
  }
  # Nạp sau khi schema hoàn tất; tạm tắt CHECK/FK để hỗ trợ lesson/published_version tham chiếu vòng.
  foreach($table in $tables){[void]$sb.AppendLine("-- Tạm tắt constraint của $($table.Schema).$($table.Name) trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.`nALTER TABLE $(Q $table.Schema).$(Q $table.Name) NOCHECK CONSTRAINT ALL;`nGO")}
  foreach($table in $tables){
   $name=$table.Name;$schemaName=$table.Schema;$qualified=(Q $schemaName)+'.'+(Q $name)
   $logicalOwner=if($schemaName -eq 'dbo'){$dbName}else{'tnenglish_'+$schemaName}
   $cols=Query ("SELECT c.name,ty.name AS type_name,c.is_identity,c.is_computed FROM sys.columns c JOIN sys.types ty ON ty.user_type_id=c.user_type_id WHERE c.object_id=OBJECT_ID(N'"+$qualified.Replace("'","''")+"') ORDER BY c.column_id")
   $writeCols=@($cols.Rows|Where-Object{-not $_.is_computed -and $_.type_name -notin @('timestamp','rowversion')})
   $rows=$null;$mode='EMPTY'
   if($name -in $allow[$logicalOwner]){
    # Chỉ lấy những cột nội dung; ghi tác giả catalog được thay bằng nhãn bootstrap, không mang account ID.
    $select=@($writeCols|ForEach-Object{if($_.name -in @('created_by','updated_by','actor')){"CAST('bootstrap' AS nvarchar(200)) AS $(Q $_.name)"}else{Q $_.name}}) -join ','
    $rows=Query "SELECT $select FROM $qualified";$mode='CATALOG'
   }elseif($name -in @('ai_registry_mutex','practice_content_mutex','vocabulary_context_reading_guard')){
    $rows=Query 'SELECT CAST(1 AS int) AS id';$writeCols=@($writeCols|Where-Object name -eq 'id');$mode='SANITIZED'
   }elseif($name -eq 'ai_allowance_policies'){
    $rows=Query "SELECT feature,[plan],CAST(NULL AS int) AS daily_limit,CAST(0 AS bigint) AS revision,CAST('2026-11-30T00:00:00' AS datetime2) AS updated_at FROM dbo.ai_allowance_policies";$mode='SANITIZED'
   }
   $count=if($null -eq $rows){0}else{$rows.Rows.Count}
   $entry.tables+=@{schema=$schemaName;name=$name;rows=$count;mode=$mode;columns=@($cols.Rows|ForEach-Object{@{name=$_.name;type=$_.type_name}})}
   if($count){
    [void]$sb.AppendLine("-- Seed ${schemaName}.${name}: $count dòng $mode; giữ ID nội dung, không mang dữ liệu người học/provider.")
    $identity=@($writeCols|Where-Object is_identity).Count -gt 0
    if($identity){[void]$sb.AppendLine("SET IDENTITY_INSERT $qualified ON;")}
    $columnList=@($writeCols|ForEach-Object{Q $_.name}) -join ','
    foreach($row in $rows.Rows){$vals=@($writeCols|ForEach-Object{Literal $row[$_.name]}) -join ',';[void]$sb.AppendLine("INSERT $qualified($columnList) VALUES($vals);")}
    if($identity){[void]$sb.AppendLine("SET IDENTITY_INSERT $qualified OFF;")}
    [void]$sb.AppendLine('GO')
   }
  }
  foreach($t in $tables){[void]$sb.AppendLine("-- Xác minh FK/CHECK $($t.Schema).$($t.Name) trên toàn bộ seed; lỗi làm dừng và rollback.`nALTER TABLE $(Q $t.Schema).$(Q $t.Name) WITH CHECK CHECK CONSTRAINT ALL;`nGO")}
  [void]$sb.AppendLine('-- Xác minh đầy đủ số bảng và số dòng trước khi xác nhận READY.')
  [void]$sb.AppendLine("IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>$($tables.Count) THROW 51148,N'Số bảng bootstrap không khớp.',1;")
  foreach($t in $entry.tables){[void]$sb.AppendLine("IF (SELECT COUNT_BIG(*) FROM $(Q $t.schema).$(Q $t.name))<>$($t.rows) THROW 51148,N'Số dòng $($t.name) không khớp.',1;")}
  [void]$sb.AppendLine("IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51148,N'Constraint chưa trusted.',1;`nUPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'$($manifest.package_id)';`nCOMMIT TRANSACTION;`nSELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;`nGO`nSET NOEXEC OFF;`nGO")
  $path=Join-Path $out $file;[IO.File]::WriteAllText($path,$sb.ToString().Replace("`r`n","`n"),(New-Object Text.UTF8Encoding $false))
  $entry.sha256=(Get-FileHash $path -Algorithm SHA256).Hash.ToLowerInvariant()
  $manifest.databases+=,$entry
  [IO.File]::WriteAllText((Join-Path $out 'manifest.json'),($manifest|ConvertTo-Json -Depth 15),(New-Object Text.UTF8Encoding $false))
  $seedTotal=0;foreach($item in $entry.tables){$seedTotal+=[long]$item['rows']}
  Write-Output "EXPORT_DONE $dbName tables=$($tables.Count) seed_rows=$seedTotal"
 }
}finally{$conn.Dispose();$sc.Disconnect();$password=$null;$b['Password']=''}
