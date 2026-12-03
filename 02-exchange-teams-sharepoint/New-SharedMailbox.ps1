#Requires -Version 7.0

<#
.SYNOPSIS
    Creates a shared mailbox and gives a list of people Full Access and Send As.

.DESCRIPTION
    A common request in care organisations: a team mailbox such as planning@ or
    wijkzorg-utrecht@ that several people read and send from. The script is safe
    to run twice: it skips the mailbox if it exists and only adds missing permissions.

.EXAMPLE
    ./New-SharedMailbox.ps1 -Name 'Planning Utrecht' -Address planning.utrecht@contoso.nl `
        -Members sanne.bakker@contoso.nl, erion.berisha@contoso.nl -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Name,

    [Parameter(Mandatory)]
    [string]$Address,

    [Parameter(Mandatory)]
    [string[]]$Members,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be changed.' -ForegroundColor Yellow
    Write-Host "Would create shared mailbox '$Name' <$Address>"
    foreach ($member in $Members) { Write-Host "Would give Full Access and Send As to $member" }
    return
}

if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
    throw 'Module ExchangeOnlineManagement is missing. Run: Install-Module ExchangeOnlineManagement -Scope CurrentUser'
}
Connect-ExchangeOnline -ShowBanner:$false

$existing = Get-EXOMailbox -Identity $Address -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "Mailbox $Address already exists, checking permissions only."
}
else {
    $alias = ($Address -split '@')[0] -replace '[^a-zA-Z0-9]', ''
    New-Mailbox -Shared -Name $Name -DisplayName $Name -Alias $alias -PrimarySmtpAddress $Address | Out-Null
    Write-Host "Created shared mailbox $Address"
}

$fullAccess = @(Get-EXOMailboxPermission -Identity $Address | ForEach-Object { $_.User })
$sendAs = @(Get-EXORecipientPermission -Identity $Address | ForEach-Object { $_.Trustee })

foreach ($member in $Members) {
    if ($member -in $fullAccess) {
        Write-Host "Full Access already set for $member"
    }
    else {
        Add-MailboxPermission -Identity $Address -User $member -AccessRights FullAccess -InheritanceType All -AutoMapping $true | Out-Null
        Write-Host "Full Access granted to $member"
    }

    if ($member -in $sendAs) {
        Write-Host "Send As already set for $member"
    }
    else {
        Add-RecipientPermission -Identity $Address -Trustee $member -AccessRights SendAs -Confirm:$false | Out-Null
        Write-Host "Send As granted to $member"
    }
}
