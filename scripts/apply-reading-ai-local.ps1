param([string]$Root = (Split-Path -Parent $PSScriptRoot), [switch]$Preflight, [switch]$Verify)
# Chỉ áp dụng SQL đã lưu trong dbchangelog lên DB Reading LOCAL; không chứa SQL inline.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path $Root).Path
$text = Get-Content "$root\services\reading-service\src\main\resources\application.yaml" -Raw
if ($env:READING_DATASOURCE_URL -and $env:READING_DATASOURCE_URL -notmatch '^jdbc:sqlserver://(localhost|127\.0\.0\.1):1433;databaseName=tnenglish_reading;') {
    throw 'Unsupported Reading datasource override; review local target before migration.'
}
function Local-Credential([string]$readingName, [string]$commonName) {
    $value = [Environment]::GetEnvironmentVariable($readingName)
    if ($value) { return $value }
    $value = [Environment]::GetEnvironmentVariable($commonName)
    if ($value) { return $value }
    $m = [regex]::Match($text, '\$\{' + [regex]::Escape($commonName) + ':([^}]+)')
    if (-not $m.Success) { throw 'Cannot resolve local Reading datasource credentials.' }
    return $m.Groups[1].Value
}
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source'] = 'localhost,1433'
$builder['Initial Catalog'] = 'tnenglish_reading'
$builder['User ID'] = Local-Credential 'READING_DB_USERNAME' 'DB_USERNAME'
$builder['Password'] = Local-Credential 'READING_DB_PASSWORD' 'DB_PASSWORD'
$builder['Encrypt'] = $true
$builder['TrustServerCertificate'] = $true
$connection = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
$stage = 'connect'
try {
    $connection.Open()
    $files = @('105_reading_ai_local_backup.sql','104_reading_ai_explanations.sql')
    if ($Preflight) { $files = @('106_reading_ai_local_preflight.sql') }
    if ($Verify) { $files = @('107_reading_ai_verify_local.sql') }
    foreach ($file in $files) {
        $stage = $file
        $command = $connection.CreateCommand()
        $command.CommandTimeout = 120
        $command.CommandText = Get-Content "$root\dbchangelog\$file" -Raw -Encoding UTF8
        $reader = $command.ExecuteReader()
        do {
            while ($reader.Read()) {
                $row = [ordered]@{}
                for ($i=0; $i -lt $reader.FieldCount; $i++) { $row[$reader.GetName($i)] = $reader.GetValue($i) }
                $row | ConvertTo-Json -Compress
            }
        } while ($reader.NextResult())
        $reader.Close()
        Write-Output "Completed $file (local only)."
    }
} catch {
    $cause = $_.Exception
    while ($cause.InnerException) { $cause = $cause.InnerException }
    $codes = @()
    if ($cause -is [System.Data.SqlClient.SqlException]) {
        $codes = @($cause.Errors | ForEach-Object { 'number=' + $_.Number + ',state=' + $_.State + ',line=' + $_.LineNumber })
    }
    Write-Error ('Reading AI migration failed at ' + $stage + ' (' + $cause.GetType().Name + '): ' + ($codes -join '; ') + '; messages and values suppressed.')
    exit 1
} finally { $connection.Dispose(); $builder['Password']='' }
