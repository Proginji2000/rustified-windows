# Read-only host inventory; writes only a local report under RustifiedLab.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
foreach ($p in @($root,"$root\reports")) {
    $d=Get-Item -LiteralPath $p
    if (-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
$notes=New-Object 'System.Collections.Generic.List[string]'
function Collect([string]$section,[scriptblock]$query) {
    try { & $query }
    catch { $notes.Add("$section : $($_.Exception.GetType().Name)") }
}
$os=@(Collect 'OS' {
    Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber,OSArchitecture
})
$board=@(Collect 'Motherboard' {
    Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer,Product,Version
})
$bios=@(Collect 'BIOS' {
    Get-CimInstance Win32_BIOS | Select-Object Manufacturer,SMBIOSBIOSVersion,ReleaseDate
})
$cpu=@(Collect 'CPU' {
    Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors
})
$gpu=@(Collect 'GPU' {
    Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,VideoProcessor
})
$ram=@(Collect 'RAM' {
    Get-CimInstance Win32_PhysicalMemory | Select-Object Manufacturer,PartNumber,Capacity,Speed,ConfiguredClockSpeed
})
$disks=@(Collect 'Storage' {
    Get-CimInstance Win32_DiskDrive | Select-Object Model,InterfaceType,Size,FirmwareRevision
})
$apps=@(Collect 'Registered desktop apps' {
    $keys=@(
        @{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*';Scope='Machine-x64'},
        @{Path='HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*';Scope='Machine-x86'},
        @{Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*';Scope='Current-user'},
        @{Path='HKCU:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*';Scope='Current-user-x86'}
    )
    foreach ($k in $keys) {
        $base=$k.Path.Substring(0,$k.Path.Length-2)
        if (Test-Path -LiteralPath $base) {
            Get-ItemProperty -Path $k.Path | Where-Object DisplayName | ForEach-Object {
                [pscustomobject]@{
                    Name=[string]$_.DisplayName
                    Version=[string]$_.DisplayVersion
                    Publisher=[string]$_.Publisher
                    Scope=$k.Scope
                    SystemComponent=($_.SystemComponent -eq 1)
                }
            }
        }
    }
} | Sort-Object Name,Version,Scope -Unique)
$appx=@(Collect 'Current user Appx' {
    Get-AppxPackage | Select-Object Name,Version,Architecture,PublisherId,IsFramework,IsResourcePackage,NonRemovable
} | Sort-Object Name)
$drivers=@(Collect 'PnP signed-driver inventory' {
    Get-CimInstance Win32_PnPSignedDriver | ForEach-Object {
        $d=$_
        # Standard hardware matching IDs only, never device-instance paths or serials.
        $ids=@($d.HardWareID | Where-Object { $_ -match '^(PCI\\VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}|USB\\VID_[0-9A-F]{4}&PID_[0-9A-F]{4}|HDAUDIO\\FUNC_[0-9A-F]{2}&VEN_[0-9A-F]{4})' -and $_ -notmatch '\\.*\\' })
        [pscustomobject]@{
            Name=$d.DeviceName
            Class=$d.DeviceClass
            Manufacturer=$d.Manufacturer
            Provider=$d.DriverProviderName
            Version=$d.DriverVersion
            Date=$d.DriverDate
            Inf=$d.InfName
            Signed=$d.IsSigned
            HardwareIds=$ids
        }
    }
} | Sort-Object Class,Name,Inf)
$processes=@(Collect 'Running processes' {
    Get-Process | Group-Object ProcessName | ForEach-Object {
        [pscustomobject]@{Name=$_.Name;Count=$_.Count}
    }
} | Sort-Object Name)
$services=@(Collect 'Running or automatic services' {
    Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -or $_.StartMode -eq 'Auto' } |
        Select-Object Name,DisplayName,State,StartMode
} | Sort-Object Name)
$startup=@(Collect 'Startup entry names' {
    Get-CimInstance Win32_StartupCommand | Select-Object Name
} | Sort-Object Name -Unique)
$report=[ordered]@{
    Schema=1
    Scope='Read-only local host inventory; current user desktop and Appx; registered devices'
    CapturedUtc=[DateTime]::UtcNow.ToString('o')
    OS=$os;Motherboard=$board;BIOS=$bios;CPU=$cpu;GPU=$gpu;MemoryModules=$ram;Storage=$disks
    DesktopApps=$apps;Appx=$appx;PnPDrivers=$drivers;RunningProcesses=$processes;Services=$services;StartupNames=$startup
    CollectionWarnings=@($notes.ToArray())
    Limitations=@('Portable applications and launcher-managed games may be absent. No driver-store export. No other-user Appx inventory. No network queries, secrets, command lines, uninstall strings, user-profile paths, serial numbers or device instance IDs intentionally collected. Application and device names may still reveal private information; review before sharing.')
}
$out=Join-Path "$root\reports" ("host-inventory-"+(Get-Date -Format yyyyMMdd-HHmmss)+"-"+[guid]::NewGuid().ToString('N').Substring(0,8)+".json")
$report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $out -Encoding UTF8
Write-Host "REPORT: $out"
Write-Host "Desktop apps: $($apps.Count); Appx: $($appx.Count); PnP drivers: $($drivers.Count)"
Write-Host "Processes: $($processes.Count); services: $($services.Count); startup names: $($startup.Count)"
if ($notes.Count -gt 0 -or $os.Count -ne 1 -or $apps.Count -eq 0 -or $drivers.Count -eq 0) {
    Write-Warning 'PARTIAL: review collection warnings and missing sections in report.'
} else {
    Write-Host 'PASS: local inventory written; no software or driver installation performed.'
}
