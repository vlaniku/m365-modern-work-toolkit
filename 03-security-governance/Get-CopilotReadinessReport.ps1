#Requires -Version 7.0

<#
.SYNOPSIS
    Read-only Copilot readiness check for a Microsoft 365 tenant, saved as an HTML report.

.DESCRIPTION
    Microsoft 365 Copilot can only show people what they already have access to.
    So before a rollout, the useful questions are about identity and permissions:
      1. Licences: which plans exist, and how many Copilot licences are assigned.
      2. Public Microsoft 365 groups and Teams: their content is open to everyone
         in the organisation, so Copilot can surface it to anyone.
      3. Guest accounts: outside people who may still have access.
      4. Members without MFA registered.

    The script only reads. It changes nothing in the tenant.
    Use -DemoData to produce a sample report without connecting to any tenant.

.EXAMPLE
    ./Get-CopilotReadinessReport.ps1 -DemoData

.EXAMPLE
    ./Get-CopilotReadinessReport.ps1 -OutputPath ./copilot-readiness.html
#>
[CmdletBinding()]
param(
    [string]$OutputPath = './copilot-readiness.html',

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId,

    # Build the report from made-up data, without connecting to Microsoft 365.
    [switch]$DemoData
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$mfaNote = ''
$mfaFailed = $false
$unverified = 0

if ($DemoData) {
    $tenantName = 'Demo tenant (made-up data)'
    $licences = @(
        [pscustomobject]@{ Plan = 'SPB'; Assigned = 212; Available = 250 }
        [pscustomobject]@{ Plan = 'Microsoft_365_Copilot'; Assigned = 8; Available = 25 }
    )
    $publicGroups = @(
        [pscustomobject]@{ Name = 'Alle Zorgmedewerkers'; IsTeam = $true; Created = '2021-03-14' }
        [pscustomobject]@{ Name = 'Directie Overleg'; IsTeam = $true; Created = '2022-09-02' }
        [pscustomobject]@{ Name = 'HR Dossiers'; IsTeam = $false; Created = '2020-11-20' }
    )
    $guests = @(
        [pscustomobject]@{ Name = 'Leverancier Planning'; Mail = 'support@example.com'; Created = '2023-01-10' }
    )
    $noMfa = @(
        [pscustomobject]@{ Name = 'Sanne Bakker'; UserPrincipalName = 'sanne.bakker@demo.example' }
        [pscustomobject]@{ Name = 'Erion Berisha'; UserPrincipalName = 'erion.berisha@demo.example' }
    )
}
else {
    foreach ($module in 'Microsoft.Graph.Authentication', 'Microsoft.Graph.Users', 'Microsoft.Graph.Groups',
        'Microsoft.Graph.Identity.DirectoryManagement', 'Microsoft.Graph.Reports') {
        if (-not (Get-Module -ListAvailable -Name $module)) {
            throw "Module $module is missing. Run: Install-Module Microsoft.Graph -Scope CurrentUser"
        }
    }

    $connect = @{ Scopes = 'Organization.Read.All', 'Group.Read.All', 'User.Read.All', 'AuditLog.Read.All', 'UserAuthenticationMethod.Read.All'; NoWelcome = $true }
    if ($TenantId) { $connect.TenantId = $TenantId }
    Connect-MgGraph @connect
    Write-Host "Connected as $((Get-MgContext).Account)"

    $tenantName = (Get-MgOrganization).DisplayName

    $licences = Get-MgSubscribedSku -All | ForEach-Object {
        [pscustomobject]@{
            Plan      = $_.SkuPartNumber
            Assigned  = $_.ConsumedUnits
            Available = $_.PrepaidUnits.Enabled
        }
    }

    $publicGroups = Get-MgGroup -All -Filter "groupTypes/any(c:c eq 'Unified')" `
        -Property 'id,displayName,visibility,resourceProvisioningOptions,createdDateTime' |
        Where-Object { $_.Visibility -eq 'Public' } |
        ForEach-Object {
            [pscustomobject]@{
                Name    = $_.DisplayName
                IsTeam  = ($_.ResourceProvisioningOptions -contains 'Team')
                Created = $_.CreatedDateTime
            }
        }

    $guests = Get-MgUser -All -Filter "userType eq 'Guest'" -ConsistencyLevel eventual -CountVariable guestCount `
        -Property 'displayName,mail,createdDateTime' |
        ForEach-Object {
            [pscustomobject]@{ Name = $_.DisplayName; Mail = $_.Mail; Created = $_.CreatedDateTime }
        }

    try {
        $registration = @(Get-MgReportAuthenticationMethodUserRegistrationDetail -All)
        $noMfa = @($registration |
            Where-Object { $_.UserType -eq 'member' -and -not $_.IsMfaRegistered } |
            ForEach-Object {
                [pscustomobject]@{ Name = $_.UserDisplayName; UserPrincipalName = $_.UserPrincipalName; Status = 'No MFA method registered' }
            })

        # Microsoft refreshes the registration report with a delay, so new accounts can be
        # missing from it. Missing is not the same as safe: list them as unverified.
        $inReport = @{}
        foreach ($r in $registration) { $inReport[$r.UserPrincipalName.ToLowerInvariant()] = $true }
        $missing = @(Get-MgUser -All -Filter "userType eq 'Member'" -ConsistencyLevel eventual -CountVariable memberCount `
                -Property 'displayName,userPrincipalName' |
            Where-Object { -not $inReport.ContainsKey($_.UserPrincipalName.ToLowerInvariant()) } |
            ForEach-Object {
                [pscustomobject]@{ Name = $_.DisplayName; UserPrincipalName = $_.UserPrincipalName; Status = 'Not in the MFA report yet, check manually' }
            })
        $unverified = $missing.Count
        if ($unverified -gt 0) {
            $noMfa = $noMfa + $missing
            $mfaNote = "$unverified member account(s) are not in Microsoft's MFA registration report yet. The report updates with a delay, so treat them as unverified, not as safe."
            Write-Warning $mfaNote
        }
    }
    catch {
        $noMfa = @()
        $mfaFailed = $true
        $mfaNote = 'MFA data could not be read. This report needs Microsoft Entra ID P1 or P2 and a role such as Reports Reader.'
        Write-Warning $mfaNote
    }
}

$licences = @($licences)
$publicGroups = @($publicGroups)
$guests = @($guests)
$noMfa = @($noMfa)

# --- Summary ----------------------------------------------------------------

$copilot = @($licences | Where-Object { $_.Plan -like '*Copilot*' })
if ($copilot.Count -gt 0) {
    $assigned = ($copilot | Measure-Object -Property Assigned -Sum).Sum
    $available = ($copilot | Measure-Object -Property Available -Sum).Sum
    $copilotResult = "$assigned of $available assigned"
}
else {
    $copilotResult = 'No Copilot licences found'
}

$mfaResult = if ($mfaFailed) { 'Not available' }
elseif ($unverified -gt 0) { "$($noMfa.Count) ($unverified not verified yet)" }
else { $noMfa.Count }

$summary = @(
    [pscustomobject]@{
        Check  = 'Copilot licences'
        Result = $copilotResult
        Why    = 'Shows how far the rollout has gone and how many licences are unused.'
    }
    [pscustomobject]@{
        Check  = 'Public groups and Teams'
        Result = $publicGroups.Count
        Why    = 'Everyone in the organisation can open this content, so Copilot can surface it to anyone. Check each one.'
    }
    [pscustomobject]@{
        Check  = 'Guest accounts'
        Result = $guests.Count
        Why    = 'Outside people with access. Remove the ones that are no longer needed.'
    }
    [pscustomobject]@{
        Check  = 'Members without MFA'
        Result = $mfaResult
        Why    = 'An account without MFA is easier to take over, and Copilot gives that account fast access to its data.'
    }
)

# --- HTML -------------------------------------------------------------------

function ConvertTo-Section {
    param([string]$Title, [object[]]$Items, [string]$Note)
    $noteHtml = if ($Note) { "<p class='note'>$([System.Net.WebUtility]::HtmlEncode($Note))</p>" } else { '' }
    if ($Items.Count -eq 0) {
        return "<h2>$Title</h2>$noteHtml<p class='note'>None found.</p>"
    }
    $table = ($Items | ConvertTo-Html -Fragment) -join "`n"
    return "<h2>$Title</h2>$noteHtml$table"
}

$style = @'
<style>
body { font-family: "Segoe UI", Arial, sans-serif; margin: 32px; color: #1f2937; max-width: 960px; }
h1 { font-size: 22px; margin-bottom: 4px; }
h2 { font-size: 16px; margin-top: 28px; }
table { border-collapse: collapse; font-size: 13px; width: 100%; }
th, td { border: 1px solid #d1d5db; padding: 6px 10px; text-align: left; vertical-align: top; }
th { background: #f3f4f6; }
.note { color: #6b7280; font-size: 13px; }
.demo { background: #fef3c7; border: 1px solid #f59e0b; padding: 8px 12px; font-size: 13px; }
</style>
'@

$tenantHtml = [System.Net.WebUtility]::HtmlEncode($tenantName)
$generated = Get-Date -Format 'yyyy-MM-dd HH:mm'
$demoBanner = if ($DemoData) { "<p class='demo'>Demo data. This report was not generated from a real tenant.</p>" } else { '' }

$body = @(
    "<h1>Copilot readiness report</h1>"
    "<p class='note'>$tenantHtml, generated $generated. Read-only check.</p>"
    $demoBanner
    (ConvertTo-Section -Title 'Summary' -Items $summary)
    (ConvertTo-Section -Title 'Licences' -Items $licences)
    (ConvertTo-Section -Title 'Public Microsoft 365 groups and Teams' -Items $publicGroups -Note 'Make private, or confirm the content is fine for everyone.')
    (ConvertTo-Section -Title 'Guest accounts' -Items $guests)
    (ConvertTo-Section -Title 'Members without MFA, or not yet verified' -Items $noMfa -Note $mfaNote)
) -join "`n"

$html = "<!DOCTYPE html>`n<html lang='en'><head><meta charset='utf-8'><title>Copilot readiness report</title>$style</head><body>$body</body></html>"
$html | Out-File -FilePath $OutputPath -Encoding utf8
Write-Host "Report written to $OutputPath"
