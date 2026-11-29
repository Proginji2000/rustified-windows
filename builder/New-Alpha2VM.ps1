# Alpha 2 private qualification VM. Does not enable Hyper-V or change host-wide settings.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
$name = 'RUSTIFIED-DEV-02'
$iso = "$root\output\Rustified-0.1-alpha2-20261129-121340-ffba8617.iso"
$sha = '4B630ABB63535BE831AB36654D40A96A79818E8E8F31F2036E665D11D86364A8'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or -not [Environment]::Is64BitProcess) { throw 'STOP: elevated 64-bit PowerShell required.' }
foreach ($p in @($root,"$root\vm","$root\output","$root\reports")) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory: $p" }
}
if (-not (Get-Module -ListAvailable -Name Hyper-V)) { throw 'STOP: Hyper-V PowerShell module absent. No changes made.' }
Import-Module Hyper-V -ErrorAction Stop
if ((Get-Service vmms -ErrorAction Stop).Status -ne 'Running') { throw 'STOP: Hyper-V management service not running. No changes made.' }
$null = Get-VMHost -ErrorAction Stop
if (Get-VM -Name $name -ErrorAction SilentlyContinue) { throw 'STOP: VM already exists; inspect it instead of recreating.' }
$vmRoot = "$root\vm\$name"
if (Test-Path -LiteralPath $vmRoot) { throw 'STOP: target VM directory already exists; do not overwrite.' }
if ((Get-PSDrive C).Free -lt 110GB) { throw 'STOP: 110 GiB free required.' }
if ((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory -lt (10GB / 1KB)) { throw 'STOP: less than 10 GiB physical memory currently available; close unused applications.' }
$f = Get-Item -LiteralPath $iso
if ($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -ne 8569769984) { throw 'STOP: unexpected ISO file.' }
if ((Get-FileHash -LiteralPath $iso -Algorithm SHA256).Hash -ne $sha) { throw 'STOP: ISO hash mismatch.' }
Write-Host 'PASS: Hyper-V and ISO preflight'
New-Item -ItemType Directory -Path $vmRoot | Out-Null
$vhd = Join-Path $vmRoot 'system.vhdx'
$vm = New-VM -Name $name -Generation 2 -MemoryStartupBytes 8GB -NewVHDPath $vhd -NewVHDSizeBytes 100GB -Path $vmRoot -ErrorAction Stop
Set-VM -Name $name -AutomaticStartAction Nothing -AutomaticStopAction ShutDown -AutomaticCheckpointsEnabled $false -SnapshotFileLocation $vmRoot -SmartPagingFilePath $vmRoot
Set-VMMemory -VMName $name -DynamicMemoryEnabled $false -StartupBytes 8GB
Set-VMProcessor -VMName $name -Count 4
Get-VMNetworkAdapter -VMName $name | Disconnect-VMNetworkAdapter
# No host drive, USB passthrough, network switch, or GPU passthrough.
Set-VMKeyProtector -VMName $name -NewLocalKeyProtector
Enable-VMTPM -VMName $name
$dvd = @(Get-VMDvdDrive -VMName $name)
if ($dvd.Count -eq 0) {
    Add-VMDvdDrive -VMName $name -Path $iso
} elseif ($dvd.Count -eq 1) {
    Set-VMDvdDrive -VMName $name -Path $iso
} else { throw 'STOP: multiple DVD drives; inspect VM.' }
$dvd = Get-VMDvdDrive -VMName $name
Set-VMFirmware -VMName $name -EnableSecureBoot On -SecureBootTemplate MicrosoftWindows -FirstBootDevice $dvd
$vm = Get-VM -Name $name
$security = Get-VMSecurity -VMName $name
$firmware = Get-VMFirmware -VMName $name
$disks = @(Get-VMHardDiskDrive -VMName $name)
$adapters = @(Get-VMNetworkAdapter -VMName $name)
if ($vm.Generation -ne 2 -or $vm.ProcessorCount -ne 4 -or $vm.MemoryStartup -ne 8GB -or -not $security.TpmEnabled -or [string]$firmware.SecureBoot -ne 'On' -or $disks.Count -ne 1 -or $disks[0].Path -ne $vhd -or @($adapters | Where-Object SwitchName).Count -ne 0 -or (Get-VMDvdDrive -VMName $name).Path -ne $iso) { throw 'STOP: VM configuration verification failed. VM left powered off for inspection.' }
$report = [ordered]@{Status='VM-CONFIG-VERIFIED';BootTest='NOT-RUN';VMQualification='NOT-RUN';Name=$name;VMId=[string]$vm.Id;Generation=$vm.Generation;CPU=$vm.ProcessorCount;RAMBytes=$vm.MemoryStartup;VHD=$vhd;ISO=$iso;ISOSHA256=$sha;TPM=$security.TpmEnabled;SecureBoot=[string]$firmware.SecureBoot;Network='Disconnected';VMRoot=$vmRoot}
$report | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Encoding UTF8
[pscustomobject]$report | Format-List | Out-Host
Write-Host '=== VM CREATED - POWERED OFF ==='
Write-Host 'Open basic VM console, click Start, press a key for DVD boot. Use the generated disposable RustLab account. Do not share its password.'
