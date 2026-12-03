#Requires -Version 7.0

<#
.SYNOPSIS
    Onboards new staff into Microsoft 365 from a CSV file using Microsoft Graph.

.DESCRIPTION
    For each row in the CSV the script:
      1. Builds a clean user principal name (firstname.lastname@domain, accents removed).
      2. Creates the user in Microsoft Entra ID with a random temporary password
         that must be changed at first sign-in, or skips creation if the user exists.
      3. Adds the user to a licence group (group-based licensing) and to every
         group or Team listed in the CSV.
      4. Writes a CSV report of what happened. Passwords are never written to disk.

    Run with -DryRun first. Dry run makes no connection and changes nothing.

.EXAMPLE
    ./New-StaffOnboarding.ps1 -CsvPath ./sample/new-staff.csv -Domain contoso.onmicrosoft.com -DryRun

.EXAMPLE
    ./New-StaffOnboarding.ps1 -CsvPath ./sample/new-staff.csv -Domain contoso.onmicrosoft.com -ShowPasswords
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$CsvPath,

    [Parameter(Mandatory)]
    [string]$Domain,

    # Group that carries the Microsoft 365 licence (group-based licensing).
    [string]$LicenseGroupName = 'LIC-M365-BusinessPremium',

    # Two-letter country code. Required before a licence can be assigned.
    [string]$UsageLocation = 'NL',

    [string]$ReportPath = './onboarding-report.csv',

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId,

    # Print each temporary password once to the console so it can be handed over.
    [switch]$ShowPasswords,

    # Show what would happen without connecting to Microsoft 365.
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function ConvertTo-AsciiName {
    param([string]$Text)
    $normalized = $Text.Normalize([Text.NormalizationForm]::FormD)
    $builder = [Text.StringBuilder]::new()
    foreach ($ch in $normalized.ToCharArray()) {
        $category = [Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        if ($category -ne [Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$builder.Append($ch)
        }
    }
    return ($builder.ToString().ToLowerInvariant() -replace '[^a-z0-9]', '')
}

function New-TempPassword {
    param([int]$Length = 16)
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!@#$%*?')
    $all = -join $sets
    $chars = [System.Collections.Generic.List[char]]::new()
    foreach ($set in $sets) {
        $chars.Add($set[[Security.Cryptography.RandomNumberGenerator]::GetInt32($set.Length)])
    }
    while ($chars.Count -lt $Length) {
        $chars.Add($all[[Security.Cryptography.RandomNumberGenerator]::GetInt32($all.Length)])
    }
    # Fisher-Yates shuffle so the guaranteed characters are not always first.
    for ($i = $chars.Count - 1; $i -gt 0; $i--) {
        $j = [Security.Cryptography.RandomNumberGenerator]::GetInt32($i + 1)
        $tmp = $chars[$i]; $chars[$i] = $chars[$j]; $chars[$j] = $tmp
    }
    return -join $chars
}

# Graph sometimes fails a request once (network blip, or a brand-new user not yet
# visible everywhere). Retry a few times with a short pause before giving up.
function Invoke-WithRetry {
    param([scriptblock]$Action, [int]$Attempts = 3)
    for ($i = 1; $i -le $Attempts; $i++) {
        try {
            return & $Action
        }
        catch {
            if ($i -eq $Attempts -or $_.Exception.Message -match 'already exist') { throw }
            Start-Sleep -Seconds (3 * $i)
        }
    }
}

$groupCache = @{}
function Get-GroupIdByName {
    param([string]$Name)
    if ($groupCache.ContainsKey($Name)) { return $groupCache[$Name] }
    $safeName = $Name.Replace("'", "''")
    $found = @(Invoke-WithRetry { Get-MgGroup -Filter "displayName eq '$safeName'" -Property 'id,displayName' -Top 2 -ErrorAction Stop })
    if ($found.Count -eq 0) { throw "Group not found: $Name" }
    if ($found.Count -gt 1) { throw "More than one group is named '$Name'" }
    $groupCache[$Name] = $found[0].Id
    return $found[0].Id
}

function Add-UserToGroup {
    param([string]$UserId, [string]$GroupName)
    $groupId = Get-GroupIdByName -Name $GroupName
    try {
        Invoke-WithRetry { New-MgGroupMember -GroupId $groupId -DirectoryObjectId $UserId -ErrorAction Stop }
        return "added to $GroupName"
    }
    catch {
        if ($_.Exception.Message -match 'already exist') { return "already in $GroupName" }
        throw
    }
}

# --- Read and check the CSV -------------------------------------------------

if (-not (Test-Path $CsvPath)) { throw "CSV not found: $CsvPath" }
$rows = @(Import-Csv -Path $CsvPath)
if ($rows.Count -eq 0) { throw "The CSV has no rows: $CsvPath" }

$required = 'FirstName', 'LastName', 'Department', 'JobTitle', 'Groups'
$columns = $rows[0].PSObject.Properties.Name
$missing = $required | Where-Object { $_ -notin $columns }
if ($missing) { throw "CSV is missing columns: $($missing -join ', ')" }

# --- Connect ----------------------------------------------------------------

if ($DryRun) {
    Write-Host 'DRY RUN: no connection to Microsoft 365, nothing will be changed.' -ForegroundColor Yellow
}
else {
    foreach ($module in 'Microsoft.Graph.Authentication', 'Microsoft.Graph.Users', 'Microsoft.Graph.Groups') {
        if (-not (Get-Module -ListAvailable -Name $module)) {
            throw "Module $module is missing. Run: Install-Module Microsoft.Graph -Scope CurrentUser"
        }
    }
    $connect = @{ Scopes = 'User.ReadWrite.All', 'Group.ReadWrite.All'; NoWelcome = $true }
    if ($TenantId) { $connect.TenantId = $TenantId }
    Connect-MgGraph @connect
    Write-Host "Connected as $((Get-MgContext).Account)"
}

# --- Process each person ----------------------------------------------------

$report = [System.Collections.Generic.List[object]]::new()
$usedNames = @{}

foreach ($row in $rows) {
    $first = $row.FirstName.Trim()
    $last = $row.LastName.Trim()
    $displayName = "$first $last"

    $alias = '{0}.{1}' -f (ConvertTo-AsciiName $first), (ConvertTo-AsciiName $last)
    if ($usedNames.ContainsKey($alias)) {
        $usedNames[$alias]++
        $alias = "$alias$($usedNames[$alias])"
    }
    else {
        $usedNames[$alias] = 1
    }
    $upn = "$alias@$Domain"

    $groups = @($LicenseGroupName) + @($row.Groups -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $notes = [System.Collections.Generic.List[string]]::new()
    $status = 'Planned'

    try {
        if ($DryRun) {
            $notes.Add("would create user and add to: $($groups -join ', ')")
        }
        else {
            $safeUpn = $upn.Replace("'", "''")
            $existing = Get-MgUser -Filter "userPrincipalName eq '$safeUpn'" -Property 'id' -ErrorAction Stop

            if ($existing) {
                $userId = $existing.Id
                $status = 'Existed'
                $notes.Add('user already existed, groups checked')
            }
            else {
                $tempPassword = New-TempPassword
                $body = @{
                    accountEnabled    = $true
                    displayName       = $displayName
                    givenName         = $first
                    surname           = $last
                    mailNickname      = $alias.Replace('.', '')
                    userPrincipalName = $upn
                    department        = $row.Department
                    jobTitle          = $row.JobTitle
                    usageLocation     = $UsageLocation
                    passwordProfile   = @{
                        password                      = $tempPassword
                        forceChangePasswordNextSignIn = $true
                    }
                }
                $newUser = New-MgUser -BodyParameter $body
                $userId = $newUser.Id
                $status = 'Created'
                if ($ShowPasswords) {
                    Write-Host "  $upn temporary password: $tempPassword" -ForegroundColor Cyan
                }
                $tempPassword = $null
            }

            # A group failure should not hide that the account itself was created.
            $groupFailed = $false
            foreach ($group in $groups) {
                try {
                    $notes.Add((Add-UserToGroup -UserId $userId -GroupName $group))
                }
                catch {
                    $groupFailed = $true
                    $notes.Add("could not add to ${group}: $($_.Exception.Message)")
                }
            }
            if ($groupFailed) { $status = "$status, group step failed" }
        }
    }
    catch {
        $status = 'Failed'
        $notes.Add($_.Exception.Message)
    }

    Write-Host ("{0,-8} {1}" -f $status, $upn)
    $report.Add([pscustomobject]@{
            UserPrincipalName = $upn
            DisplayName       = $displayName
            Department        = $row.Department
            JobTitle          = $row.JobTitle
            Status            = $status
            Notes             = $notes -join '; '
        })
}

$report | Export-Csv -Path $ReportPath -Encoding utf8
Write-Host "Report written to $ReportPath"
