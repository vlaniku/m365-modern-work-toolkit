#Requires -Version 7.0

<#
.SYNOPSIS
    Scans a file share before moving it to SharePoint or OneDrive and lists what will fail.

.DESCRIPTION
    Read-only. Needs no Microsoft 365 connection, so it can run on the file server itself.

    Checks every file and folder against the SharePoint and OneDrive restrictions:
      - characters that are not allowed:  " * : < > ? / \ |
      - leading or trailing spaces in a name
      - blocked names: .lock, CON, PRN, AUX, NUL, COM0 to COM9, LPT0 to LPT9,
        desktop.ini, names containing _vti_, and names starting with ~$
      - full path longer than 400 characters once it sits under the target library
      - a single name longer than 255 characters
      - files larger than 250 GB

    Writes every problem to a CSV, and prints a summary with the total size,
    so the migration can be planned and the owners can fix names first.

.EXAMPLE
    ./Test-SharePointMigrationReadiness.ps1 -Path '\\fileserver\afdelingen\Planning' `
        -TargetPath 'sites/planning/Shared Documents'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Path,

    # Where the content will land, without the domain. Counts towards the 400 character limit.
    [string]$TargetPath = 'sites/team/Shared Documents',

    [string]$ReportPath = './migration-scan.csv'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$maxPath = 400
$maxName = 255
$maxFileBytes = 250GB
$invalidChars = '["*:<>?/\\|]'
$reservedBase = @('CON', 'PRN', 'AUX', 'NUL') + (0..9 | ForEach-Object { "COM$_"; "LPT$_" })

$root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\', '/')
$target = $TargetPath.Trim('/')

$accessErrors = @()
$items = Get-ChildItem -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue -ErrorVariable +accessErrors

$issues = [System.Collections.Generic.List[object]]::new()
function Add-Issue {
    param($Item, [string]$Relative, [string]$Problem)
    $issues.Add([pscustomobject]@{
            Problem = $Problem
            Type    = if ($Item.PSIsContainer) { 'Folder' } else { 'File' }
            Path    = $Relative
            Length  = $Relative.Length
        })
}

$fileCount = 0
$folderCount = 0
[long]$totalBytes = 0

foreach ($item in $items) {
    $relative = $item.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
    $name = $item.Name
    $baseName = ($name -split '\.')[0].ToUpperInvariant()

    if ($item.PSIsContainer) { $folderCount++ }
    else {
        $fileCount++
        $totalBytes += $item.Length
        if ($item.Length -gt $maxFileBytes) { Add-Issue $item $relative 'File larger than 250 GB' }
    }

    if ($name -match $invalidChars) { Add-Issue $item $relative 'Character not allowed' }
    if ($name -ne $name.Trim()) { Add-Issue $item $relative 'Leading or trailing space' }
    if ($name.Length -gt $maxName) { Add-Issue $item $relative 'Name longer than 255 characters' }

    if ($baseName -in $reservedBase -or $name -eq '.lock' -or $name -eq 'desktop.ini' -or
        $name -like '*_vti_*' -or $name.StartsWith('~$')) {
        Add-Issue $item $relative 'Blocked name'
    }

    $fullTargetPath = "$target/$relative"
    if ($fullTargetPath.Length -gt $maxPath) {
        Add-Issue $item $relative "Path longer than $maxPath characters in SharePoint ($($fullTargetPath.Length))"
    }
}

$issues | Sort-Object Problem, Path | Export-Csv -Path $ReportPath -Encoding utf8

Write-Host ''
Write-Host "Scanned:   $root"
Write-Host "Target:    $target"
Write-Host ("Content:   {0:N0} files, {1:N0} folders, {2:N2} GB" -f $fileCount, $folderCount, ($totalBytes / 1GB))
Write-Host "Unreadable items (access denied or similar): $($accessErrors.Count)"
Write-Host ''
if ($issues.Count -eq 0) {
    Write-Host 'No blocking issues found.' -ForegroundColor Green
}
else {
    Write-Host "Issues found: $($issues.Count)" -ForegroundColor Yellow
    $issues | Group-Object Problem | Sort-Object Count -Descending |
        ForEach-Object { Write-Host ("  {0,6}  {1}" -f $_.Count, $_.Name) }
}
Write-Host "Details written to $ReportPath"
