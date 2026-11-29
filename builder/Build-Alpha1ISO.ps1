# Build private experimental Alpha 1 ISO. No app execution, no online servicing.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or -not [Environment]::Is64BitProcess) { throw 'STOP: elevated 64-bit PowerShell required.' }
$cleanDir = "$root\work\clean-20261129-100124-6a0315d5"
$batch = "$root\packages\rust-batch01-20261129-102039-162cca3d"
foreach ($p in @($root,"$root\source","$root\work","$root\packages","$root\scratch","$root\reports","$root\logs","$root\output",$cleanDir,$batch,"$batch\rustyfiles","$batch\oculante","$batch\alacritty")) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
if ((Get-Volume -DriveLetter C).FileSystem -ne 'NTFS' -or (Get-PSDrive C).Free -lt 60GB) { throw 'STOP: NTFS and 60 GiB free required.' }
$iso = "$root\source\Windows11_Client_x64_fr-fr_26300_9457.iso"
$clean = "$cleanDir\install.wim"
$sourceHash = 'AA515279F02FB2B425EFF341F0A1F158D61288C72CCA5F9D87B79B5A23F7F918'
$cleanHash = 'D1E4A8422FA2A9F7931D777CC266F6C834E7F988DA59FF61CA561A88C6211103'
$spec = @(
    @{Id='rustyfiles';Version='1.0.0';File='rustyfiles\rustyfiles-win-Portable.zip';Hash='C25EED7E524719D7B69840493013797C33E316E5BC5EC128E190712401C6C65E'},
    @{Id='oculante';Version='0.9.6';File='oculante\oculante.exe';Hash='85BF65B56FAA3F353384A9CAFBCA83E969D73CF7D6D0E0C10E5CD85C0070A6D9'},
    @{Id='alacritty';Version='0.17.0';File='alacritty\Alacritty-v0.17.0-portable.exe';Hash='5AD70DDC5C2A2BFE84084A2C4C73558E9360914F035A902D7A69277BE7249F1F'}
)
function Assert-Hash {
    param([string]$Path,[string]$Expected)
    $f = Get-Item -LiteralPath $Path
    if ($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid file $Path" }
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) { throw "STOP: hash mismatch $Path" }
    Write-Host "PASS: $Path"
}
Write-Host '=== INPUT INTEGRITY ==='
Assert-Hash $iso $sourceHash
Assert-Hash $clean $cleanHash
foreach ($s in $spec) { Assert-Hash (Join-Path $batch $s.File) $s.Hash }
$kit = Join-Path ([Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) 'Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64'
$dism = Join-Path $kit 'DISM\dism.exe'
$oscdimg = Join-Path $kit 'Oscdimg\oscdimg.exe'
foreach ($t in @($dism,$oscdimg)) {
    $sig = Get-AuthenticodeSignature -LiteralPath $t
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft') { throw "STOP: Microsoft tool signature check failed: $t" }
}
if ((Get-Item -LiteralPath $dism).VersionInfo.FileVersion -notmatch '10\.0\.26100\.9457') { throw 'STOP: DISM differs from previously verified ADK version.' }
if ((Get-DiskImage -ImagePath $iso).Attached) { throw 'STOP: source ISO already attached.' }
$id = 'alpha1-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$work = "$root\work\$id"
$media = "$work\media"
$scratch = "$root\scratch\$id"
$reports = "$root\reports\$id"
$logs = "$root\logs\$id"
foreach ($p in @($work,$media,$scratch,$reports,$logs)) { New-Item -ItemType Directory -Path $p | Out-Null }
$partial = "$root\output\Rustified-0.1-$id.partial.iso"
$output = "$root\output\Rustified-0.1-$id.iso"
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$env:TEMP = $scratch
$env:TMP = $scratch
$sourceOwned = $false
$outputOwned = $false
function Invoke-LabDism {
    param([string]$Name,[string[]]$Arguments)
    Write-Host "=== $Name ==="
    $lines = @(& $dism /English "/ScratchDir:$scratch" "/LogPath:$logs\$Name.log" @Arguments)
    $rc = $LASTEXITCODE
    $lines | Out-File -LiteralPath "$reports\$Name.txt" -Encoding utf8
    if ($rc -ne 0) { $lines | Out-Host; throw "STOP: DISM $Name returned $rc." }
    return $lines
}
function Get-MediaRoot {
    param($Disk)
    $volumes = @($Disk | Get-Volume | Where-Object DriveLetter)
    if ($volumes.Count -ne 1) { throw 'STOP: expected one mounted media volume.' }
    return "$($volumes[0].DriveLetter):\"
}
try {
    Write-Host '=== COPY MICROSOFT INSTALLATION MEDIA ==='
    $disk = Mount-DiskImage -ImagePath $iso -Access ReadOnly -PassThru
    $sourceOwned = $true
    $src = Get-MediaRoot $disk
    $null = & "$env:SystemRoot\System32\robocopy.exe" $src $media /E /COPY:DAT /DCOPY:DA /R:1 /W:1 /XJ /XF install.wim "/LOG:$logs\media-copy.log"
    $rc = $LASTEXITCODE
    if ($rc -ge 8) { throw "STOP: robocopy returned $rc." }
    Dismount-DiskImage -ImagePath $iso | Out-Null
    $sourceOwned = $false
    $wim = Join-Path $media 'sources\install.wim'
    if (Test-Path -LiteralPath $wim) { throw 'STOP: destination WIM must be absent before export.' }
    foreach ($p in @('sources\boot.wim','boot\etfsboot.com','efi\microsoft\boot\efisys.bin','efi\boot\bootx64.efi','setup.exe')) {
        if (-not (Test-Path -LiteralPath (Join-Path $media $p) -PathType Leaf)) { throw "STOP: missing $p" }
    }
    $null = Invoke-LabDism 'compact-export' @('/Export-Image',"/SourceImageFile:$clean",'/SourceIndex:1',"/DestinationImageFile:$wim",'/Compress:max','/CheckIntegrity')
    $detail = Invoke-LabDism 'edition' @('/Get-WimInfo',"/WimFile:$wim",'/Index:1')
    if (($detail -join [Environment]::NewLine) -notmatch '(?m)^\s*Edition\s*:\s*ProfessionalWorkstation\s*$') { throw 'STOP: edition mismatch.' }
    $wimHash = (Get-FileHash -LiteralPath $wim -Algorithm SHA256).Hash
    $oemRelative = 'sources\$OEM$\$1\Rustified'
    $payload = Join-Path $media $oemRelative
    if (Test-Path -LiteralPath $payload) { throw 'STOP: payload directory already exists.' }
    New-Item -ItemType Directory -Path $payload | Out-Null
    foreach ($s in $spec) {
        $to = Join-Path $payload $s.File
        New-Item -ItemType Directory -Path (Split-Path -Parent $to) | Out-Null
        Copy-Item -LiteralPath (Join-Path $batch $s.File) -Destination $to
        Assert-Hash $to $s.Hash
    }
    $manifest = [ordered]@{Version='0.1-alpha1';Scope='PRIVATE VM ONLY';RuntimeQualification='NOT-RUN';Packages=$spec;CleanSHA256=$cleanHash;MediaWimSHA256=$wimHash}
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath "$payload\manifest.json" -Encoding UTF8
    @(
        'RUSTIFIED WINDOWS 0.1 ALPHA 1 - PRIVATE VM ONLY',
        'No application is installed or launched automatically.',
        'Windows Setup is expected to copy this directory to the Windows system drive.',
        'If absent, inspect the installation ISO sources OEM payload in the guest.',
        'Before using any application: verify manifest hashes, review license and dependencies.',
        'Extract rustyfiles only inside the disposable VM, not on the host.',
        'Oculante and Alacritty are unsigned. Do not disable Defender or SmartScreen.',
        'Keep the Microsoft shell and original Windows applications for fallback.',
        'No personal accounts or credentials in this experimental VM.'
    ) | Set-Content -LiteralPath "$payload\README-VM.txt" -Encoding UTF8
    Write-Host '=== BUILD BOOTABLE ISO ==='
    $boot = '-bootdata:2#p0,e,b' + (Join-Path $media 'boot\etfsboot.com') + '#pEF,e,b' + (Join-Path $media 'efi\microsoft\boot\efisys.bin')
    & $oscdimg -m -o -u2 -udfver102 -h -lRUSTIFIED_A1 $boot $media $partial | Tee-Object -FilePath "$logs\oscdimg.log" | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $partial -PathType Leaf)) { throw 'STOP: ISO mastering failed.' }
    Write-Host '=== VERIFY OUTPUT MEDIA ==='
    $disk = Mount-DiskImage -ImagePath $partial -Access ReadOnly -PassThru
    $outputOwned = $true
    $check = Get-MediaRoot $disk
    Assert-Hash (Join-Path $check 'sources\install.wim') $wimHash
    foreach ($s in $spec) { Assert-Hash (Join-Path (Join-Path $check $oemRelative) $s.File) $s.Hash }
    foreach ($p in @('sources\boot.wim','boot\etfsboot.com','efi\microsoft\boot\efisys.bin','efi\boot\bootx64.efi','setup.exe')) {
        Assert-Hash (Join-Path $check $p) (Get-FileHash -LiteralPath (Join-Path $media $p) -Algorithm SHA256).Hash
    }
    Dismount-DiskImage -ImagePath $partial | Out-Null
    $outputOwned = $false
    Move-Item -LiteralPath $partial -Destination $output
    $result = [ordered]@{Status='ISO-CONTENT-VERIFIED';BootTest='NOT-RUN';VMQualification='NOT-RUN';ISO=$output;SHA256=(Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash;Bytes=(Get-Item -LiteralPath $output).Length;MediaWimSHA256=$wimHash;Packages=3;Reports=$reports}
    $result | ConvertTo-Json | Set-Content -LiteralPath "$reports\result.json" -Encoding UTF8
    [pscustomobject]$result | Format-List | Out-Host
} finally {
    try {
        if ($outputOwned) { Dismount-DiskImage -ImagePath $partial | Out-Null }
    } finally {
        try {
            if ($sourceOwned) { Dismount-DiskImage -ImagePath $iso | Out-Null }
        } finally {
            $env:TEMP = $oldTemp
            $env:TMP = $oldTmp
        }
    }
}
Write-Host '=== RUSTIFIED ALPHA 1 ISO COMPLETE ==='
