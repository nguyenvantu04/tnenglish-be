# Chỉ áp migration tên hiển thị vào DB identity local; không in credential.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
if($env:SPRING_DATASOURCE_URL -and $env:SPRING_DATASOURCE_URL -notmatch '^jdbc:sqlserver://(localhost|127\.0\.0\.1):1433;databaseName=tnenglish_auth;'){throw 'Refusing non-local identity datasource.'}
$text=Get-Content "$root\services\auth-service\src\main\resources\application.yaml" -Raw
function Credential([string]$name,[string]$fallbackKey){
 $value=[Environment]::GetEnvironmentVariable($name)
 if($value){return $value}
 $value=[Environment]::GetEnvironmentVariable($fallbackKey)
 if($value){return $value}
 $match=[regex]::Match($text,'\$\{'+$name+':([^}]+)\}')
 if(-not $match.Success){throw 'Local identity credential unavailable.'}
 return $match.Groups[1].Value
}
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source']='localhost,1433';$builder['Initial Catalog']='tnenglish_auth'
$builder['User ID']=Credential 'AUTH_DB_USERNAME' 'SPRING_DATASOURCE_USERNAME'
$builder['Password']=Credential 'AUTH_DB_PASSWORD' 'SPRING_DATASOURCE_PASSWORD'
$builder['Encrypt']=$true;$builder['TrustServerCertificate']=$true
$conn=New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
try{
 $conn.Open()
 $cmd=$conn.CreateCommand();$cmd.CommandTimeout=120
 $cmd.CommandText=Get-Content "$root\dbchangelog\114_user_display_name_welcome.sql" -Raw -Encoding UTF8
 $reader=$cmd.ExecuteReader()
 do{while($reader.Read()){$row=[ordered]@{};for($i=0;$i -lt $reader.FieldCount;$i++){$row[$reader.GetName($i)]=$reader.GetValue($i)};$row|ConvertTo-Json -Compress}}while($reader.NextResult())
 $reader.Close();$cmd.Dispose()
 Write-Output 'Applied 114 to local tnenglish_auth only.'
}catch{
 $cause=$_.Exception;while($cause.InnerException){$cause=$cause.InnerException}
 if($cause -is [System.Data.SqlClient.SqlException]){$cause.Errors|ForEach-Object{Write-Output ('SQL error number='+$_.Number+' state='+$_.State+' line='+$_.LineNumber)}}
 throw 'Welcome migration failed; values suppressed.'
}finally{$conn.Dispose();$builder['Password']=''}
