param([string[]]$Files = @('109_create_writing_service.sql'))
# Chỉ chạy SQL đã lưu tại dbchangelog trên SQL Server local; không in credential/SQL/raw essay.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$text=Get-Content "$root\services\reading-service\src\main\resources\application.yaml" -Raw
function Credential([string]$name) {
 $value=[Environment]::GetEnvironmentVariable('WRITING_'+$name)
 if (-not $value) { $value=[Environment]::GetEnvironmentVariable($name) }
 if (-not $value) {
  $m=[regex]::Match($text,'\$\{'+[regex]::Escape($name)+':([^}]+)')
  if (-not $m.Success) { throw 'Local credential unavailable.' }; $value=$m.Groups[1].Value
 }
 return $value
}
if ($env:WRITING_DATASOURCE_URL -and $env:WRITING_DATASOURCE_URL -notmatch '^jdbc:sqlserver://(localhost|127\.0\.0\.1):1433;databaseName=tnenglish_writing;') { throw 'Refusing non-local datasource override.' }
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source']='localhost,1433';$builder['Initial Catalog']='master'
$builder['User ID']=Credential 'DB_USERNAME';$builder['Password']=Credential 'DB_PASSWORD'
$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true
$conn=New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
$stage='connect'
try {
 $conn.Open()
 foreach ($file in $Files) {
  if ($file -notmatch '^\d+_[A-Za-z0-9_]+\.sql$' -or $file -notmatch 'writing') { throw 'Refusing unrelated SQL file.' }
  $stage=$file
  $sql=Get-Content "$root\dbchangelog\$file" -Raw -Encoding UTF8
  foreach ($batch in [regex]::Split($sql,'(?m)^\s*GO\s*\r?$')) {
   if (-not $batch.Trim()) { continue }
   $cmd=$conn.CreateCommand();$cmd.CommandText=$batch;$cmd.CommandTimeout=120
   $reader=$cmd.ExecuteReader()
   do { while ($reader.Read()) { $row=[ordered]@{};for($i=0;$i -lt $reader.FieldCount;$i++){$row[$reader.GetName($i)]=$reader.GetValue($i)};$row|ConvertTo-Json -Compress } } while ($reader.NextResult())
   $reader.Close();$cmd.Dispose()
  }
  Write-Output "Completed $file (local only)."
 }
} catch {
 $cause=$_.Exception;while($cause.InnerException){$cause=$cause.InnerException}
 $codes=@();if($cause -is [System.Data.SqlClient.SqlException]){$codes=@($cause.Errors|ForEach-Object{'number='+$_.Number+',state='+$_.State+',line='+$_.LineNumber})}
 Write-Error ('Writing migration failed at '+$stage+' ('+$cause.GetType().Name+'): '+($codes -join '; ')+'; values suppressed.');exit 1
} finally {$conn.Dispose();$builder['Password']=''}
