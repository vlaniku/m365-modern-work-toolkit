#Requires -Version 7.0

<#
.SYNOPSIS
    Read-only check of SharePoint and OneDrive sharing settings, with plain-language risks.

.DESCRIPTION
    How far files can be shared outside the organisation is decided first by the tenant
    sharing setting. If "Anyone" links are allowed, a single click can make a file with
    patient data reachable by anyone who gets the link, and Copilot can quote it to any
    colleague who has access.

    The script reads the tenant's SharePoint and OneDrive sharing settings through
    Microsoft Graph and explains each one. It changes nothing.

    Permission: SharePointTenantSettings.Read.All (delegated). A SharePoint or Global
    administrator has to consent the first time.

.EXAMPLE
    ./Get-SharingSettingsReport.ps1 -TenantId yourtenant.onmicrosoft.com
#>
[CmdletBinding()]
param(
    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-Module -ListAvailable -Name Microsoft.Graph.Authentication)) {
    throw 'Module Microsoft.Graph.Authentication is missing. Run: Install-Module Microsoft.Graph -Scope CurrentUser'
}

$connect = @{ Scopes = 'SharePointTenantSettings.Read.All'; NoWelcome = $true }
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MgGraph @connect
Write-Host "Connected as $((Get-MgContext).Account)"

$settings = Invoke-MgGraphRequest -Method GET -Uri 'v1.0/admin/sharepoint/settings'

$sharingMeaning = @{
    'externalUserAndGuestSharing'    = @('High', 'Anyone links are allowed: files can be opened by anyone who has the link, without signing in.')
    'externalUserSharingOnly'        = @('Medium', 'Sharing with outside people is allowed, but they must sign in. No Anyone links.')
    'existingExternalUserSharingOnly' = @('Low', 'Only guests who already exist in the directory can be given access.')
    'disabled'                       = @('Low', 'No sharing outside the organisation.')
}

$capability = "$($settings['sharingCapability'])"
$risk, $meaning = if ($sharingMeaning.ContainsKey($capability)) { $sharingMeaning[$capability] } else { @('Unknown', 'Unrecognised value, check the SharePoint admin center.') }

$rows = @(
    [pscustomobject]@{
        Setting = 'Sharing level (SharePoint and OneDrive)'
        Value   = $capability
        Risk    = $risk
        Meaning = $meaning
    }
    [pscustomobject]@{
        Setting = 'Guests can reshare'
        Value   = "$($settings['isResharingByExternalUsersEnabled'])"
        Risk    = if ($settings['isResharingByExternalUsersEnabled']) { 'Medium' } else { 'Low' }
        Meaning = 'Whether outside people can share your files on with others.'
    }
    [pscustomobject]@{
        Setting = 'Domain restriction'
        Value   = "$($settings['sharingDomainRestrictionMode'])"
        Risk    = if ("$($settings['sharingDomainRestrictionMode'])" -eq 'none') { 'Medium' } else { 'Low' }
        Meaning = 'Whether sharing is limited to (or blocked for) specific outside domains, for example partner hospitals.'
    }
)

Write-Host ''
$rows | Format-Table Setting, Value, Risk -AutoSize
foreach ($row in $rows) {
    Write-Host ("{0}: {1}" -f $row.Setting, $row.Meaning)
}

Write-Host ''
if ($risk -eq 'High') {
    Write-Host 'Advice for a care organisation: lower the sharing level to "New and existing guests" so every outside person must sign in,' -ForegroundColor Yellow
    Write-Host 'and allow Anyone links only on specific sites that need them, never on sites with patient data.' -ForegroundColor Yellow
}
