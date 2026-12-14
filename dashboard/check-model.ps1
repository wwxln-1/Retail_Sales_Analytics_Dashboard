param(
    [Parameter(Mandatory=$true)][int]$Port,
    [string]$PowerBIPath = 'C:/Program Files/Microsoft Power BI Desktop/bin'
)

$ErrorActionPreference = 'Stop'
$dll = Join-Path $PowerBIPath 'Microsoft.PowerBI.AdomdClient.dll'
[void][Reflection.Assembly]::LoadFrom($dll)
$connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$Port")
$connection.Open()
try {
    $query = $connection.CreateCommand()
    $query.CommandText = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'check.dax') -Raw -Encoding UTF8
    $rows = $query.ExecuteReader()
    $results = while ($rows.Read()) {
        $scenario = $rows.GetString(0)
        for ($i=1; $i -lt $rows.FieldCount; $i++) {
            if ($rows.IsDBNull($i)) { throw "No data loaded for $scenario / $($rows.GetName($i))" }
            [pscustomobject]@{
                scenario = $scenario
                metric = $rows.GetName($i).Trim('[', ']')
                powerbi = [Convert]::ToString($rows.GetValue($i), [Globalization.CultureInfo]::InvariantCulture)
            }
        }
    }
    $results | Export-Csv (Join-Path $PSScriptRoot '../data/processed/powerbi_metrics.csv') -NoTypeInformation -Encoding UTF8
    $results | Format-Table -AutoSize
} finally {
    $connection.Close()
}
