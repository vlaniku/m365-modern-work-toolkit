#Requires -Version 7.0

<#
.SYNOPSIS
    Creates a Conditional Access policy that requires MFA for all users, in report-only mode.

.DESCRIPTION
    Report-only mode means the policy is evaluated and logged in the sign-in logs,
    but nobody is blocked. Review the results for a week or two, then switch it on.

    An emergency access ("break-glass") group is always excluded, so admins can
    never lock themselves out of the tenant. The script refuses to run without one.

    Requires Microsoft Entra ID P1 (included in Microsoft 365 Business Premium).

.EXAMPLE
    ./New-MfaConditionalAccessPolicy.ps1 -BreakGlassGroupName 'CA-Exclude-BreakGlass' -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$BreakGlassGroupName,

    [string]$PolicyName = 'CA001 Require MFA for all users',

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function New-PolicyBody {
    param([string]$ExcludeGroupId)
    return @{
        displayName   = $PolicyName
        state         = 'enabledForReportingButNotEnforced'
        conditions    = @{
            users          = @{
                includeUsers  = @('All')
                excludeGroups = @($ExcludeGroupId)
            }
            applications   = @{
                includeApplications = @('All')
            }
            clientAppTypes = @('all')
        }
        grantControls = @{
            operator        = 'OR'
            builtInControls = @('mfa')
        }
    }
}

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be changed. Policy that would be created:' -ForegroundColor Yellow
    New-PolicyBody -ExcludeGroupId "<id of $BreakGlassGroupName>" | ConvertTo-Json -Depth 5
    return
}

foreach ($module in 'Microsoft.Graph.Authentication', 'Microsoft.Graph.Groups', 'Microsoft.Graph.Identity.SignIns') {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        throw "Module $module is missing. Run: Install-Module Microsoft.Graph -Scope CurrentUser"
    }
}
$connect = @{ Scopes = 'Policy.ReadWrite.ConditionalAccess', 'Policy.Read.All', 'Group.Read.All'; NoWelcome = $true }
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MgGraph @connect
Write-Host "Connected as $((Get-MgContext).Account)"

$safeName = $BreakGlassGroupName.Replace("'", "''")
$group = @(Get-MgGroup -Filter "displayName eq '$safeName'" -Property 'id,displayName')
if ($group.Count -ne 1) {
    throw "Expected exactly one group named '$BreakGlassGroupName', found $($group.Count). Create it and add the emergency accounts first."
}

$existing = @(Get-MgIdentityConditionalAccessPolicy -All | Where-Object { $_.DisplayName -eq $PolicyName })
if ($existing.Count -gt 0) {
    Write-Host "A policy named '$PolicyName' already exists. Nothing changed."
    return
}

$policy = New-MgIdentityConditionalAccessPolicy -BodyParameter (New-PolicyBody -ExcludeGroupId $group[0].Id)
Write-Host "Created '$($policy.DisplayName)' in report-only mode ($($policy.Id))."
Write-Host 'Check the Report-only tab in the sign-in logs before turning it on.'
