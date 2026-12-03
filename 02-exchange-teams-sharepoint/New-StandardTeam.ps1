#Requires -Version 7.0

<#
.SYNOPSIS
    Creates a private Team with a standard set of channels, owners and members.

.DESCRIPTION
    Teams created by hand drift apart: different channel names, public by accident,
    a single owner who then leaves. This script applies one standard:
      - always Private
      - at least two owners
      - the same channels every time
      - guests cannot create or edit channels
    The Team's SharePoint site and files are created with it.

.EXAMPLE
    ./New-StandardTeam.ps1 -Name 'Team Wijkzorg Utrecht' -Owners sanne.bakker@contoso.nl, it.admin@contoso.nl `
        -Members anna.devries@contoso.nl -DryRun
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Name,

    [string]$Description = '',

    [Parameter(Mandatory)]
    [string[]]$Owners,

    [string[]]$Members = @(),

    [string[]]$Channels = @('Planning', 'Overdracht', 'Kwaliteit en Veiligheid'),

    # Tenant ID or domain, so Windows cannot sign you in to the wrong tenant.
    [string]$TenantId,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($Owners.Count -lt 2) {
    throw 'A Team needs at least two owners, so it is not orphaned when someone leaves.'
}

if ($DryRun) {
    Write-Host 'DRY RUN: nothing will be changed.' -ForegroundColor Yellow
    Write-Host "Would create private Team '$Name'"
    Write-Host "Owners:   $($Owners -join ', ')"
    Write-Host "Members:  $($Members -join ', ')"
    Write-Host "Channels: $($Channels -join ', ')"
    return
}

if (-not (Get-Module -ListAvailable -Name MicrosoftTeams)) {
    throw 'Module MicrosoftTeams is missing. Run: Install-Module MicrosoftTeams -Scope CurrentUser'
}
$connect = @{}
if ($TenantId) { $connect.TenantId = $TenantId }
Connect-MicrosoftTeams @connect | Out-Null

$existing = @(Get-Team -DisplayName $Name | Where-Object { $_.DisplayName -eq $Name })
if ($existing.Count -gt 0) {
    $team = $existing[0]
    Write-Host "Team $Name already exists, checking owners, members and channels."
}
else {
    # New-Team rejects an empty description, so only pass one when it is set.
    $newTeam = @{
        DisplayName                    = $Name
        Visibility                     = 'Private'
        AllowGuestCreateUpdateChannels = $false
        AllowGuestDeleteChannels       = $false
    }
    if ($Description) { $newTeam.Description = $Description }

    $team = $null
    try {
        $team = New-Team @newTeam
    }
    catch {
        # New-Team often times out while Teams is still creating the Team in the
        # background, especially in a new tenant. Wait for it to appear instead of failing.
        if ($_.Exception.Message -notmatch 'cancel|time') { throw }
        Write-Host 'Teams is slow to answer. Waiting up to 3 minutes for the Team to appear...' -ForegroundColor Yellow
        for ($i = 0; $i -lt 12 -and -not $team; $i++) {
            Start-Sleep -Seconds 15
            $team = Get-Team -DisplayName $Name | Where-Object { $_.DisplayName -eq $Name } | Select-Object -First 1
        }
        if (-not $team) {
            throw "The Team did not appear within 3 minutes. Check with Get-Team before running the script again."
        }
    }
    Write-Host "Created Team $Name ($($team.GroupId))"
}

function Add-TeamPerson {
    param([string]$User, [string]$Role)
    try {
        Add-TeamUser -GroupId $team.GroupId -User $User -Role $Role -ErrorAction Stop
        Write-Host "$Role added: $User"
    }
    catch {
        # The person running the script is usually made owner automatically.
        Write-Host "$Role not added: ${User}: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

foreach ($owner in $Owners) { Add-TeamPerson -User $owner -Role Owner }
foreach ($member in $Members) { Add-TeamPerson -User $member -Role Member }

$currentChannels = @(Get-TeamChannel -GroupId $team.GroupId | ForEach-Object { $_.DisplayName })
$Channels = @($Channels | Where-Object { $_ -notin $currentChannels })
foreach ($channel in $Channels) {
    New-TeamChannel -GroupId $team.GroupId -DisplayName $channel | Out-Null
    Write-Host "Channel created: $channel"
}
