#Requires -Version 7.0

<#
.SYNOPSIS
    Creates a basic set of Microsoft Purview sensitivity labels and publishes them.

.DESCRIPTION
    Four labels that fit a care organisation:
      Public                 information anyone may see
      Internal               normal work information, staff only
      Confidential           HR, finance, contracts; footer marking
      Patient Data           client and patient information; footer marking

    The labels only mark content here. Encryption and auto-labelling are deliberately
    left out: they need agreement with the organisation on who may open what, and
    getting them wrong locks people out of their own files.

    Labels can take up to 24 hours to appear in Office apps after publishing.
    Copilot respects sensitivity labels, so this is a basic step before a Copilot rollout.

.EXAMPLE
    ./New-SensitivityLabels.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [string]$PolicyName = 'Default label policy',
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$labels = @(
    @{ Name = 'Public'; Tooltip = 'Information anyone may see.'; Footer = '' }
    @{ Name = 'Internal'; Tooltip = 'Normal work information for staff only.'; Footer = '' }
    @{ Name = 'Confidential'; Tooltip = 'HR, finance and contract information.'; Footer = 'Confidential' }
    @{ Name = 'Patient Data'; Tooltip = 'Client and patient information. Share only with the care team.'; Footer = 'Confidential: patient data' }
)

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be changed.' -ForegroundColor Yellow
    foreach ($label in $labels) {
        $footer = if ($label.Footer) { " (footer: $($label.Footer))" } else { '' }
        Write-Host "Would create label '$($label.Name)'$footer"
    }
    Write-Host "Would publish them to all users in policy '$PolicyName'"
    return
}

if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
    throw 'Module ExchangeOnlineManagement is missing. Run: Install-Module ExchangeOnlineManagement -Scope CurrentUser'
}
Connect-IPPSSession -ShowBanner:$false

foreach ($label in $labels) {
    if (Get-Label -Identity $label.Name -ErrorAction SilentlyContinue) {
        Write-Host "Label '$($label.Name)' already exists"
        continue
    }
    $params = @{
        Name        = $label.Name
        DisplayName = $label.Name
        Tooltip     = $label.Tooltip
    }
    if ($label.Footer) {
        $params.ApplyContentMarkingFooterEnabled = $true
        $params.ApplyContentMarkingFooterText = $label.Footer
    }
    New-Label @params | Out-Null
    Write-Host "Created label '$($label.Name)'"
}

if (Get-LabelPolicy -Identity $PolicyName -ErrorAction SilentlyContinue) {
    Write-Host "Label policy '$PolicyName' already exists. Check its labels in the Purview portal."
}
else {
    New-LabelPolicy -Name $PolicyName -Labels ($labels | ForEach-Object { $_.Name }) -ExchangeLocation All | Out-Null
    Write-Host "Published labels to all users in '$PolicyName'"
}
