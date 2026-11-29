# Targeted Alpha 2 batch verification and pre-shell recovery checkpoint.
[CmdletBinding()]
param([System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$vm=Get-VM -Name $name
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected Alpha 2 VM.' }
$manifest=Get-Content -LiteralPath "$root\reports\alpha2-20261129-121340-ffba8617\packages.lock.json" -Raw | ConvertFrom-Json
$expected=@('krokiet','ripgrep','fd','bat','uv','ruff','nushell')
if (@($manifest).Count -ne 7 -or @(Compare-Object ($expected | Sort-Object) ($manifest.Id | Sort-Object)).Count -ne 0) { throw 'STOP: unexpected host manifest.' }
foreach ($p in $manifest) {
    if ($p.Status -ne 'HASH-VERIFIED-VM-ONLY' -or $p.Asset -notmatch '^[A-Za-z0-9._-]+$' -or $p.Asset -in @('.','..') -or $p.SHA256 -notmatch '^[0-9A-Fa-f]{64}$') { throw 'STOP: invalid host manifest entry.' }
}
if (-not $Credential) { $Credential=Get-Credential -UserName '.\RustLab' -Message 'Local credentials of the disconnected Alpha 2 VM' }
if (-not $Credential) { throw 'STOP: credentials required.' }
$results=Invoke-Command -VMName $name -Credential $Credential -ArgumentList (,$manifest) -ScriptBlock {
    param($entries)
    $ErrorActionPreference='Stop'
    $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: unexpected guest.' }
    foreach ($p in $entries) {
        $file="C:\Rustified\batch02\$($p.Id)\$($p.Asset)"
        $actual=if (Test-Path -LiteralPath $file -PathType Leaf) { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash } else { '' }
        [pscustomobject]@{Id=$p.Id;Tag=$p.Tag;Status=$(if ($actual -and $actual -eq $p.SHA256){'PASS'}else{'FAIL'});SHA256=$actual}
    }
}
$results | Select-Object Id,Tag,Status,SHA256 | Format-Table -AutoSize | Out-Host
$results | Select-Object Id,Tag,Status,SHA256 | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath "$root\reports\alpha2-batch02-audit.json" -Encoding UTF8
if (@($results).Count -ne 7 -or @($results | Where-Object Status -ne 'PASS').Count -ne 0 -or @(Compare-Object ($expected | Sort-Object) ($results.Id | Sort-Object)).Count -ne 0) { throw 'PARTIAL: package integrity not verified; no checkpoint created.' }
Write-Host 'PASS: 7/7 additional payload hashes match the host build manifest.'
$checkpoint='ALPHA2-PRE-SHELL'
if (Get-VMSnapshot -VMName $name -Name $checkpoint -ErrorAction SilentlyContinue) { throw 'STOP: named checkpoint already exists; inspect before replacing.' }
if ((Get-PSDrive C).Free -lt 20GB) { throw 'STOP: less than 20 GiB free; checkpoint not created.' }
if ([string](Get-VM -Name $name).Id -ne $config.VMId -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: VM identity or isolation changed.' }
Set-VM -Name $name -CheckpointType Standard
Checkpoint-VM -Name $name -SnapshotName $checkpoint
$snapshot=Get-VMSnapshot -VMName $name -Name $checkpoint
$snapshot | Select-Object Name,Id,CreationTime,SnapshotType | Format-List | Out-Host
$snapshot | Select-Object Name,Id,CreationTime,SnapshotType | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha2-pre-shell-checkpoint.json" -Encoding UTF8
Write-Host 'PASS: recovery checkpoint created. No shell changes made.'
