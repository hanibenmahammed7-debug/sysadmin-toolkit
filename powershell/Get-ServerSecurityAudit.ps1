<#
.SYNOPSIS
    Local Windows Server security & patch posture audit.
.EXAMPLE
    .\Get-ServerSecurityAudit.ps1
#>
[CmdletBinding()]
param()

Write-Host "`n=== LOCAL ADMINISTRATORS GROUP ===" -ForegroundColor Cyan
try {
    Get-LocalGroupMember -Group 'Administrators' -ErrorAction Stop |
        Select-Object Name, ObjectClass, PrincipalSource | Format-Table -AutoSize
}
catch {
    Write-Warning "Could not enumerate local admins: $($_.Exception.Message)"
}

Write-Host "=== RDP CONFIGURATION ===" -ForegroundColor Cyan
$rdp = Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -ErrorAction SilentlyContinue
$nla = Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -ErrorAction SilentlyContinue
$rdpEnabled = if ($rdp -and $rdp.fDenyTSConnections -eq 0) { 'Enabled' } else { 'Disabled' }
Write-Host "RDP Enabled        : $rdpEnabled"
Write-Host "NLA Required (NLA) : $(if ($nla -and $nla.UserAuthentication -eq 1) { 'Yes' } else { 'No / Unknown' })"

Write-Host "`n=== WINDOWS FIREWALL PROFILES ===" -ForegroundColor Cyan
if (Get-Command Get-NetFirewallProfile -ErrorAction SilentlyContinue) {
    Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction | Format-Table -AutoSize
}
else {
    netsh advfirewall show allprofiles
}

Write-Host "=== LOCAL ACCOUNT PASSWORD POLICY ===" -ForegroundColor Cyan
net accounts

Write-Host "`n=== PENDING REBOOT / LAST UPDATE ===" -ForegroundColor Cyan
$rebootPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
)
$pending = $rebootPaths | Where-Object { Test-Path $_ }
Write-Host "Reboot Pending     : $(if ($pending) { 'YES - reboot required' } else { 'No' })"

try {
    $lastHotfix = Get-HotFix | Sort-Object InstalledOn -Descending -ErrorAction Stop | Select-Object -First 5 HotFixID, Description, InstalledOn
    $lastHotfix | Format-Table -AutoSize
}
catch {
    Write-Warning "Could not query installed hotfixes."
}
