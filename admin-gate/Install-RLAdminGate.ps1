# RUN BY AN ADMINISTRATOR (elevated PowerShell), once. Reversible: -Uninstall. Installs no software, grants no privilege to p21-exec
# other than creating files in one inbox folder. Review RL-AdminGate.ps1 before running.
param([switch]$Uninstall, [string]$Agent = "$env:COMPUTERNAME\p21-exec")
$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) { throw 'Run elevated.' }
$Prog = 'C:\ProgramData\RustifiedLabGate'; $Lab = 'C:\RustifiedLab'; $Task = 'RL-AdminGate'
if ($Uninstall) { Unregister-ScheduledTask -TaskName $Task -Confirm:$false -ErrorAction SilentlyContinue; Remove-Item -Recurse -Force $Prog -ErrorAction SilentlyContinue; 'uninstalled (gate folders under C:\RustifiedLab\gate kept)'; return }
$src = Join-Path $PSScriptRoot 'RL-AdminGate.ps1'
New-Item -ItemType Directory -Force $Prog, "$Lab\images", "$Lab\gate\inbox", "$Lab\gate\outbox", "$Lab\gate\work", "$Lab\logs" | Out-Null
# 1. Code + config in an admin-only directory (the lab root is writable by all authenticated users: never run code from there).
icacls $Prog /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' | Out-Null
Copy-Item $src "$Prog\RL-AdminGate.ps1" -Force
(@{ allowedOwner = $Agent } | ConvertTo-Json) | Set-Content "$Prog\config.json" -Encoding UTF8
# 2. gate folders: break inheritance (removes 'Authenticated Users: Modify'), then explicit minimal rights.
foreach ($d in 'inbox', 'outbox', 'work') { icacls "$Lab\gate\$d" /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' | Out-Null }
icacls "$Lab\gate" /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' "${Agent}:(RX)" | Out-Null
icacls "$Lab\gate\inbox"  /grant "${Agent}:(OI)(CI)(RX,WD,AD,DE)" | Out-Null   # create/rename/delete own request files
icacls "$Lab\gate\outbox" /grant "${Agent}:(OI)(CI)(RX)" | Out-Null            # read results only
# 3. Scheduled task as SYSTEM, one pass per minute, no window, 2 minute limit.
$act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Prog\RL-AdminGate.ps1`""
$trg = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
$set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $Task -Action $act -Trigger $trg -Settings $set -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
"installed: task $Task, code $Prog, inbox $Lab\gate\inbox. Verbs: vm-list vm-status vm-start vm-stop vm-checkpoint vm-restore dism-wiminfo dism-mount dism-unmount"
