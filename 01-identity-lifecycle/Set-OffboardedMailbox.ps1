#Requires -Version 7.0

<#
.SYNOPSIS
    Exchange Online part of offboarding. Called by Start-StaffOffboarding.ps1.

.DESCRIPTION
    Runs in its own PowerShell process, because the Exchange Online module and the
    Microsoft Graph module load different versions of the same sign-in library
    (Microsoft.Identity.Client) and cannot share one session.

    Converts the mailbox to shared, optionally gives the manager Full Access, and
    sets an automatic reply. Writes one line per step as  STEP|<step>|<result>
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$UserPrincipalName,

    [string]$DisplayName,
    [string]$ManagerUpn,
    [string]$ForwardContact
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Out-Step {
    param([string]$Step, [string]$Result)
    Write-Output "STEP|$Step|$Result"
}

Connect-ExchangeOnline -ShowBanner:$false

$mailbox = Get-EXOMailbox -Identity $UserPrincipalName -ErrorAction SilentlyContinue
if (-not $mailbox) {
    Out-Step 'Mailbox steps' 'skipped, no mailbox found'
    Disconnect-ExchangeOnline -Confirm:$false
    return
}

if ($mailbox.RecipientTypeDetails -ne 'SharedMailbox') {
    Set-Mailbox -Identity $UserPrincipalName -Type Shared
    Out-Step 'Convert to shared mailbox' 'done'
}
else {
    Out-Step 'Convert to shared mailbox' 'already shared'
}

if ($ManagerUpn) {
    Add-MailboxPermission -Identity $UserPrincipalName -User $ManagerUpn -AccessRights FullAccess `
        -InheritanceType All -AutoMapping $true | Out-Null
    Out-Step 'Manager Full Access' "granted to $ManagerUpn"
}

$name = if ($DisplayName) { $DisplayName } else { $UserPrincipalName }
$contactLine = if ($ForwardContact) { " Please contact $ForwardContact." } else { '' }
$message = "$name no longer works here.$contactLine"
Set-MailboxAutoReplyConfiguration -Identity $UserPrincipalName -AutoReplyState Enabled `
    -InternalMessage $message -ExternalMessage $message -ExternalAudience All
Out-Step 'Automatic reply' 'enabled'

Disconnect-ExchangeOnline -Confirm:$false
