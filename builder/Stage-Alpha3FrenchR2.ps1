[CmdletBinding()]
param(
    [string]$ZipPath,
    [System.Management.Automation.PSCredential]$Credential
)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$commit='88c12a570eeb296bab4084c2fd8336f1ab90a650'
$zipHash='125D8C125D26E8845B781224D72FC8F76E7B0600E01D99B87722BC2C4CEA948D'
$checkpoint='ALPHA3-PRE-FR-R2'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$vm=Get-VM -Name $name
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected lab guest.' }
if (@(Get-VMSnapshot -VMName $name | Where-Object { $_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476' }).Count -ne 1) { throw 'STOP: original checkpoint missing.' }
foreach ($p in @($root,"$root\packages","$root\reports")) {
    $d=Get-Item -LiteralPath $p
    if (-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab path $p" }
}
if (-not $ZipPath) {
    $downloads=Join-Path $env:USERPROFILE 'Downloads'
    $match=Get-ChildItem -LiteralPath $downloads -File -Filter 'winrust-fr-candidate*.zip' |
        Sort-Object LastWriteTime -Descending |
        Where-Object { $_.Length -eq 4767232 -and (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -eq $zipHash } |
        Select-Object -First 1
    if (-not $match) { throw 'STOP: qualified revision 2 archive not found in Downloads.' }
    $ZipPath=$match.FullName
}
if (-not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw 'STOP: download revision 2 first.' }
if ((Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash -ne $zipHash) { throw 'STOP: archive digest mismatch.' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive=[IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
    $names=@($archive.Entries | ForEach-Object FullName)
    if ($names.Count -ne 3 -or @(Compare-Object ($names | Sort-Object) (@('commit.txt','sha256.txt','WinRust-FR-candidate.exe') | Sort-Object)).Count -ne 0) { throw 'STOP: unexpected ZIP entries.' }
    $dir="$root\packages\winrust-fr-46276330258-$([guid]::NewGuid().ToString('N').Substring(0,8))"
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
        if (Test-Path -LiteralPath 'C:\Rustified\WinRust-FR-R2.exe') { throw 'STOP: existing staged installer.' }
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
[pscustomobject]@{VM=$name;Checkpoint=$checkpoint;CheckpointId=[string]$snap[0].Id;Commit=$commit;ArchiveSHA256=$zipHash;BinarySHA256=$hash;Scope='VM only';Install='NOT EXECUTED'} | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha3-pre-fr-r2.json" -Encoding UTF8
$s=New-PSSession -VMName $name -Credential $Credential
try {
    Copy-Item -ToSession $s -LiteralPath $file -Destination 'C:\Rustified\WinRust-FR-R2.exe'
    Invoke-Command -Session $s -ArgumentList $hash -ScriptBlock {
        param($expected)
        if ((Get-FileHash -LiteralPath 'C:\Rustified\WinRust-FR-R2.exe' -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: transfer digest mismatch.' }
    }
    Write-Host "PASS: checkpoint $checkpoint verified; installer staged, NOT executed."
    Write-Host 'Guest installer: C:\Rustified\WinRust-FR-R2.exe'
} finally { Remove-PSSession $s }
