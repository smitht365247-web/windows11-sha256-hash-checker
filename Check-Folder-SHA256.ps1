<#
.SYNOPSIS
    Hardened v1.3 (r3): Generates a SHA-256 hash manifest (folder_hashes.csv) for top-level files
    in a single folder (non-recursive). Supports bare drive letters, spaces, [brackets], and locked files.
    Always writes a header row, even when the folder contains no files. Never overwrites an earlier
    report (a dated name is used instead), and falls back to Documents\SHA256-Checker when the folder
    cannot be written to. Your files are only read; the one CSV report is the only thing written.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$TargetPath,

    [Parameter(Mandatory = $false)]
    [string]$OutputCsv
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Export-ToolkitCsv {
    param(
        [AllowNull()] [object]$Rows,
        [Parameter(Mandatory = $true)] [string]$LiteralPath,
        [Parameter(Mandatory = $true)] [string[]]$Columns
    )
    $outDir = Split-Path -Parent $LiteralPath
    if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $data = @()
    if ($null -ne $Rows) {
        $data = @($Rows | Where-Object { $null -ne $_ })
    }
    if ($data.Count -eq 0) {
        $header = ($Columns | ForEach-Object { '"' + (($_ -replace '"', '""')) + '"' }) -join ','
        $utf8WithBom = New-Object System.Text.UTF8Encoding $true
        [System.IO.File]::WriteAllText($LiteralPath, $header + "`r`n", $utf8WithBom)
        return
    }
    $data | Select-Object -Property $Columns | Export-Csv -LiteralPath $LiteralPath -NoTypeInformation -Encoding UTF8
}

if ($TargetPath -match '^[A-Za-z]:$') { $TargetPath += '\' }

if (-not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
    Write-Host "ERROR: Folder not found: $TargetPath" -ForegroundColor Red
    exit 1
}

function ConvertTo-SafeCsvText([string]$Text) {
    # Stop Excel from treating a file name like "=cmd|..." as a formula
    if ($null -ne $Text -and $Text -match '^[=+\-@\t\r]') { return "'" + $Text }
    return $Text
}

$resolved = (Resolve-Path -LiteralPath $TargetPath).ProviderPath
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$userChoseOutput = [bool]$OutputCsv
if (-not $OutputCsv) {
    $OutputCsv = Join-Path $resolved "folder_hashes.csv"
} else {
    $OutputCsv = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputCsv)
}
if (Test-Path -LiteralPath $OutputCsv) {
    # Keep the earlier report: write a dated copy next to it instead of overwriting
    $dir = Split-Path -Parent $OutputCsv
    $base = [System.IO.Path]::GetFileNameWithoutExtension($OutputCsv)
    $OutputCsv = Join-Path $dir ("{0}_{1}.csv" -f $base, $stamp)
    Write-Host "An earlier report exists, so this one is saved as: $OutputCsv" -ForegroundColor Yellow
}

Write-Host "Scanning top-level files only (non-recursive) in: $resolved" -ForegroundColor Cyan
# Skip this tool's own reports so they don't show up as changed files
$files = @(Get-ChildItem -LiteralPath $resolved -File -Force -ErrorAction SilentlyContinue | Where-Object {
    ($_.FullName -ine $OutputCsv) -and ($_.Name -notlike "folder_hashes*.csv")
})
$total = $files.Count
Write-Host "Found $total file(s). Computing SHA-256 hashes..." -ForegroundColor Cyan

$i = 0
$results = foreach ($f in $files) {
    $i++
    if ($i -eq 1 -or ($i % 25 -eq 0) -or $i -eq $total) {
        Write-Host "  [$i / $total] Hashing: $($f.Name)" -ForegroundColor DarkGray
    }
    try {
        $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
        [PSCustomObject]@{
            FileName     = (ConvertTo-SafeCsvText $f.Name)
            SizeBytes    = $f.Length
            SHA256       = $h
            Status       = "OK"
            LastWriteUtc = $f.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ssZ")
        }
    } catch {
        [PSCustomObject]@{
            FileName     = (ConvertTo-SafeCsvText $f.Name)
            SizeBytes    = $f.Length
            SHA256       = ""
            Status       = "ACCESS_DENIED"
            LastWriteUtc = $f.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ssZ")
        }
    }
}

$csvColumns = @("FileName", "SizeBytes", "SHA256", "Status", "LastWriteUtc")
try {
    Export-ToolkitCsv -Rows $results -LiteralPath $OutputCsv -Columns $csvColumns
} catch {
    if ($userChoseOutput) {
        Write-Host "ERROR: Could not write the report to '$OutputCsv': $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
    # Read-only folder (CD, locked USB stick, protected folder): save the report in Documents instead
    $leaf = Split-Path -Leaf $resolved.TrimEnd('\')
    if ([string]::IsNullOrWhiteSpace($leaf) -or $leaf -match ':$') { $leaf = "drive_" + $resolved.Substring(0, 1) }
    $leaf = $leaf -replace '[\\/:*?"<>|]', '_'
    $fallbackDir = Join-Path (@([Environment]::GetFolderPath('MyDocuments'), $(if ($env:USERPROFILE) { Join-Path $env:USERPROFILE 'Documents' }), [System.IO.Path]::GetTempPath()) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1) "SHA256-Checker"
    $OutputCsv = Join-Path $fallbackDir ("{0}_hashes_{1}.csv" -f $leaf, $stamp)
    Write-Host "That folder can't be written to, so the report is saved in Documents instead." -ForegroundColor Yellow
    Export-ToolkitCsv -Rows $results -LiteralPath $OutputCsv -Columns $csvColumns
}
if ($total -eq 0) {
    Write-Host "No top-level files found. Wrote a header-only CSV (no data rows)." -ForegroundColor Yellow
} else {
    Write-Host "Done! Hashed $total top-level file(s)." -ForegroundColor Green
}
Write-Host "Report saved to: $OutputCsv" -ForegroundColor Green
