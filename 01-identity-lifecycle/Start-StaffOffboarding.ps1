#Requires -Version 7.0

<#
.SYNOPSIS
    Offboards a leaving employee in Microsoft 365 in a safe, fixed order.

.DESCRIPTION
    Steps, in this order:
      1. Block sign-in and revoke all active sessions (Microsoft Graph).
      2. Convert the mailbox to a shared mailbox, so mail is kept without a licence
         (Exchange Online). This is done BEFORE licences are removed.
      3. Optionally give the manager Full Access to that mailbox.
      4. Set an automatic reply that points senders to a colleague or team.
      5. Remove the user from all groups they can be removed from. Group-based
         licences go with the licence group; direct licences are removed at the end.

    Every step is logged to a CSV. Use -DryRun first: it reads nothing and changes nothing.

.EXAMPLE
    ./Start-StaffOffboarding.ps1 -UserPrincipalName anna.devries@contoso.nl -DryRun

.EXAMPLE
    ./Start-StaffOffboarding.ps1 -UserPrincipalName anna.devries@contoso.nl `
        -ManagerUpn sanne.bakker@contoso.nl -ForwardContact 'planning@contoso.nl'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$UserPrincipalName,

    # Gets Full Access to the converted shared mailbox.
    [string]$ManagerUpn,

    # Address mentioned in the automatic reply.
    [string]$ForwardContact,

    [string]$LogPath = './offboarding-log.csv',

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$log = [System.Collections.Generic.List[object]]::new()
function Write-Step {
    param([string]$Step, [string]$Result)
    $entry = [pscustomobject]@{ Time = (Get-Date -Format 's'); User = $UserPrincipalName; Step = $Step; Result = $Result }
    $log.Add($entry)
    Write-Host ("{0,-28} {1}" -f $Step, $Result)
}

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be read or changed.' -ForegroundColor Yellow
    Write-Step 'Block sign-in' 'planned'
    Write-Step 'Revoke sessions' 'planned'
    Write-Step 'Convert to shared mailbox' 'planned'
    if ($ManagerUpn) { Write-Step 'Manager Full Access' "planned for $ManagerUpn" }
    Write-Step 'Automatic reply' 'planned'
    Write-Step 'Remove from groups' 'planned'
    Write-Step 'Remove direct licences' 'planned'
    $log | Export-Csv -Path $LogPath -Encoding utf8
    return
}

foreach ($module in 'Microsoft.Graph.Authentication', 'Microsoft.Graph.Users', 'Microsoft.Graph.Users.Actions',
    'Microsoft.Graph.Groups', 'ExchangeOnlineManagement') {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        throw "Module $module is missing. Install Microsoft.Graph and ExchangeOnlineManagement first."
    }
}

$connect = @{ Scopes = 'User.ReadWrite.All', 'Group.ReadWrite.All', 'Directory.ReadWrite.All'; NoWelcome = $true }
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MgGraph @connect
Write-Host "Connected as $((Get-MgContext).Account)"

$user = Get-MgUser -UserId $UserPrincipalName -Property 'id,displayName,licenseAssignmentStates'

# 1. Block sign-in and revoke sessions
Update-MgUser -UserId $user.Id -AccountEnabled:$false
Write-Step 'Block sign-in' 'done'
Revoke-MgUserSignInSession -UserId $user.Id | Out-Null
Write-Step 'Revoke sessions' 'done'

# 2 to 4. Mailbox steps, BEFORE any group or licence is removed.
# They run in a separate PowerShell process: the Exchange Online and Graph modules load
# different versions of the same sign-in library and cannot share one session.
$helper = Join-Path $PSScriptRoot 'Set-OffboardedMailbox.ps1'
$helperArgs = @('-NoProfile', '-File', $helper, '-UserPrincipalName', $UserPrincipalName, '-DisplayName', "$($user.DisplayName)")
if ($ManagerUpn) { $helperArgs += @('-ManagerUpn', $ManagerUpn) }
if ($ForwardContact) { $helperArgs += @('-ForwardContact', $ForwardContact) }

Write-Host 'Running mailbox steps in a separate session (an Exchange sign-in window may open)...'
$output = & pwsh @helperArgs 2>&1
$mailboxOk = ($LASTEXITCODE -eq 0)
foreach ($line in $output) {
    $text = "$line"
    if ($text.StartsWith('STEP|')) {
        $parts = $text.Split('|', 3)
        Write-Step $parts[1] $parts[2]
    }
    elseif ($text.Trim()) {
        Write-Host "  $text"
    }
}

if (-not $mailboxOk) {
    Write-Step 'Mailbox steps' 'failed'
    $log | Export-Csv -Path $LogPath -Encoding utf8
    throw 'Mailbox steps failed. Groups and licences were left unchanged so no mail is lost. Fix the problem and run the script again.'
}

# 5. Remove from groups
$groups = Get-MgUserMemberOf -UserId $user.Id -All |
    Where-Object { $_.AdditionalProperties['@odata.type'] -eq '#microsoft.graph.group' }
foreach ($group in $groups) {
    $name = $group.AdditionalProperties['displayName']
    try {
        Remove-MgGroupMemberDirectoryObjectByRef -GroupId $group.Id -DirectoryObjectId $user.Id -ErrorAction Stop
        Write-Step 'Remove from group' "removed from $name"
    }
    catch {
        # Dynamic groups and some synced groups cannot be changed directly.
        Write-Step 'Remove from group' "could not remove from ${name}: $($_.Exception.Message)"
    }
}

# 6. Remove licences that were assigned directly
# Licences inherited from a group have AssignedByGroup set; those go with the group membership.
$directSkus = @($user.LicenseAssignmentStates |
    Where-Object { -not $_.AssignedByGroup } |
    ForEach-Object { $_.SkuId } |
    Select-Object -Unique)
if ($directSkus.Count -gt 0) {
    try {
        Set-MgUserLicense -UserId $user.Id -AddLicenses @() -RemoveLicenses $directSkus -ErrorAction Stop | Out-Null
        Write-Step 'Remove direct licences' "$($directSkus.Count) removed"
    }
    catch {
        Write-Step 'Remove direct licences' "not removed: $($_.Exception.Message)"
    }
}
else {
    Write-Step 'Remove direct licences' 'none assigned directly'
}

$log | Export-Csv -Path $LogPath -Encoding utf8
Write-Host "Log written to $LogPath"
