#Requires -Version 7.0

<#
.SYNOPSIS
    Creates a Microsoft Purview DLP policy that detects Dutch citizen service numbers (BSN)
    in email, SharePoint and OneDrive, in simulation mode.

.DESCRIPTION
    The BSN appears in almost every Dutch care record, so finding it in the wrong place
    (an email to an outside address, a file shared with "Anyone") is the first data loss
    risk to watch in a care organisation.

    The policy starts in simulation mode (TestWithoutNotifications): it records matches
    in Purview so you can see how often BSNs move around, but it blocks nothing and does
    not bother users. Review the matches, then decide with the organisation whether to
    turn on policy tips or blocking.

    Uses the built-in sensitive information type for the BSN, looked up by name, so the
    script does not depend on its exact spelling.

    Run this in a fresh pwsh window: it uses the Exchange Online module (Connect-IPPSSession),
    which clashes with the Microsoft Graph module in one session.

.EXAMPLE
    ./New-PatientDataDlpPolicy.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [string]$PolicyName = 'NL Patient Data BSN (simulation)',

    # Number of BSNs in one item before it counts as a match.
    [int]$MinCount = 1,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be changed.' -ForegroundColor Yellow
    Write-Host "Would create DLP policy '$PolicyName' in simulation mode"
    Write-Host '  Locations: Exchange, SharePoint, OneDrive (all)'
    Write-Host "  Rule: content contains at least $MinCount Netherlands citizen service number (BSN)"
    Write-Host '  Action: none yet, matches are only recorded'
    return
}

if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
    throw 'Module ExchangeOnlineManagement is missing. Run: Install-Module ExchangeOnlineManagement -Scope CurrentUser'
}
Connect-IPPSSession -ShowBanner:$false

# Find the built-in BSN detector by name instead of hard-coding its spelling.
$sit = @(Get-DlpSensitiveInformationType | Where-Object { $_.Name -like '*Netherlands*' -and $_.Name -like '*BSN*' })
if ($sit.Count -ne 1) {
    $found = ($sit | ForEach-Object { $_.Name }) -join ', '
    throw "Expected one BSN sensitive information type, found $($sit.Count): $found"
}
$sitName = $sit[0].Name
Write-Host "Using sensitive information type: $sitName"

if (Get-DlpCompliancePolicy -Identity $PolicyName -ErrorAction SilentlyContinue) {
    Write-Host "Policy '$PolicyName' already exists. Nothing changed."
    return
}

New-DlpCompliancePolicy -Name $PolicyName `
    -Comment 'Detects Dutch citizen service numbers. Simulation mode: records matches, blocks nothing.' `
    -ExchangeLocation All -SharePointLocation All -OneDriveLocation All `
    -Mode TestWithoutNotifications | Out-Null
Write-Host "Created policy '$PolicyName' in simulation mode"

New-DlpComplianceRule -Name 'BSN detected' -Policy $PolicyName `
    -ContentContainsSensitiveInformation @(@{ Name = $sitName; minCount = "$MinCount" }) `
    -ReportSeverityLevel Medium | Out-Null
Write-Host "Created rule 'BSN detected'"

Write-Host ''
Write-Host 'The policy can take a few hours to reach all locations.'
Write-Host 'Matches appear in the Purview portal under Data loss prevention, then Activity explorer.'
