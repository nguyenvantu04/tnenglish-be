param([string]$Root = (Split-Path -Parent $PSScriptRoot))
# Runner local cho migration 100; SQL chỉ nằm trong dbchangelog, bí mật chỉ là tham số DB.
# Chạy migration 096 trước. Chỉ kết nối localhost; không dùng để triển khai production tự động.
$ErrorActionPreference = 'Stop'
function Resolve-YamlSetting([string]$text, [string]$key) {
    $m = [regex]::Match($text, '(?m)^\s*' + [regex]::Escape($key) + ':\s*\$\{([A-Z0-9_]+):([^\r\n}]*)\}\s*$')
    if (-not $m.Success) { throw ('Unsupported config placeholder: ' + $key) }
    $value = [Environment]::GetEnvironmentVariable($m.Groups[1].Value)
    if ($value) { return $value }
    return $m.Groups[2].Value
}
$root = (Resolve-Path $Root).Path
$speaking = Get-Content "$root\services\speaking-service\src\main\resources\application.yaml" -Raw
$resource = Get-Content "$root\services\speaking-service\target\classes\application.yaml" -Raw
foreach ($key in @('text-base-url', 'text-model', 'text-api-key')) {
    if ((Resolve-YamlSetting $speaking $key) -cne (Resolve-YamlSetting $resource $key)) {
        throw 'Speaking source/runtime config differs; review before migration.'
    }
}
$vocab = Get-Content "$root\services\vocabulary-service\src\main\resources\application.yaml" -Raw
$conn = New-Object System.Data.SqlClient.SqlConnection
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source'] = 'localhost,1433'
$builder['Initial Catalog'] = 'tnenglish_vocabulary'
$builder['User ID'] = Resolve-YamlSetting $vocab 'username'
$builder['Password'] = Resolve-YamlSetting $vocab 'password'
$builder['Encrypt'] = $true
$builder['TrustServerCertificate'] = $true
$conn.ConnectionString = $builder.ConnectionString
try {
    $conn.Open()
    $cmd = $conn.CreateCommand()
    $cmd.CommandTimeout = 30
    $cmd.CommandText = Get-Content "$root\dbchangelog\100_vocabulary_context_reading_runtime.sql" -Raw
    foreach ($entry in @(
        @{ Name = '@fallbackBase'; Key = 'text-base-url'; Size = 300 },
        @{ Name = '@fallbackModel'; Key = 'text-model'; Size = 120 },
        @{ Name = '@fallbackKey'; Key = 'text-api-key'; Size = 500 }
    )) {
        [void]$cmd.Parameters.Add($entry.Name, [System.Data.SqlDbType]::NVarChar, $entry.Size)
        $cmd.Parameters[$entry.Name].Value = Resolve-YamlSetting $speaking $entry.Key
    }
    $reader = $cmd.ExecuteReader()
    do {
        while ($reader.Read()) {
            $row = [ordered]@{}
            for ($i = 0; $i -lt $reader.FieldCount; $i++) { $row[$reader.GetName($i)] = $reader.GetValue($i) }
            $row | ConvertTo-Json -Compress
        }
    } while ($reader.NextResult())
    $reader.Close()
    Write-Output 'Migration 100 completed; no credentials printed.'
} catch {
    # Không in connection string, giá trị tham số hoặc nguyên exception provider.
    Write-Error ('Migration 100 failed (' + $_.Exception.GetType().Name + '); values suppressed.')
    exit 1
} finally {
    $conn.Dispose()
    $builder['Password'] = ''
}
