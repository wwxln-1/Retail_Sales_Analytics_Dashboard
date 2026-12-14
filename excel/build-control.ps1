$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = Join-Path $root 'data/processed/sales_detail.csv'
$expected = Import-Csv (Join-Path $root 'data/processed/sql_metrics.csv')
$output = Join-Path $PSScriptRoot 'control.xlsx'
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Run sql/export.psql first" }
if (Test-Path -LiteralPath $output) { throw "Move the existing control.xlsx before rebuilding" }

function Set-Header($range) {
    $range.Interior.Color = 6236459
    $range.Font.Color = 16777215
    $range.Font.Bold = $true
    $range.RowHeight = 24
}

$excel = New-Object -ComObject Excel.Application
$excel.Visible = $true
$excel.DisplayAlerts = $false
$book = $null
function Set-KpiNumberFormat($range, [string]$format, [string]$decimal, [string]$grouping) {
    $local = $format.Replace(',', '{group}').Replace('.', $decimal).Replace('{group}', $grouping)
    $range.NumberFormatLocal = $local
}

try {
    Write-Output 'Creating workbook.'
    $book = $excel.Workbooks.Add(-4167)
    $control = $book.Worksheets.Item(1)
    $control.Name = 'Nazorat'
    $pivotSheet = $book.Worksheets.Add([Type]::Missing, $control)
    $pivotSheet.Name = 'Pivot'
    $setup = $book.Worksheets.Add([Type]::Missing, $pivotSheet)
    $setup.Name = 'Manba'
    $setup.Range('B2').Value2 = 'Superstore manbasi'
    $setup.Range('B4').Value2 = 'CSV manzili'
    $setup.Range('B5').Value2 = $source
    $setup.Range('B5').Name = 'SalesCsv'
    $setup.Range('B7').Value2 = 'Papka kochsa, SalesData sorovidagi InputPath manzilini yangilang.'
    $setup.Hyperlinks.Add($setup.Range('B9'), 'https://www.kaggle.com/datasets/vivek468/superstore-dataset-final', '', '', 'Kaggle Superstore Dataset') | Out-Null
    $setup.Columns.Item('B').ColumnWidth = 105
    Set-Header $setup.Range('B2:B2')
    $m = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fact_sales.pq') -Raw -Encoding UTF8).Replace('__CSV_PATH__', $source.Replace('"', '""'))
    Write-Output 'Registering Power Query.'
    $book.Queries.Add('SalesData', $m) | Out-Null
    $provider = 'OLEDB;Provider=Microsoft.Mashup.OleDb.1;Data Source=$Workbook$;Location=SalesData;Extended Properties=""'
    Write-Output 'Loading the Power Query connection into the Data Model.'
    $book.Connections.Add2('Query - SalesData', 'Power Query import', $provider, 'SELECT * FROM [SalesData]', 2, $true, $false) | Out-Null
    $excel.CalculateUntilAsyncQueriesDone()
    $model = $book.Model
    if ($model.ModelTables.Count -eq 0) {
        $model.Refresh()
        $excel.CalculateUntilAsyncQueriesDone()
    }
    if ($model.ModelTables.Count -ne 1) { throw "Expected one Excel model table, found $($model.ModelTables.Count)" }
    $table = $model.ModelTables.Item(1)
    $tableName = $table.Name
    $daxTable = "'" + $tableName.Replace("'", "''") + "'"
    $cubeTable = '[' + $tableName.Replace(']', ']]') + ']'
    Write-Output "Data Model table: $tableName"
    if ($table.RecordCount -le 0) { throw 'Power Query returned no model rows' }

    $specs = @(
        @('Tushum', '=SUM(SalesData[sales])', 'revenue', '#,##0.00'),
        @('Foyda', '=SUM(SalesData[profit])', 'profit', '#,##0.00'),
        @('Marja', '=DIVIDE([Foyda], [Tushum])', 'margin', '0.00%'),
        @('Buyurtmalar', '=DISTINCTCOUNT(SalesData[order_id])', 'orders', '#,##0'),
        @('Dona', '=SUM(SalesData[quantity])', 'units', '#,##0'),
        @('Ortacha chek', '=DIVIDE([Tushum], [Buyurtmalar])', 'average_order', '#,##0.00')
    )
    foreach ($spec in $specs) {
        $formula = $spec[1].TrimStart('=').Replace('SalesData[', "$daxTable[")
        $model.ModelMeasures.Add($spec[0], $table, $formula, $model.ModelFormatGeneral, $spec[2]) | Out-Null
    }

    Write-Output 'Creating the PivotTable.'
    $cache = $book.PivotCaches().Create(2, $model.DataModelConnection, 6)
    $pivotSheet.Range('B2').Value2 = 'Superstore Data Model PivotTable'
    Set-Header $pivotSheet.Range('B2:G2')
    $pivot = $cache.CreatePivotTable($pivotSheet.Range('B9'), 'RetailPivot')
    foreach ($field in @('year_month', 'region', 'category', 'segment')) {
        $pivot.CubeFields.Item("$cubeTable.[$field]").Orientation = 3
    }
    foreach ($spec in $specs) { $pivot.CubeFields.Item("[Measures].[$($spec[0])]").Orientation = 4 }
    $pivotSheet.Range('B:G').ColumnWidth = 19
    $decimal = $excel.International(3)
    $grouping = $excel.International(4)
    $pivot.PreserveFormatting = $true
    for ($i=0; $i -lt $specs.Count; $i++) {
        Set-KpiNumberFormat ($pivot.DataBodyRange.Cells.Item(1, $i+1)) $specs[$i][3] $decimal $grouping
    }

    $control.Range('B2').Value2 = 'Retail Sales Analytics Dashboard'
    Set-Header $control.Range('B2:F2')
    $control.Range('B3').Value2 = 'PostgreSQL va Excel Data Model solishtiruvi'
    $headers = @('Kesim', 'Korsatkich', 'PostgreSQL', 'Excel', 'Farq')
    for ($i=0; $i -lt $headers.Count; $i++) { $control.Cells.Item(5, $i+2).Value2 = $headers[$i] }
    Set-Header $control.Range('B5:F5')

    $row = 6
    foreach ($record in $expected) {
        foreach ($spec in $specs) {
            $measure = $spec[0]
            $control.Cells.Item($row, 2).Value2 = $record.scenario
            $control.Cells.Item($row, 3).Value2 = $measure
            $target = [double]::Parse($record.($spec[2]), [Globalization.CultureInfo]::InvariantCulture)
            $control.Range("D$row").Formula = '=' + $target.ToString('R', [Globalization.CultureInfo]::InvariantCulture)
            $arguments = ',"' + $cubeTable + '.[year_month].&[2017-11]","' + $cubeTable + '.[region].&[West]"'
            if ($record.scenario -eq 'all') { $arguments = '' }
            if ($spec[2] -eq 'average_order') {
                $revenueRow = $row - 5
                $orderRow = $row - 2
                $control.Range("E$row").Formula = '=IF(E' + $orderRow + '=0,"",E' + $revenueRow + '/E' + $orderRow + ')'
            } else {
                $control.Range("E$row").Formula = '=CUBEVALUE("ThisWorkbookDataModel","[Measures].[' + $measure + ']"' + $arguments + ')'
            }
            $control.Cells.Item($row, 6).Formula = "=IF(ABS(E$row-D$row)<0.000001,0,E$row-D$row)"
            try {
                Set-KpiNumberFormat ($control.Range("D${row}:F${row}")) $spec[3] $decimal $grouping
            } catch {
                Write-Warning "Excel rejected the display format for $measure. The cell values are preserved."
            }
            $row++
        }
    }
    $control.Columns.Item('A').ColumnWidth = 2
    $control.Columns.Item('B:F').ColumnWidth = 21
    $control.Activate()
    $excel.ActiveWindow.DisplayGridlines = $false
    $row = 6
    $checks = foreach ($record in $expected) {
        foreach ($spec in $specs) {
            $measure = $spec[0]
            $target = [double]::Parse($record.($spec[2]), [Globalization.CultureInfo]::InvariantCulture)
            $excel.CalculateUntilAsyncQueriesDone()
            $actual = $control.Cells.Item($row, 5).Value2
            if ($actual -isnot [double] -or [Math]::Abs($actual - $target) -gt 0.000001) {
                throw "Excel mismatch in $($record.scenario) / $measure. Expected $target, got $actual"
            }
            [pscustomobject]@{
                scenario=$record.scenario
                metric=$spec[2]
                excel=$actual.ToString('R', [Globalization.CultureInfo]::InvariantCulture)
            }
            $row++
        }
    }
    $book.SaveAs($output, 51)
    $checks | Export-Csv (Join-Path $root 'data/processed/excel_metrics.csv') -NoTypeInformation -Encoding UTF8
    Write-Output "Verified $($table.RecordCount) Data Model rows and $($checks.Count) KPI comparisons."
} finally {
    if ($book) { $book.Close($false) }
    $excel.Quit()
}
