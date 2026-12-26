<#
.SYNOPSIS
    Creates Active Directory users in bulk from a CSV file.
.DESCRIPTION
    Reads a CSV with columns: FirstName, LastName, Username, Department.
    Generates a cryptographically random password per user, creates the account
    in the specified OU, and logs results to CSV. Supports -WhatIf dry runs.
.EXAMPLE
    .\New-BulkADUsers.ps1 -CsvPath .\users.csv -TargetOU "OU=Staff,DC=corp,DC=local" -WhatIf
.EXAMPLE
    .\New-BulkADUsers.ps1 -CsvPath .\users.csv -TargetOU "OU=Staff,DC=corp,DC=local"
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [string]$CsvPath,

    [Parameter(Mandatory = $true)]
    [string]$TargetOU,

    [string]$DomainDNS = (Get-ADDomain -ErrorAction SilentlyContinue).DNSRoot,

    [string]$LogPath = ".\ad-user-creation-$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
)

Import-Module ActiveDirectory -ErrorAction Stop

if (-not (Test-Path -LiteralPath $CsvPath)) {
    throw "CSV file not found: $CsvPath"
}
if (-not $DomainDNS) {
    throw "Could not determine DomainDNS automatically. Pass -DomainDNS explicitly."
}

function New-StrongPassword {
    param([int]$Length = 16)
    $chars = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%*?'
    $bytes = New-Object byte[] $Length
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}

$results = @()
$users = Import-Csv -LiteralPath $CsvPath

foreach ($u in $users) {
    $sam = ($u.Username).Trim()
    if ([string]::IsNullOrWhiteSpace($sam)) {
        Write-Warning "Skipping row with empty Username: $($u | Out-String)"
        continue
    }

    $upn = "$sam@$DomainDNS"
    $existing = Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue

    if ($existing) {
        Write-Warning "User '$sam' already exists - skipping."
        $results += [pscustomobject]@{ Username = $sam; UPN = $upn; Status = 'Skipped (exists)'; Password = '' }
        continue
    }

    if ($PSCmdlet.ShouldProcess($sam, "Create AD user in $TargetOU")) {
        try {
            $pwdPlain = New-StrongPassword -Length 16
            $pwdSecure = ConvertTo-SecureString $pwdPlain -AsPlainText -Force
            $params = @{
                Name                  = "$($u.FirstName) $($u.LastName)"
                GivenName             = $u.FirstName
                Surname               = $u.LastName
                SamAccountName        = $sam
                UserPrincipalName     = $upn
                DisplayName           = "$($u.FirstName) $($u.LastName)"
                Department            = $u.Department
                Path                  = $TargetOU
                AccountPassword       = $pwdSecure
                Enabled               = $true
                ChangePasswordAtLogon = $true
            }
            New-ADUser @params -ErrorAction Stop
            Write-Host "[OK] Created $sam" -ForegroundColor Green
            $results += [pscustomobject]@{ Username = $sam; UPN = $upn; Status = 'Created'; Password = $pwdPlain }
        }
        catch {
            Write-Error "Failed to create '$sam': $($_.Exception.Message)"
            $results += [pscustomobject]@{ Username = $sam; UPN = $upn; Status = "Error: $($_.Exception.Message)"; Password = '' }
        }
    }
}

$results | Export-Csv -LiteralPath $LogPath -NoTypeInformation -Encoding UTF8
Write-Host "`nResults written to $LogPath" -ForegroundColor Cyan
Write-Warning "The results file contains initial passwords - deliver it securely and delete it once distributed."
