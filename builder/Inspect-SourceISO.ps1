# Read-only ISO inventory. Run from elevated Windows PowerShell 5.1.
[CmdletBinding()]
param([string]$Root = 'C:\RustifiedLab')
$ErrorActionPreference = 'Stop'
$Root = (Get-Item -LiteralPath $Root).FullName
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'STOP: run in elevated Windows PowerShell.'
}
foreach ($dir in @('source','scratch','logs','reports')) {
    $item = Get-Item -LiteralPath (Join-Path $Root $dir)
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "STOP: invalid lab directory: $dir"
    }
}
if ((Get-Item -LiteralPath $Root).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'STOP: lab root is a reparse point.'
}
$iso = Get-Item -LiteralPath (Join-Path $Root 'source\Windows11_Client_x64_fr-fr_26300_9457.iso')
if ($iso.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: ISO is a reparse point.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$scratch = Join-Path $Root "scratch\inventory-$stamp"
$report = Join-Path $Root "reports\iso-inventory-$stamp.txt"
$log = Join-Path $Root "logs\dism-inventory-$stamp.log"
New-Item -ItemType Directory -Path $scratch | Out-Null
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$env:TEMP = $scratch
$env:TMP = $scratch
$mountedHere = $false
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $dism = Join-Path $env:SystemRoot 'System32\dism.exe'
    @("=== HOST ===", ($os | Select-Object Caption, Version, BuildNumber, OSArchitecture | Format-List | Out-String), "DISM file version: $((Get-Item $dism).VersionInfo.FileVersion)", "=== SOURCE ===", $iso.Name, "Bytes: $($iso.Length)") | Tee-Object -FilePath $report
    if ((Get-DiskImage -ImagePath $iso.FullName).Attached) {
        throw 'STOP: source ISO is already mounted. Dismount it manually before retrying.'
    }
    $disk = Mount-DiskImage -ImagePath $iso.FullName -Access ReadOnly -PassThru
    $mountedHere = $true
    $vols = @($disk | Get-Volume | Where-Object DriveLetter)
    if ($vols.Count -ne 1) { throw 'STOP: expected exactly one mounted ISO volume.' }
    $media = "$($vols[0].DriveLetter):\"
    $sources = Join-Path $media 'sources'
    $images = @(Get-ChildItem -LiteralPath $sources -File | Where-Object { $_.Name -in @('install.wim','install.esd') })
    if ($images.Count -ne 1) { throw 'STOP: expected exactly one install.wim or install.esd.' }
    $image = $images[0]
    @("=== INSTALL IMAGE ===", $image.Name, "Bytes: $($image.Length)") | Tee-Object -FilePath $report -Append
    & $dism /English /Get-WimInfo "/WimFile:$($image.FullName)" "/ScratchDir:$scratch" "/LogPath:$log" | Tee-Object -FilePath $report -Append
    if ($LASTEXITCODE -ne 0) { throw "STOP: DISM returned $LASTEXITCODE." }
    '=== BOOT MEDIA ===' | Tee-Object -FilePath $report -Append
    foreach ($p in @('sources\boot.wim','boot\etfsboot.com','efi\microsoft\boot\efisys.bin','efi\boot\bootx64.efi','setup.exe')) {
        "$p : $(Test-Path -LiteralPath (Join-Path $media $p) -PathType Leaf)" | Tee-Object -FilePath $report -Append
    }
    "Report: $report"
} finally {
    try {
        if ($mountedHere) { Dismount-DiskImage -ImagePath $iso.FullName | Out-Null }
    } finally {
        $env:TEMP = $oldTemp
        $env:TMP = $oldTmp
    }
}
'=== INVENTORY COMPLETE ==='
