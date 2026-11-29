# Alpha 3: reversible background cleanup, isolated guest only.
[CmdletBinding()]
param([ValidateSet('Apply','Verify')][string]$Mode='Apply',[System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$vm=Get-VM -Name $name
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected isolated Alpha 2 guest.' }
$snapshot=@(Get-VMSnapshot -VMName $name | Where-Object { $_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476' })
if ($snapshot.Count -ne 1) { throw 'STOP: recovery checkpoint absent.' }
if (-not $Credential) { $Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02' }
if (-not $Credential) { throw 'STOP: credentials required.' }
$session=New-PSSession -VMName $name -Credential $Credential
try {
    $result=Invoke-Command -Session $session -ArgumentList $Mode -ScriptBlock {
        param($mode)
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
        if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or $identity.Name -notmatch '\\RustLab$' -or -not (Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: unexpected guest or user.' }
        $principal=New-Object Security.Principal.WindowsPrincipal($identity)
        if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'STOP: guest administrator required.' }
        $exe='C:\Program Files\rust-explorer\rust-explorer.exe'
        if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'STOP: native file manager missing.' }
        $policies=@(
            @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge';Name='StartupBoostEnabled';Value=0},
            @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge';Name='BackgroundModeEnabled';Value=0},
            @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive';Name='DisableFileSyncNGSC';Value=1},
            @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Dsh';Name='AllowNewsAndInterests';Value=0},
            @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System';Name='EnableCdp';Value=0}
        )
        $run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
        $runKeys=@()
        if (Test-Path -LiteralPath $run) {
            $rk=Get-Item -LiteralPath $run
            foreach ($n in $rk.GetValueNames()) {
                $v=$rk.GetValue($n,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                if (($n -eq 'OneDrive' -and $v -match '(?i)\\Microsoft\\OneDrive\\OneDrive\.exe"?\s+/background') -or ($n -like 'MicrosoftEdgeAutoLaunch_*' -and $v -match '(?i)\\Microsoft\\Edge\\Application\\msedge\.exe"?\s+--no-startup-window')) {
                    $runKeys+=@{Path=$run;Name=$n}
                }
            }
        }
        $task=Get-ScheduledTask -TaskPath '\' -TaskName 'WinRust-update' -ErrorAction SilentlyContinue
        if ($task -and (@($task.Actions).Count -ne 1 -or $task.Actions[0].Execute.Trim('"') -ine 'C:\Program Files\WinRust\WinRust.exe' -or $task.Actions[0].Arguments -ne 'autoupdate')) { throw 'STOP: updater action differs from observed task.' }
        $backup='C:\Rustified\alpha3-background-rollback.json'
        if ($mode -eq 'Apply') {
            if (Test-Path -LiteralPath $backup) { throw 'STOP: rollback record already exists; run Verify instead.' }
            $old=foreach ($p in @($policies)+@($runKeys)) {
                $exists=$false
                $value=$null
                $kind=$null
                if (Test-Path -LiteralPath $p.Path) {
                    $k=Get-Item -LiteralPath $p.Path
                    $exists=$k.GetValueNames() -contains $p.Name
                    if ($exists) {
                        $value=$k.GetValue($p.Name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                        $kind=[string]$k.GetValueKind($p.Name)
                    }
                }
                [pscustomobject]@{Path=$p.Path;Name=$p.Name;Exists=$exists;Value=$value;Kind=$kind}
            }
            [pscustomobject]@{Registry=@($old);UpdateTaskPresent=[bool]$task;UpdateTaskEnabled=($task -and $task.State -ne 'Disabled')} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $backup -Encoding UTF8
            foreach ($p in $policies) {
                if (-not (Test-Path -LiteralPath $p.Path)) { New-Item -Path $p.Path -Force | Out-Null }
                New-ItemProperty -LiteralPath $p.Path -Name $p.Name -PropertyType DWord -Value $p.Value -Force | Out-Null
            }
            foreach ($p in $runKeys) { Remove-ItemProperty -LiteralPath $p.Path -Name $p.Name -ErrorAction Stop }
            if ($task -and $task.State -ne 'Disabled') { Disable-ScheduledTask -TaskPath '\' -TaskName 'WinRust-update' | Out-Null }
        }
        $checks=foreach ($p in $policies) {
            $v=Get-ItemPropertyValue -LiteralPath $p.Path -Name $p.Name -ErrorAction SilentlyContinue
            [pscustomobject]@{Name=$p.Name;Expected=$p.Value;Actual=$v;Pass=($null -ne $v -and $v -eq $p.Value)}
        }
        $mp=Get-MpComputerStatus
        $task=Get-ScheduledTask -TaskPath '\' -TaskName 'WinRust-update' -ErrorAction SilentlyContinue
        $mem=Get-CimInstance Win32_OperatingSystem
        [pscustomobject]@{
            Mode=$mode
            Policies=@($checks)
            RemainingRunEntries=@((Get-Item -LiteralPath $run -ErrorAction SilentlyContinue).GetValueNames() | Where-Object {$_ -eq 'OneDrive' -or $_ -like 'MicrosoftEdgeAutoLaunch_*'})
            UpdaterState=if ($task) {[string]$task.State}else{'Absent'}
            Processes=@(Get-Process | Where-Object ProcessName -match '^(explorer|rust-explorer|rs-shell|topbar|reshell|OneDrive|FileCoAuth|msedge|msedgewebview2|WidgetBoard|Widgets|CrossDeviceResume)$' | Select-Object ProcessName,Id,SessionId,@{N='PrivateMiB';E={[math]::Round($_.PrivateMemorySize64/1MB,1)}})
            UsedMiB=[math]::Round(($mem.TotalVisibleMemorySize-$mem.FreePhysicalMemory)/1024,1)
            DefenderAV=$mp.AntivirusEnabled
            DefenderRealtime=$mp.RealTimeProtectionEnabled
            Firewall=@(Get-NetFirewallProfile | Select-Object Name,Enabled)
            RecoveryRecord=Test-Path -LiteralPath $backup
        }
    }
    $result.Policies | Format-Table -AutoSize | Out-Host
    $result.Processes | Format-Table -AutoSize | Out-Host
    $result | Select-Object Mode,RemainingRunEntries,UpdaterState,UsedMiB,DefenderAV,DefenderRealtime,RecoveryRecord | Format-List | Out-Host
    $result.Firewall | Format-Table -AutoSize | Out-Host
    $result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$root\reports\alpha3-background-$Mode-$(Get-Date -Format yyyyMMdd-HHmmss).json" -Encoding UTF8
    if (@($result.Policies | Where-Object { -not $_.Pass }).Count -gt 0 -or -not $result.DefenderAV -or -not $result.DefenderRealtime -or @($result.Firewall | Where-Object { -not $_.Enabled }).Count -gt 0) { throw 'PARTIAL: policy or security verification failed.' }
    if ($Mode -eq 'Apply') { Write-Host 'PASS: configured; restart guest normally and verify effective state. No shell startup changes.' }
    else { Write-Host 'PASS: configured policies and basic security verified; assess remaining processes above.' }
} finally { Remove-PSSession $session }
