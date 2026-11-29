# Alpha 3: stage the pinned WinRust installer in the isolated guest and capture baseline.
[CmdletBinding()]
param([ValidateSet('Stage','After')][string]$Mode='Stage',[System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$vm=Get-VM -Name $name
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected Alpha 2 guest.' }
$snap=@(Get-VMSnapshot -VMName $name | Where-Object { $_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476' })
if ($snap.Count -ne 1) { throw 'STOP: recovery checkpoint not found.' }
foreach ($p in @($root,"$root\packages","$root\reports")) {
    $i=Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
$baseline="$root\reports\alpha3-shell-before.json"
if ($Mode -eq 'Stage' -and (Test-Path -LiteralPath $baseline)) { throw 'STOP: baseline already recorded. Do not overwrite it.' }
if ($Mode -eq 'After' -and -not (Test-Path -LiteralPath $baseline)) { throw 'STOP: baseline absent.' }
if (-not $Credential) { $Credential=Get-Credential -UserName '.\RustLab' -Message 'Disconnected RUSTIFIED-DEV-02 credentials' }
if (-not $Credential) { throw 'STOP: credentials required.' }
$session=New-PSSession -VMName $name -Credential $Credential
try {
    Invoke-Command -Session $session -ScriptBlock {
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: unexpected guest.' }
        if ((Get-Item -LiteralPath 'C:\Rustified').Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: guest path reparse point.' }
    }
    $state=Invoke-Command -Session $session -ScriptBlock {
        $ErrorActionPreference='Stop'
        $samples=for($i=0;$i -lt 3;$i++) {
            $os=Get-CimInstance Win32_OperatingSystem
            $m=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
            $cpu=Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'"
            $procs=@(Get-Process)
            [pscustomobject]@{
                UsedMiB=[math]::Round(($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/1024,1)
                CommittedMiB=[math]::Round($m.CommittedBytes/1MB,1)
                AvailableMiB=$m.AvailableMBytes
                CPUPercent=$cpu.PercentProcessorTime
                ProcessCount=$procs.Count
            }
            if ($i -lt 2) { Start-Sleep -Seconds 5 }
        }
        $mp=Get-MpComputerStatus
        [pscustomobject]@{
            Time=(Get-Date).ToString('o')
            Samples=@($samples)
            Processes=@(Get-Process | Select-Object ProcessName,Id,SessionId,@{N='PrivateMiB';E={[math]::Round($_.PrivateMemorySize64/1MB,2)}},@{N='WorkingSetMiB';E={[math]::Round($_.WorkingSet64/1MB,2)}})
            Services=@(Get-CimInstance Win32_Service | Select-Object Name,StartMode,State)
            Tasks=@(Get-ScheduledTask | Select-Object TaskPath,TaskName,State)
            ShellDetails=@(Get-CimInstance Win32_Process | Where-Object Name -match '^(explorer|rust-explorer|topbar|rs-shell|reshell|OneDrive|FileCoAuth|msedge|msedgewebview2|WidgetBoard|Widgets|CrossDeviceResume)\.exe(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon').Shell
            UserShell=(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction SilentlyContinue).Shell
            DefenderAV=$mp.AntivirusEnabled
            DefenderRealtime=$mp.RealTimeProtectionEnabled
            DefenderExclusions=(Get-MpPreference | Select-Object ExclusionPath,ExclusionProcess,ExclusionExtension)
            Firewall=@(Get-NetFirewallProfile | Select-Object Name,Enabled)
            DeviceGuard=(Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select-Object VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning)
        }
    }
    if ($Mode -eq 'Stage') {
        if (@($state.Processes | Where-Object ProcessName -eq 'explorer').Count -eq 0) { throw 'STOP: baseline Explorer is not running.' }
        $tag='v0.6.0'
        $headers=@{'User-Agent'='RustifiedLab';'Accept'='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'}
        $release=Invoke-RestMethod -Uri "https://api.github.com/repos/Lemxy/WinRust/releases/tags/$tag" -Headers $headers -TimeoutSec 30
        $assets=@($release.assets | Where-Object { $_.name -ceq 'WinRust.exe' -and $_.state -eq 'uploaded' })
        if ($release.tag_name -cne $tag -or $release.draft -or $release.prerelease -or $assets.Count -ne 1) { throw 'STOP: pinned release unavailable.' }
        $a=$assets[0]
        $url="https://github.com/Lemxy/WinRust/releases/download/$tag/WinRust.exe"
        if ($a.browser_download_url -cne $url -or $a.digest -notmatch '^sha256:[0-9A-Fa-f]{64}$' -or $a.size -le 0 -or $a.size -gt 128MB) { throw 'STOP: unexpected asset metadata or missing SHA256.' }
        $dir="$root\packages\winrust-$tag-$([guid]::NewGuid().ToString('N').Substring(0,8))"
        New-Item -ItemType Directory -Path $dir | Out-Null
        $file="$dir\WinRust.exe"
        Invoke-WebRequest -Uri $url -UseBasicParsing -OutFile $file -TimeoutSec 180
        $hash=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
        if ($hash -ne $a.digest.Substring(7) -or (Get-Item -LiteralPath $file).Length -ne $a.size) { throw 'STOP: release digest mismatch.' }
        $sig=Get-AuthenticodeSignature -LiteralPath $file
        if ($sig.Status -notin @('Valid','NotSigned')) { throw "STOP: unexpected signature status $($sig.Status)." }
        $lock=[ordered]@{Repository='Lemxy/WinRust';Tag=$tag;URL=$url;SHA256=$hash;Signature=[string]$sig.Status;Scope='ISOLATED VM ONLY';SourceAudit='NOT-RUN'}
        $lock | ConvertTo-Json | Set-Content -LiteralPath "$dir\release.lock.json" -Encoding UTF8
        Invoke-Command -Session $session -ScriptBlock {
            $ErrorActionPreference='Stop'
            if (Test-Path -LiteralPath 'C:\Rustified\WinRust') { throw 'STOP: guest WinRust directory already exists.' }
            New-Item -ItemType Directory -Path 'C:\Rustified\WinRust' | Out-Null
        }
        Copy-Item -ToSession $session -LiteralPath $file -Destination 'C:\Rustified\WinRust\WinRust.exe'
        Invoke-Command -Session $session -ArgumentList $hash -ScriptBlock {
            param($expected)
            if ((Get-FileHash -LiteralPath 'C:\Rustified\WinRust\WinRust.exe' -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: guest transfer digest mismatch.' }
        }
        $state | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $baseline -Encoding UTF8
        [pscustomobject]$lock | Format-List | Out-Host
        $state.Samples | Format-Table -AutoSize | Out-Host
        Write-Host 'PASS: baseline recorded; installer transferred, NOT executed.'
        Write-Host 'Guest installer: C:\Rustified\WinRust\WinRust.exe'
    } else {
        $path="$root\reports\alpha3-shell-after-$(Get-Date -Format yyyyMMdd-HHmmss).json"
        $state | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $path -Encoding UTF8
        $before=Get-Content -LiteralPath $baseline -Raw | ConvertFrom-Json
        foreach ($entry in @(@{Label='Before';State=$before},@{Label='After';State=$state})) {
            $s=$entry.State
            [pscustomobject]@{
                Phase=$entry.Label
                UsedMiB=($s.Samples.UsedMiB | Measure-Object -Average).Average
                CommittedMiB=($s.Samples.CommittedMiB | Measure-Object -Average).Average
                ExplorerCount=@($s.Processes | Where-Object ProcessName -eq 'explorer').Count
                DefenderAV=$s.DefenderAV
                DefenderRealtime=$s.DefenderRealtime
            }
        }
        Write-Host '=== SHELL PROCESSES ==='
        $state.Processes | Where-Object ProcessName -match '^(explorer|rust-explorer|topbar|rs-shell|reshell|rs|rs-launcher|rtaskmgr-win32|SearchHost|SearchIndexer|StartMenuExperienceHost)$' | Format-Table -AutoSize | Out-Host
        Write-Host '=== EFFECTIVE SHELL AND FOLDER VERBS ==='
        $state | Select-Object WinlogonShell,UserShell,FolderOpenCommand,DirectoryOpenCommand | Format-List | Out-Host
        $state.ShellDetails | Format-List | Out-Host
        Write-Host '=== RELEVANT AUTOSTART ENTRIES ==='
        $state.StartupCommands | Where-Object { $_.Command -match 'explorer|onedrive|edge|widget|crossdevice|winrust|topbar|rs-shell' } | Format-List | Out-Host
        Write-Host '=== SERVICE STARTUP CHANGES ==='
        Compare-Object -ReferenceObject $before.Services -DifferenceObject $state.Services -Property Name,StartMode | Format-Table -AutoSize | Out-Host
        Write-Host '=== SECURITY / UPDATE TASK ==='
        $state.Firewall | Format-Table -AutoSize | Out-Host
        $state.DeviceGuard | Format-List | Out-Host
        $state.DefenderExclusions | Format-List | Out-Host
        $state.Tasks | Where-Object TaskName -match 'WinRust' | Format-Table -AutoSize | Out-Host
        Write-Host "Report: $path"
    }
} finally { Remove-PSSession $session }
 | ForEach-Object {
                $p=$_
                $parent=Get-CimInstance Win32_Process -Filter "ProcessId=$($p.ParentProcessId)" -ErrorAction SilentlyContinue
                [pscustomobject]@{Name=$p.Name;PID=$p.ProcessId;ParentPID=$p.ParentProcessId;ParentName=$parent.Name;Session=$p.SessionId;Path=$p.ExecutablePath;CommandLine=$p.CommandLine;CreationDate=$p.CreationDate}
            })
            FolderOpenCommand=(Get-ItemProperty 'Registry::HKEY_CLASSES_ROOT\Folder\shell\open\command' -ErrorAction SilentlyContinue).'(default)'
            DirectoryOpenCommand=(Get-ItemProperty 'Registry::HKEY_CLASSES_ROOT\Directory\shell\open\command' -ErrorAction SilentlyContinue).'(default)'
            StartupCommands=@(Get-CimInstance Win32_StartupCommand | Select-Object Name,Command,Location)
            WinlogonShell=(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon').Shell
            UserShell=(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction SilentlyContinue).Shell
            DefenderAV=$mp.AntivirusEnabled
            DefenderRealtime=$mp.RealTimeProtectionEnabled
            DefenderExclusions=(Get-MpPreference | Select-Object ExclusionPath,ExclusionProcess,ExclusionExtension)
            Firewall=@(Get-NetFirewallProfile | Select-Object Name,Enabled)
            DeviceGuard=(Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select-Object VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning)
        }
    }
    if ($Mode -eq 'Stage') {
        if (@($state.Processes | Where-Object ProcessName -eq 'explorer').Count -eq 0) { throw 'STOP: baseline Explorer is not running.' }
        $tag='v0.6.0'
        $headers=@{'User-Agent'='RustifiedLab';'Accept'='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'}
        $release=Invoke-RestMethod -Uri "https://api.github.com/repos/Lemxy/WinRust/releases/tags/$tag" -Headers $headers -TimeoutSec 30
        $assets=@($release.assets | Where-Object { $_.name -ceq 'WinRust.exe' -and $_.state -eq 'uploaded' })
        if ($release.tag_name -cne $tag -or $release.draft -or $release.prerelease -or $assets.Count -ne 1) { throw 'STOP: pinned release unavailable.' }
        $a=$assets[0]
        $url="https://github.com/Lemxy/WinRust/releases/download/$tag/WinRust.exe"
        if ($a.browser_download_url -cne $url -or $a.digest -notmatch '^sha256:[0-9A-Fa-f]{64}$' -or $a.size -le 0 -or $a.size -gt 128MB) { throw 'STOP: unexpected asset metadata or missing SHA256.' }
        $dir="$root\packages\winrust-$tag-$([guid]::NewGuid().ToString('N').Substring(0,8))"
        New-Item -ItemType Directory -Path $dir | Out-Null
        $file="$dir\WinRust.exe"
        Invoke-WebRequest -Uri $url -UseBasicParsing -OutFile $file -TimeoutSec 180
        $hash=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
        if ($hash -ne $a.digest.Substring(7) -or (Get-Item -LiteralPath $file).Length -ne $a.size) { throw 'STOP: release digest mismatch.' }
        $sig=Get-AuthenticodeSignature -LiteralPath $file
        if ($sig.Status -notin @('Valid','NotSigned')) { throw "STOP: unexpected signature status $($sig.Status)." }
        $lock=[ordered]@{Repository='Lemxy/WinRust';Tag=$tag;URL=$url;SHA256=$hash;Signature=[string]$sig.Status;Scope='ISOLATED VM ONLY';SourceAudit='NOT-RUN'}
        $lock | ConvertTo-Json | Set-Content -LiteralPath "$dir\release.lock.json" -Encoding UTF8
        Invoke-Command -Session $session -ScriptBlock {
            $ErrorActionPreference='Stop'
            if (Test-Path -LiteralPath 'C:\Rustified\WinRust') { throw 'STOP: guest WinRust directory already exists.' }
            New-Item -ItemType Directory -Path 'C:\Rustified\WinRust' | Out-Null
        }
        Copy-Item -ToSession $session -LiteralPath $file -Destination 'C:\Rustified\WinRust\WinRust.exe'
        Invoke-Command -Session $session -ArgumentList $hash -ScriptBlock {
            param($expected)
            if ((Get-FileHash -LiteralPath 'C:\Rustified\WinRust\WinRust.exe' -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: guest transfer digest mismatch.' }
        }
        $state | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $baseline -Encoding UTF8
        [pscustomobject]$lock | Format-List | Out-Host
        $state.Samples | Format-Table -AutoSize | Out-Host
        Write-Host 'PASS: baseline recorded; installer transferred, NOT executed.'
        Write-Host 'Guest installer: C:\Rustified\WinRust\WinRust.exe'
    } else {
        $path="$root\reports\alpha3-shell-after-$(Get-Date -Format yyyyMMdd-HHmmss).json"
        $state | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $path -Encoding UTF8
        $before=Get-Content -LiteralPath $baseline -Raw | ConvertFrom-Json
        foreach ($entry in @(@{Label='Before';State=$before},@{Label='After';State=$state})) {
            $s=$entry.State
            [pscustomobject]@{
                Phase=$entry.Label
                UsedMiB=($s.Samples.UsedMiB | Measure-Object -Average).Average
                CommittedMiB=($s.Samples.CommittedMiB | Measure-Object -Average).Average
                ExplorerCount=@($s.Processes | Where-Object ProcessName -eq 'explorer').Count
                DefenderAV=$s.DefenderAV
                DefenderRealtime=$s.DefenderRealtime
            }
        }
        Write-Host '=== SHELL PROCESSES ==='
        $state.Processes | Where-Object ProcessName -match '^(explorer|rust-explorer|topbar|rs-shell|reshell|rs|rs-launcher|rtaskmgr-win32|SearchHost|SearchIndexer|StartMenuExperienceHost)$' | Format-Table -AutoSize | Out-Host
        Write-Host '=== SERVICE STARTUP CHANGES ==='
        Compare-Object -ReferenceObject $before.Services -DifferenceObject $state.Services -Property Name,StartMode | Format-Table -AutoSize | Out-Host
        Write-Host '=== SECURITY / UPDATE TASK ==='
        $state.Firewall | Format-Table -AutoSize | Out-Host
        $state.DeviceGuard | Format-List | Out-Host
        $state.DefenderExclusions | Format-List | Out-Host
        $state.Tasks | Where-Object TaskName -match 'WinRust' | Format-Table -AutoSize | Out-Host
        Write-Host "Report: $path"
    }
} finally { Remove-PSSession $session }
