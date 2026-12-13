param(
 [string]$Server='localhost,1433',
 [Parameter(Mandatory=$true)][string]$Version,
 [Parameter(Mandatory=$true)][int]$FirstNumber
)
# Chỉ đọc nguồn bằng Windows Authentication. Không bootstrap/migration/ghi dữ liệu vào nguồn.
# Gói clone chứa schema nghiệp vụ + toàn bộ catalog hiện hành, không chứa dữ liệu người dùng/provider.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if($Version -notmatch '^20\d{6}_v\d+$' -or $FirstNumber -lt 239){throw 'Use a new immutable version and SQL sequence'}
$out=Join-Path $root "dbchangelog/bootstrap_$Version"
if(Test-Path $out){throw 'Snapshot already exists; never overwrite a published snapshot'}
# Allowlist/schema lấy từ gói hiện hành; không phụ thuộc bất kỳ bản cũ/archive.
$baselinePath=Join-Path $root 'dbchangelog/current/manifest.json'
$baseline=Get-Content $baselinePath -Raw -Encoding UTF8|ConvertFrom-Json
$dir='C:\Program Files\Microsoft SQL Server\160\COM'
Add-Type -TypeDefinition @'
using System; using System.IO; using System.Reflection;
public static class CurrentPackageResolver {
 public static void Install(string dir) { AppDomain.CurrentDomain.AssemblyResolve += (sender,args) => {
  var path=Path.Combine(dir,new AssemblyName(args.Name).Name+".dll");
  return File.Exists(path)?Assembly.LoadFrom(path):null;
 }; }
}
'@
[CurrentPackageResolver]::Install($dir)
foreach($name in @('Microsoft.Identity.Client','Microsoft.Identity.Client.Extensions.Msal','Azure.Core','Azure.Identity','Microsoft.Data.SqlClient','Microsoft.SqlServer.ConnectionInfo','Microsoft.SqlServer.Smo','Microsoft.SqlServer.SmoExtended','Microsoft.SqlServer.SqlEnum')){[void][Reflection.Assembly]::LoadFrom("$dir\$name.dll")}
$sc=New-Object Microsoft.SqlServer.Management.Common.ServerConnection
$sc.ServerInstance=$Server;$sc.LoginSecure=$true;$sc.TrustServerCertificate=$true;$sc.EncryptConnection=$true;$sc.StatementTimeout=120
$smo=New-Object Microsoft.SqlServer.Management.Smo.Server $sc
$b=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$b['Data Source']=$Server;$b['Initial Catalog']='master';$b['Integrated Security']=$true;$b['Encrypt']=$true;$b['TrustServerCertificate']=$true
$conn=New-Object System.Data.SqlClient.SqlConnection $b.ConnectionString
function Query([string]$sql){
 $cmd=$conn.CreateCommand();$cmd.CommandTimeout=90;$cmd.CommandText=$sql
 $dt=New-Object System.Data.DataTable
 try{$r=$cmd.ExecuteReader();try{$dt.Load($r)}finally{$r.Dispose()}}finally{$cmd.Dispose()}
 return ,$dt
}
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
$manifest=[ordered]@{
 package_id="tnenglish-clean-$Version";snapshot_utc=[DateTime]::UtcNow.ToString('o')
 policy='All current application schema and catalog, including archived lessons and versions; non-secret runtime preferences; no real accounts/history/tokens/payment/provider connections or credentials.'
 source_revision=(& git -C $root rev-parse HEAD);databases=@()
}
New-Item -ItemType Directory -Path $out|Out-Null
try{
 $conn.Open()
 foreach($source in $baseline.databases){
  $dbName=$source.database
  Write-Output "EXPORT_START $dbName"
  $conn.ChangeDatabase($dbName);$db=$smo.Databases[$dbName]
  if(-not $db){throw 'Source DB unavailable'}
  $names=Query "SELECT SCHEMA_NAME(schema_id) AS schema_name,name FROM sys.tables WHERE is_ms_shipped=0 AND name NOT LIKE 'zz[_]%' AND name NOT LIKE '%[_]backup%' AND name NOT LIKE 'classification_migration[_]%' AND name NOT LIKE 'level_migration[_]%' AND name NOT LIKE 'vocab_completion[_]%' AND name NOT LIKE 'vocab_import[_]%' AND name NOT IN ('bootstrap_installation','vocabulary_migration_control','service_database_migration') ORDER BY schema_name,name"
  $extra=Query "SELECT name FROM sys.objects WHERE is_ms_shipped=0 AND type IN ('V','P','FN','IF','TF','SO','SN')"
  if($extra.Rows.Count){throw 'Non-table schema requires explicit export coverage'}
  if($names.Rows.Count -ne @($source.tables).Count){throw 'Application table inventory differs from reviewed baseline; review before export'}
  $tables=@($names.Rows|ForEach-Object{$db.Tables[[string]$_.name,[string]$_.schema_name]})
  if(@($tables|Where-Object{$null -eq $_}).Count){throw 'Unresolved table/schema'}
  $scripter=New-Object Microsoft.SqlServer.Management.Smo.Scripter $smo
  $opts=$scripter.Options
  $opts.ScriptSchema=$true;$opts.ScriptData=$false;$opts.DriAll=$true;$opts.Indexes=$true;$opts.Triggers=$true
  $opts.NoCollation=$false;$opts.NoFileGroup=$true;$opts.WithDependencies=$false;$opts.IncludeDatabaseContext=$false
  $opts.SchemaQualify=$true;$opts.ScriptBatchTerminator=$false;$opts.AnsiPadding=$true;$opts.ExtendedProperties=$true
  $schema=$scripter.Script([Microsoft.SqlServer.Management.Sdk.Sfc.Urn[]]@($tables|ForEach-Object{$_.Urn}))
  $number=$FirstNumber+$manifest.databases.Count;$file="${number}_bootstrap_${dbName}.sql"
  $entry=[ordered]@{database=$dbName;sql="dbchangelog/bootstrap_$Version/$file";collation=$db.Collation;tables=@();sha256=''}
  $sb=New-Object Text.StringBuilder
  [void]$sb.AppendLine("/* $number - Bo cai day du catalog hien hanh: $dbName, $($manifest.package_id).`nMuc dich: cai DB moi/rong; khong nang cap, ghi de hoac reset DB dang dung.`nKhong BREAKING voi DB cu vi guard tu choi truoc khi ghi.`nRollback: loi tu rollback transaction cua DB nay; DB rong co the con.`nNeu can huy cai dat: operator kiem tra marker va ten DB, backup du lieu moi, xu ly thu cong.`nKhong tu DROP DB va khong dung snapshot de rollback DB da su dung. */")
  [void]$sb.AppendLine("SET NOCOUNT ON;`nSET XACT_ABORT ON;`nSET ANSI_NULLS ON;`nSET QUOTED_IDENTIFIER ON;`nSET ANSI_PADDING ON;`nSET ANSI_WARNINGS ON;`nSET ARITHABORT ON;`nSET CONCAT_NULL_YIELDS_NULL ON;`nSET NUMERIC_ROUNDABORT OFF;`nUSE [master];`nGO`n-- Tao DB moi neu chua co, giu collation nguon; khong sua DB da co.`nIF DB_ID(N'$dbName') IS NULL EXEC(N'CREATE DATABASE [$dbName] COLLATE $($db.Collation)');`nGO`nUSE [$dbName];`nGO`n-- Chi chap nhan DB rong hoac bo qua READY dung goi; khong ghi de du lieu.`nIF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL`nBEGIN`n DECLARE @ready bit=0;`n EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''$($manifest.package_id)'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;`n IF @ready<>1 THROW 51239,N'Marker khac goi; can migration, khong ghi de.',1;`n PRINT N'BOOTSTRAP_SKIP_READY $dbName';`n SET NOEXEC ON;`nEND`nELSE IF EXISTS(SELECT 1 FROM sys.objects WHERE is_ms_shipped=0 AND type NOT IN ('S','IT')) THROW 51239,N'DB da co doi tuong; khong ghi de.',1;`nGO`nBEGIN TRANSACTION;`nGO`n-- Marker nam trong cung transaction voi schema va seed.`nCREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());`nINSERT dbo.bootstrap_installation(package_id,status) VALUES(N'$($manifest.package_id)',N'INSTALLING');`nGO")
  foreach($schemaName in @($tables|ForEach-Object{$_.Schema}|Where-Object{$_ -ne 'dbo'}|Sort-Object -Unique)){
   if($schemaName -notin @('dictation','shadowing','reading','writing')){throw 'Unreviewed schema ownership'}
   [void]$sb.AppendLine("-- Tao schema module, khong thay doi default schema cua login.`nIF SCHEMA_ID(N'$schemaName') IS NULL EXEC(N'CREATE SCHEMA $(Q $schemaName) AUTHORIZATION dbo');`nGO")
  }
  $index=0
  foreach($batch in $schema){
   $index++;$batch=[regex]::Replace($batch,'(?im)^SET ANSI_PADDING OFF\s*$','SET ANSI_PADDING ON')
   [void]$sb.AppendLine("-- Khoi schema ${index}: bang, cot, constraint va index hien hanh.`n$batch`nGO")
  }
  foreach($table in $tables){[void]$sb.AppendLine("-- Tam tat FK/CHECK cua $($table.Schema).$($table.Name) de nap lien ket vong; bat lai truoc COMMIT.`nALTER TABLE $(Q $table.Schema).$(Q $table.Name) NOCHECK CONSTRAINT ALL;`nGO")}
  foreach($table in $tables){
   $name=$table.Name;$schemaName=$table.Schema;$qualified=(Q $schemaName)+'.'+(Q $name)
   $old=@($source.tables|Where-Object{$_.name -eq $name -and $_.schema -eq $schemaName})
   if($old.Count -ne 1){throw 'Unreviewed table: '+$qualified}
   $cols=Query ("SELECT c.name,ty.name AS type_name,c.is_identity,c.is_computed,c.is_nullable FROM sys.columns c JOIN sys.types ty ON ty.user_type_id=c.user_type_id WHERE c.object_id=OBJECT_ID(N'"+$qualified.Replace("'","''")+"') ORDER BY c.column_id")
   $writeCols=@($cols.Rows|Where-Object{-not $_.is_computed -and $_.type_name -notin @('timestamp','rowversion')})
   $rows=$null;$mode='EMPTY'
   if($old[0].mode -eq 'CATALOG' -or $name -eq 'ai_allowance_policies'){
    # Xuat moi catalog hien tai, ke ca ARCHIVED va phien ban cu; khong loc theo snapshot cu.
    $select=@($writeCols|ForEach-Object{if($_.name -in @('created_by','updated_by','actor')){"CAST('bootstrap' AS nvarchar(200)) AS $(Q $_.name)"}else{Q $_.name}}) -join ','
    $rows=Query "SELECT $select FROM $qualified";$mode=if($name -eq 'ai_allowance_policies'){'SANITIZED'}else{'CATALOG'}
   }elseif($name -in @('ai_registry_mutex','practice_content_mutex','vocabulary_context_reading_guard')){
    $rows=Query 'SELECT CAST(1 AS int) AS id';$writeCols=@($writeCols|Where-Object name -eq 'id');$mode='SANITIZED'
   }elseif($name -eq 'word_lookup_tracking'){
    # Moc coverage bat dau o ngay UTC ke tiep tren may nhan; khong mang usage cua nguoi hoc.
    $rows=Query "SELECT CAST(1 AS int) AS id,CAST('20000101' AS date) AS complete_from,SYSUTCDATETIME() AS installed_at";$mode='SANITIZED'
   }elseif($name -in @('dictation_runtime_settings','shadowing_runtime_settings','speaking_runtime_settings')){
    # Giu co tinh nang/quota/model; bo API key, duong dan cookie/proxy va danh tinh nguoi sua.
    $select=@($writeCols|ForEach-Object{
     if($_.name -in @('updated_by','created_by','actor')){"CAST('bootstrap' AS nvarchar(200)) AS $(Q $_.name)"}
     elseif($_.name -match '(api_key|speech_key|cookies|proxy|pot_provider|base_url)'){"CAST(NULL AS nvarchar(max)) AS $(Q $_.name)"}
     else{Q $_.name}
    }) -join ','
    $rows=Query "SELECT $select FROM $qualified";$mode='SANITIZED'
   }
   $count=if($null -eq $rows){0}else{$rows.Rows.Count}
   $entry.tables+=@{schema=$schemaName;name=$name;rows=$count;mode=$mode;columns=@($cols.Rows|ForEach-Object{@{name=$_.name;type=$_.type_name}})}
   if($count){
    [void]$sb.AppendLine("-- Nap $qualified`: $count dong $mode; khong lay tai khoan, token, payment hay provider secret.")
    $identity=@($writeCols|Where-Object is_identity).Count -gt 0
    if($identity){[void]$sb.AppendLine("SET IDENTITY_INSERT $qualified ON;")}
    $columnList=@($writeCols|ForEach-Object{Q $_.name}) -join ','
    foreach($row in $rows.Rows){$vals=@($writeCols|ForEach-Object{Literal $row[$_.name]}) -join ',';[void]$sb.AppendLine("INSERT $qualified($columnList) VALUES($vals);")}
    if($identity){[void]$sb.AppendLine("SET IDENTITY_INSERT $qualified OFF;")}
    [void]$sb.AppendLine('GO')
   }
  }
  foreach($table in $tables){[void]$sb.AppendLine("-- Xac minh FK/CHECK cua $($table.Schema).$($table.Name) sau nap du lieu.`nALTER TABLE $(Q $table.Schema).$(Q $table.Name) WITH CHECK CHECK CONSTRAINT ALL;`nGO")}
  [void]$sb.AppendLine("-- Doi chieu so bang va so dong tung bang truoc READY.`nIF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>$($tables.Count) THROW 51239,N'So bang khong khop.',1;")
  foreach($t in $entry.tables){[void]$sb.AppendLine("IF (SELECT COUNT_BIG(*) FROM $(Q $t.schema).$(Q $t.name))<>$($t.rows) THROW 51239,N'So dong $($t.schema).$($t.name) khong khop.',1;")}
  [void]$sb.AppendLine("-- Tu choi constraint chua trusted; READY chi sau khi tat ca kiem tra thanh cong.`nIF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51239,N'Constraint chua trusted.',1;`nUPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'$($manifest.package_id)';`nCOMMIT TRANSACTION;`n-- SELECT xac minh goi da cai.`nSELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;`nGO`nSET NOEXEC OFF;`nGO")
  $path=Join-Path $out $file
  [IO.File]::WriteAllText($path,$sb.ToString().Replace("`r`n","`n"),(New-Object Text.UTF8Encoding $false))
  $entry.sha256=(Get-FileHash $path -Algorithm SHA256).Hash.ToLowerInvariant();$manifest.databases+=,$entry
  [IO.File]::WriteAllText((Join-Path $out 'manifest.json'),($manifest|ConvertTo-Json -Depth 20),(New-Object Text.UTF8Encoding $false))
  Write-Output "EXPORT_DONE $dbName tables=$($tables.Count)"
 }
}finally{$conn.Dispose();$sc.Disconnect()}
