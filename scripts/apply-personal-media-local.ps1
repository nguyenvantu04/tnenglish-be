param([ValidateSet('112_personal_media_library.sql','113_personal_media_receipt_privacy.sql','119_personal_media_covers.sql')][string]$File='112_personal_media_library.sql')
# Chỉ áp SQL thư viện cá nhân đã lưu; không sửa DB account/kho bài công khai.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
if($env:SPRING_DATASOURCE_URL -and $env:SPRING_DATASOURCE_URL -notmatch '^jdbc:sqlserver://(localhost|127\.0\.0\.1):1433;databaseName=tnenglish_shadowing;'){throw 'Refusing non-local datasource.'}
$text=Get-Content "$root\services\shadowing-service\src\main\resources\application.yaml" -Raw
function Credential([string]$key,[string]$envKey){
 $value=[Environment]::GetEnvironmentVariable($envKey)
 if($value){return $value}
 $match=[regex]::Match($text,'(?m)^    '+$key+':\s*([^\r\n]+)')
 if(-not $match.Success){throw 'Local SQL credential unavailable.'}
 return $match.Groups[1].Value.Trim()
}
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source']='localhost,1433';$builder['Initial Catalog']='tnenglish_shadowing'
$builder['User ID']=Credential 'username' 'SPRING_DATASOURCE_USERNAME';$builder['Password']=Credential 'password' 'SPRING_DATASOURCE_PASSWORD'
$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true
$conn=New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
try{
 $conn.Open()
 $sql=Get-Content "$root\dbchangelog\$File" -Raw -Encoding UTF8
 foreach($batch in [regex]::Split($sql,'(?m)^\s*GO\s*\r?$')){
  if(-not $batch.Trim()){continue}
  $cmd=$conn.CreateCommand();$cmd.CommandText=$batch;$cmd.CommandTimeout=120
  $reader=$cmd.ExecuteReader()
  do{while($reader.Read()){$row=[ordered]@{};for($i=0;$i -lt $reader.FieldCount;$i++){$row[$reader.GetName($i)]=$reader.GetValue($i)};$row|ConvertTo-Json -Compress}}while($reader.NextResult())
  $reader.Close();$cmd.Dispose()
 }
 Write-Output "Applied $File to local tnenglish_shadowing only."
}catch{
 $cause=$_.Exception;while($cause.InnerException){$cause=$cause.InnerException}
 if($cause -is [System.Data.SqlClient.SqlException]){$cause.Errors|ForEach-Object{Write-Output ('SQL error number='+$_.Number+' state='+$_.State+' line='+$_.LineNumber)}}
 throw 'Personal media migration failed; values suppressed.'
}finally{$conn.Dispose();$builder['Password']=''}
