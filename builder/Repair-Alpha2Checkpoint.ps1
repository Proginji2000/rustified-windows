# Recover the pre-shell checkpoint without repeating guest audits.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$label='ALPHA2-PRE-SHELL'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$audit=Get-Content -LiteralPath "$root\reports\alpha2-batch02-audit.json" -Raw | ConvertFrom-Json
$expected=@('krokiet','ripgrep','fd','bat','uv','ruff','nushell')
if (@($audit).Count -ne 7 -or @($audit | Where-Object Status -ne 'PASS').Count -ne 0 -or @(Compare-Object ($expected | Sort-Object) ($audit.Id | Sort-Object)).Count -ne 0) { throw 'STOP: prior batch audit not complete.' }
function Get-Target {
    $v=Get-VM -Name $name
    if ([string]$v.Id -ne $config.VMId -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: VM identity or isolation mismatch.' }
    $v
}
function Get-Checkpoints {
    @(Get-Target | Get-VMSnapshot -ErrorAction Stop)
}
$vm=Get-Target
$wasRunning=$vm.State -eq 'Running'
$since=(Get-Date).AddMinutes(-15)
try {
    Write-Host '=== CHECKPOINT INVENTORY ==='
    $all=@(Get-Checkpoints)
    $all | Select-Object Name,Id,CreationTime,SnapshotType | Format-Table -AutoSize | Out-Host
    $snap=@($all | Where-Object Name -eq $label)
    if ($snap.Count -gt 1) { throw 'STOP: duplicate checkpoint names; inspect without deleting.' }
    if ($snap.Count -eq 0) {
        if ((Get-PSDrive C).Free -lt 20GB) { throw 'STOP: less than 20 GiB free.' }
        if ($wasRunning) {
            Write-Host '=== NORMAL GUEST SHUTDOWN ==='
            Stop-VM -Name $name -ErrorAction Stop
        }
        $vm=Get-Target
        if ($vm.State -ne 'Off') { throw 'STOP: guest not powered off; no forced shutdown.' }
        $snap=@(Get-Checkpoints | Where-Object Name -eq $label)
        if ($snap.Count -eq 0) {
            Write-Host '=== CREATE OFFLINE CHECKPOINT ==='
            Set-VM -Name $name -CheckpointType Standard -ErrorAction Stop
            $created=Checkpoint-VM -Name $name -SnapshotName $label -Passthru -ErrorAction Stop
            $created | Select-Object Name,Id,CreationTime,SnapshotType | Format-List | Out-Host
            for ($i=0; $i -lt 15; $i++) {
                $snap=@(Get-Checkpoints | Where-Object Name -eq $label)
                if ($snap.Count -gt 0) { break }
                Start-Sleep -Seconds 2
            }
        }
    }
    if ($snap.Count -ne 1 -or -not $snap[0].Id -or [string]$snap[0].SnapshotType -ne 'Standard') { throw 'STOP: standard checkpoint not verified; no shell changes.' }
    $snap[0] | Select-Object Name,Id,CreationTime,SnapshotType | Format-List | Out-Host
    $snap[0] | Select-Object Name,Id,CreationTime,SnapshotType | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha2-pre-shell-checkpoint.json" -Encoding UTF8
    Write-Host 'PASS: recovery checkpoint verified.'
    if ($wasRunning -and (Get-Target).State -eq 'Off') {
        Start-VM -Name $name -ErrorAction Stop
    }
    Get-Target | Select-Object Name,State | Format-Table -AutoSize | Out-Host
} catch {
    Write-Warning $_.Exception.Message
    Write-Host '=== HYPER-V EVENTS (RECENT ERRORS) ==='
    $events=foreach ($log in @('Microsoft-Windows-Hyper-V-VMMS/Admin','Microsoft-Windows-Hyper-V-Worker/Admin')) {
        Get-WinEvent -FilterHashtable @{LogName=$log;StartTime=$since;Level=@(2,3)} -ErrorAction SilentlyContinue |
            Where-Object { $_.Message -match [regex]::Escape($name) -or $_.Message -match [regex]::Escape([string]$config.VMId) } |
            Select-Object -First 5 TimeCreated,Id,Message
    }
    $events | Format-List | Out-Host
    $events | Format-List | Out-String -Width 240 | Set-Content -LiteralPath "$root\reports\alpha2-checkpoint-errors.txt" -Encoding UTF8
    throw
}
