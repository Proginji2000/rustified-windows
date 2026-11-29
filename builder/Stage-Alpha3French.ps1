[CmdletBinding()]
param(
    [string]$ZipPath=(Join-Path $env:USERPROFILE 'Downloads\winrust-fr-candidate.zip'),
    [System.Management.Automation.PSCredential]$Credential
)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$commit='a81c41a34d8ede10e8219e676cf9cb60d71e071e'
$zipHash='E969C3C2AEA8763B0D9A31D07ABEB00D5AE8128E97CB2D350EC71F74B0280345'
$checkpoint='ALPHA3-PRE-FR'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$vm=Get-VM -Name $name
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected lab guest.' }
if (@(Get-VMSnapshot -VMName $name | Where-Object { $_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476' }).Count -ne 1) { throw 'STOP: original checkpoint missing.' }
foreach ($p in @($root,"$root\packages","$root\reports")) {
    $d=Get-Item -LiteralPath $p
    if (-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab path $p" }
}
if (-not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw 'STOP: download winrust-fr-candidate.zip first.' }
if ((Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash -ne $zipHash) { throw 'STOP: archive digest mismatch.' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive=[IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
    $names=@($archive.Entries | ForEach-Object FullName)
    if ($names.Count -ne 3 -or @(Compare-Object ($names | Sort-Object) (@('commit.txt','sha256.txt','WinRust-FR-candidate.exe') | Sort-Object)).Count -ne 0) { throw 'STOP: unexpected ZIP entries.' }
    $dir="$root\packages\winrust-fr-46273715720-$([guid]::NewGuid().ToString('N').Substring(0,8))"
    New-Item -ItemType Directory -Path $dir | Out-Null
    [IO.Compression.ZipFileExtensions]::ExtractToDirectory($archive,$dir)
} finally { $archive.Dispose() }
if ((Get-Content -LiteralPath "$dir\commit.txt" -Raw).Trim() -ne $commit) { throw 'STOP: build commit mismatch.' }
$file="$dir\WinRust-FR-candidate.exe"
$hash=(Get-Content -LiteralPath "$dir\sha256.txt" -Raw).Trim().ToUpperInvariant()
if ($hash -notmatch '^[A-F0-9]{64}$' -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $hash) { throw 'STOP: binary digest mismatch.' }
Write-Host "PASS: archive, commit and binary SHA256 verified. $hash"
if (-not $Credential) { $Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02' }
if (-not $Credential) { throw 'STOP: credential required.' }
$s=New-PSSession -VMName $name -Credential $Credential
try {
    Invoke-Command -Session $s -ScriptBlock {
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: wrong guest.' }
        if ((Get-Item -LiteralPath 'C:\Rustified').Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: guest path is a reparse point.' }
        if (Test-Path -LiteralPath 'C:\Rustified\WinRust-FR-candidate.exe') { throw 'STOP: existing staged installer.' }
        foreach ($n in @('topbar','rust-explorer','rs-shell')) {
            if (-not (Get-Process -Name $n -ErrorAction SilentlyContinue | Where-Object SessionId -gt 0)) { throw "STOP: expected interactive shell component $n." }
        }
        $mp=Get-MpComputerStatus
        if (-not $mp.AntivirusEnabled -or -not $mp.RealTimeProtectionEnabled) { throw 'STOP: Defender not active.' }
    }
} finally { Remove-PSSession $s }
if (@(Get-VMSnapshot -VMName $name | Where-Object Name -eq $checkpoint).Count -ne 0) { throw 'STOP: pre-FR checkpoint already exists; inspect before retry.' }
if ((Get-PSDrive -Name C).Free -lt 20GB) { throw 'STOP: insufficient host disk headroom.' }
Set-VM -Name $name -CheckpointType Standard
Checkpoint-VM -Name $name -SnapshotName $checkpoint
$snap=@()
for ($i=0;$i -lt 20;$i++) {
    $snap=@(Get-VMSnapshot -VMName $name | Where-Object Name -eq $checkpoint)
    if ($snap.Count -eq 1) { break }
    Start-Sleep -Seconds 1
}
if ($snap.Count -ne 1) { throw 'STOP: new recovery checkpoint not verified.' }
[pscustomobject]@{VM=$name;Checkpoint=$checkpoint;CheckpointId=[string]$snap[0].Id;Commit=$commit;ArchiveSHA256=$zipHash;BinarySHA256=$hash;Scope='VM only';Install='NOT EXECUTED'} | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha3-pre-fr.json" -Encoding UTF8
$s=New-PSSession -VMName $name -Credential $Credential
try {
    Copy-Item -ToSession $s -LiteralPath $file -Destination 'C:\Rustified\WinRust-FR-candidate.exe'
    Invoke-Command -Session $s -ArgumentList $hash -ScriptBlock {
        param($expected)
        if ((Get-FileHash -LiteralPath 'C:\Rustified\WinRust-FR-candidate.exe' -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: transfer digest mismatch.' }
    }
    Write-Host "PASS: checkpoint $checkpoint verified; installer staged, NOT executed."
    Write-Host 'Guest installer: C:\Rustified\WinRust-FR-candidate.exe'
} finally { Remove-PSSession $s }
