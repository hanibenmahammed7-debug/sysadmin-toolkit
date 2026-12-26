<#
.SYNOPSIS
    Checks core Active Directory health on a domain controller or RSAT workstation.
.DESCRIPTION
    Verifies critical AD services, FSMO role holders, replication status, and
    recent Directory Service errors (last 24 hours).
.EXAMPLE
    .\Get-ADHealth.ps1
#>
[CmdletBinding()]
param(
    [int]$EventHours = 24
)

Write-Host "`n=== AD SERVICES ===" -ForegroundColor Cyan
$services = 'NTDS', 'DNS', 'Kdc', 'Netlogon', 'DFSR'
foreach ($svc in $services) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($null -eq $s) {
        Write-Host ("{0,-12} : Not installed / not found" -f $svc) -ForegroundColor DarkGray
    }
    elseif ($s.Status -eq 'Running') {
        Write-Host ("{0,-12} : Running ({1})" -f $svc, $s.StartType) -ForegroundColor Green
    }
    else {
        Write-Host ("{0,-12} : {1}  [ATTENTION]" -f $svc, $s.Status) -ForegroundColor Red
    }
}

if (Get-Module -ListAvailable -Name ActiveDirectory) {
    Import-Module ActiveDirectory
    Write-Host "`n=== FSMO ROLE HOLDERS ===" -ForegroundColor Cyan
    try {
        $domain = Get-ADDomain
        $forest = Get-ADForest
        [pscustomobject]@{
            PDCEmulator      = $domain.PDCEmulator
            RIDMaster        = $domain.RIDMaster
            Infrastructure   = $domain.InfrastructureMaster
            SchemaMaster     = $forest.SchemaMaster
            DomainNaming     = $forest.DomainNamingMaster
        } | Format-List

        Write-Host "`n=== DOMAIN CONTROLLERS ===" -ForegroundColor Cyan
        Get-ADDomainController -Filter * |
            Select-Object Name, IPv4Address, OperatingSystem, IsGlobalCatalog |
            Format-Table -AutoSize
    }
    catch {
        Write-Warning "Could not query AD Domain Services: $($_.Exception.Message)"
    }
}
else {
    Write-Warning "ActiveDirectory PowerShell module not found. Install RSAT or run on a DC."
}

Write-Host "=== REPLICATION SUMMARY (repadmin) ===" -ForegroundColor Cyan
if (Get-Command repadmin.exe -ErrorAction SilentlyContinue) {
    repadmin /replsummary
    Write-Host "`n--- Showrepl errors (if any) ---"
    repadmin /showrepl * /errorsonly 2>$null
}
else {
    Write-Warning "repadmin.exe not found on this machine."
}

Write-Host "`n=== DIRECTORY SERVICE EVENTS (Last $EventHours hours, Error/Critical) ===" -ForegroundColor Cyan
try {
    $start = (Get-Date).AddHours(-1 * $EventHours)
    $events = Get-WinEvent -FilterHashtable @{
        LogName   = 'Directory Service'
        Level     = 1, 2
        StartTime = $start
    } -ErrorAction Stop | Select-Object -First 15 TimeCreated, Id, ProviderName, Message

    if ($events) { $events | Format-List }
    else { Write-Host "No Critical/Error Directory Service events in window." -ForegroundColor Green }
}
catch {
    Write-Host "Directory Service log not present on this host (expected on non-DCs)." -ForegroundColor DarkGray
}
