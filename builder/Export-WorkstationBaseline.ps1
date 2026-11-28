# Export and inventory the recorded Workstation source image. No online servicing.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$Root = 'C:\RustifiedLab'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or -not [Environment]::Is64BitProcess) {
    throw 'STOP: elevated 64-bit Windows PowerShell required.'
}
foreach ($p in @($Root,'C:\RustifiedLab\source','C:\RustifiedLab\work','C:\RustifiedLab\mount','C:\RustifiedLab\scratch','C:\RustifiedLab\reports','C:\RustifiedLab\logs')) {
    $item = Get-Item -LiteralPath $p
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory: $p" }
}
if ((Get-PSDrive C).Free -lt 80GB) { throw 'STOP: 80 GiB free required.' }
$iso = Get-Item -LiteralPath (Join-Path $Root 'source\Windows11_Client_x64_fr-fr_26300_9457.iso')
if ($iso.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: ISO is a reparse point.' }
if ($iso.Length -ne 9062821888) { throw 'STOP: unexpected ISO size.' }
$expected = 'AA515279F02FB2B425EFF341F0A1F158D61288C72CCA5F9D87B79B5A23F7F918'
if ((Get-FileHash -LiteralPath $iso.FullName -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: source ISO differs from recorded hash.' }
if ((Get-DiskImage -ImagePath $iso.FullName).Attached) { throw 'STOP: ISO already attached.' }
$id = 'baseline-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$work = Join-Path $Root "work\$id"
$mount = Join-Path $Root "mount\$id"
$scratch = Join-Path $Root "scratch\$id"
$report = Join-Path $Root "reports\$id"
$logs = Join-Path $Root "logs\$id"
foreach ($p in @($work,$mount,$scratch,$report,$logs)) { New-Item -ItemType Directory -Path $p | Out-Null }
$wim = Join-Path $work 'install.wim'
$dism = Join-Path $env:SystemRoot 'System32\dism.exe'
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$env:TEMP = $scratch
$env:TMP = $scratch
$isoOwned = $false
$wimOwned = $false
$failed = New-Object 'System.Collections.Generic.List[string]'

function Invoke-LabDism {
    param([string]$Name,[string[]]$Arguments,[switch]$Quiet)
    $out = Join-Path $report "$Name.txt"
    $log = Join-Path $logs "$Name.log"
    Write-Host "=== $Name ==="
    $lines = @(& $dism /English "/ScratchDir:$scratch" "/LogPath:$log" @Arguments)
    $rc = $LASTEXITCODE
    $lines | Out-File -LiteralPath $out -Encoding utf8
    if (-not $Quiet -or $rc -ne 0) { $lines | Out-Host }
    if ($rc -ne 0) { throw "STOP: DISM $Name returned $rc. See $out and $log" }
    Write-Host "PASS: $Name"
    return $lines
}
try {
    $disk = Mount-DiskImage -ImagePath $iso.FullName -Access ReadOnly -PassThru
    $isoOwned = $true
    $vols = @($disk | Get-Volume | Where-Object DriveLetter)
    if ($vols.Count -ne 1) { throw 'STOP: expected one ISO volume.' }
    $src = Join-Path "$($vols[0].DriveLetter):\" 'sources\install.wim'
    if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { throw 'STOP: source WIM missing.' }
    $detail = Invoke-LabDism 'source-index10' @('/Get-WimInfo',"/WimFile:$src",'/Index:10')
    if (($detail -join [Environment]::NewLine) -notmatch '(?m)^\s*Edition\s*:\s*ProfessionalWorkstation\s*$') {
        throw 'STOP: source index 10 is not ProfessionalWorkstation.'
    }
    $null = Invoke-LabDism 'export' @('/Export-Image',"/SourceImageFile:$src",'/SourceIndex:10',"/DestinationImageFile:$wim",'/Compress:max','/CheckIntegrity') -Quiet
    Dismount-DiskImage -ImagePath $iso.FullName | Out-Null
    $isoOwned = $false
    $list = Invoke-LabDism 'exported-indexes' @('/Get-WimInfo',"/WimFile:$wim")
    $indexes = [regex]::Matches(($list -join [Environment]::NewLine),'(?m)^\s*Index\s*:\s*(\d+)\s*$')
    if ($indexes.Count -ne 1 -or $indexes[0].Groups[1].Value -ne '1') { throw 'STOP: expected single exported index 1.' }
    $detail = Invoke-LabDism 'exported-index1' @('/Get-WimInfo',"/WimFile:$wim",'/Index:1')
    if (($detail -join [Environment]::NewLine) -notmatch '(?m)^\s*Edition\s*:\s*ProfessionalWorkstation\s*$') { throw 'STOP: exported edition mismatch.' }
    $hash = (Get-FileHash -LiteralPath $wim -Algorithm SHA256).Hash
    $meta = [ordered]@{
        SourceISO = $iso.Name
        SourceSHA256 = $expected
        SourceIndex = 10
        ExportedIndex = 1
        Edition = 'ProfessionalWorkstation'
        WIM = $wim
        SHA256 = $hash
        Bytes = (Get-Item -LiteralPath $wim).Length
        HostEdition = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID
        DISM = (Get-Item -LiteralPath $dism).VersionInfo.FileVersion
    }
    $meta | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $report 'baseline.json') -Encoding utf8
    [pscustomobject]$meta | Format-List | Out-Host
    $null = Invoke-LabDism 'mount-readonly' @('/Mount-Image',"/ImageFile:$wim",'/Index:1',"/MountDir:$mount",'/ReadOnly','/CheckIntegrity') -Quiet
    $wimOwned = $true
    foreach ($q in @(
        @{Name='appx';Command='/Get-ProvisionedAppxPackages'},
        @{Name='features';Command='/Get-Features'},
        @{Name='capabilities';Command='/Get-Capabilities'},
        @{Name='packages';Command='/Get-Packages'},
        @{Name='drivers';Command='/Get-Drivers';Extra='/All'},
        @{Name='intl';Command='/Get-Intl'},
        @{Name='edition';Command='/Get-CurrentEdition'}
    )) {
        try {
            $argsForQuery = @("/Image:$mount",$q.Command)
            if ($q.Extra) { $argsForQuery += $q.Extra }
            $null = Invoke-LabDism $q.Name $argsForQuery -Quiet
        } catch {
            $failed.Add($q.Name)
            Write-Warning $_.Exception.Message
        }
    }
} finally {
    try {
        if ($wimOwned) {
            $null = Invoke-LabDism 'unmount-discard' @('/Unmount-Image',"/MountDir:$mount",'/Discard') -Quiet
        }
    } finally {
        try {
            if ($isoOwned) { Dismount-DiskImage -ImagePath $iso.FullName | Out-Null }
        } finally {
            $env:TEMP = $oldTemp
            $env:TMP = $oldTmp
        }
    }
}
Write-Host "WIM: $wim"
Write-Host "Reports: $report"
Write-Host "Logs: $logs"
if ($failed.Count -gt 0) { throw "PARTIAL: inventory queries failed: $($failed -join ', '). Do not rerun export; keep reports." }
Write-Host '=== PROVISIONED APPLICATIONS ==='
Get-Content -LiteralPath (Join-Path $report 'appx.txt') | Where-Object { $_ -match '^\s*DisplayName\s*:' }
Write-Host '=== BASELINE EXPORT AND INVENTORY COMPLETE ==='
