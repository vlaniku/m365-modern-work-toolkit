#Requires -Version 7.0

<#
.SYNOPSIS
    First-line check for "I can't sign in": account state, MFA methods and recent sign-ins.

.DESCRIPTION
    Read-only. Pulls together what a service desk engineer usually checks in three
    different admin pages, and explains the most common error codes in plain words.

    Needs Microsoft Entra ID P1 for sign-in logs, and a role such as Reports Reader
    or Global Reader.

.EXAMPLE
    ./Get-UserSignInDiagnostics.ps1 -UserPrincipalName anna.devries@contoso.nl -Last 15
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$UserPrincipalName,

    [int]$Last = 10,

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# The error codes the service desk sees most often.
$knownErrors = @{
    0      = 'Success'
    50053  = 'Account locked after too many failed attempts'
    50055  = 'Password has expired'
    50057  = 'Account is disabled'
    50074  = 'MFA required, user did not complete it'
    50076  = 'MFA required for this sign-in'
    50126  = 'Wrong username or password'
    50158  = 'External security challenge not completed'
    53003  = 'Blocked by a Conditional Access policy'
    500121 = 'MFA failed or was denied by the user'
}

foreach ($module in 'Microsoft.Graph.Authentication', 'Microsoft.Graph.Users', 'Microsoft.Graph.Identity.SignIns', 'Microsoft.Graph.Reports') {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        throw "Module $module is missing. Run: Install-Module Microsoft.Graph -Scope CurrentUser"
    }
}
$connect = @{ Scopes = 'User.Read.All', 'AuditLog.Read.All', 'UserAuthenticationMethod.Read.All'; NoWelcome = $true }
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MgGraph @connect
Write-Host "Connected as $((Get-MgContext).Account)"

# Account
$user = Get-MgUser -UserId $UserPrincipalName -Property 'id,displayName,accountEnabled,lastPasswordChangeDateTime,assignedLicenses'
Write-Host ''
Write-Host "User:                 $($user.DisplayName) <$UserPrincipalName>"
Write-Host "Account enabled:      $($user.AccountEnabled)"
Write-Host "Password last changed: $($user.LastPasswordChangeDateTime)"
Write-Host "Licences assigned:    $(@($user.AssignedLicenses).Count)"

# MFA methods
$methods = @(Get-MgUserAuthenticationMethod -UserId $user.Id |
    ForEach-Object { ($_.AdditionalProperties['@odata.type'] -replace '#microsoft.graph.', '') -replace 'AuthenticationMethod$', '' })
Write-Host "Sign-in methods:      $($methods -join ', ')"
if (-not ($methods | Where-Object { $_ -ne 'password' })) {
    Write-Host '  No MFA method registered.' -ForegroundColor Yellow
}

# Recent sign-ins
$safeUpn = $UserPrincipalName.Replace("'", "''")
$signIns = Get-MgAuditLogSignIn -Filter "userPrincipalName eq '$safeUpn'" -Top $Last

Write-Host ''
if (@($signIns).Count -eq 0) {
    Write-Host 'No sign-ins found in the log for this user.' -ForegroundColor Yellow
    Write-Host 'Either the user has not signed in yet, or the log has not caught up: sign-in logs can lag,'
    Write-Host 'especially in a new tenant, and they need Microsoft Entra ID P1. Check again later before drawing conclusions.'
    return
}
Write-Host "Last $Last sign-ins:"
$signIns | ForEach-Object {
    $code = $_.Status.ErrorCode
    $meaning = if ($knownErrors.ContainsKey([int]$code)) { $knownErrors[[int]$code] } else { $_.Status.FailureReason }
    [pscustomobject]@{
        Time              = $_.CreatedDateTime
        App               = $_.AppDisplayName
        Result            = $meaning
        Code              = $code
        ConditionalAccess = $_.ConditionalAccessStatus
        Location          = "$($_.Location.City), $($_.Location.CountryOrRegion)"
        IP                = $_.IpAddress
    }
} | Format-Table -AutoSize

$failures = @($signIns | Where-Object { $_.Status.ErrorCode -ne 0 })
if ($failures.Count -gt 0) {
    $latest = $failures[0].Status.ErrorCode
    $hint = if ($knownErrors.ContainsKey([int]$latest)) { $knownErrors[[int]$latest] } else { 'see the failure reason above' }
    Write-Host "Most recent failure: $latest, $hint" -ForegroundColor Yellow
}
else {
    Write-Host 'No failed sign-ins in this window. Check the device, the app, or whether the user is signing in to the right account.'
}
