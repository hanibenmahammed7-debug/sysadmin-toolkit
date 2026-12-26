# SysAdmin Toolkit

A collection of practical, production-minded **Bash** and **PowerShell** scripts for day-to-day system administration on Linux and Windows Server / Active Directory environments.

## 📁 Contents

### Linux / Bash (`bash/`)

| Script | Purpose |
|---|---|
| `server-health-check.sh` | One-command server overview: uptime, load, memory, disk usage, top CPU/RAM processes, failed systemd units, listening ports, and recent logins. |
| `backup-rotate.sh` | Creates compressed `.tar.gz` backups of target directories with timestamped filenames and automatic retention cleanup. |
| `user-audit.sh` | Audits local accounts, UID 0 accounts, sudo/wheel group members, users with empty passwords, and SSH authorized keys. |

### Windows Server / PowerShell (`powershell/`)

| Script | Purpose |
|---|---|
| `Get-ADHealth.ps1` | Checks domain controller services, FSMO role holders, AD replication (`repadmin`), and recent Directory Service event log errors. |
| `New-BulkADUsers.ps1` | Creates AD user accounts in bulk from a CSV file with random strong passwords, OU targeting, and `-WhatIf` dry-run support. |
| `Get-ServerSecurityAudit.ps1` | Reports local Administrators members, RDP settings, Windows Firewall profile states, and pending Windows updates. |

## 🚀 Usage

### Bash
```bash
chmod +x bash/*.sh

# Full health report (no root required, richer with sudo)
sudo ./bash/server-health-check.sh

# Backup /var/www and /etc with 7-day retention to /srv/backups
sudo ./bash/backup-rotate.sh -s "/var/www /etc" -d /srv/backups -k 7

# Local account & SSH key audit
sudo ./bash/user-audit.sh
```

### PowerShell
Run in an elevated PowerShell session (RSAT / ActiveDirectory module required for AD scripts):
```powershell
# Dry-run first — always recommended
.\powershell\New-BulkADUsers.ps1 -CsvPath .\users.csv -TargetOU "OU=Staff,DC=corp,DC=local" -WhatIf

# Real run
.\powershell\New-BulkADUsers.ps1 -CsvPath .\users.csv -TargetOU "OU=Staff,DC=corp,DC=local"

# AD health & security checks
.\powershell\Get-ADHealth.ps1
.\powershell\Get-ServerSecurityAudit.ps1
```

Example `users.csv` header:
```csv
FirstName,LastName,Username,Department
Ali,Mansouri,amansouri,IT
Sara,Benali,sbenali,Finance
```

## ⚠️ Notes
- Review scripts before running them in production, and test with `-WhatIf` or on a staging host first.
- MIT License — free to use and adapt.
