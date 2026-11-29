# Alpha 2 private VM ISO: reuse verified Alpha 1 media, add unattended setup,
# signed MSVC runtime and optional hash-verified Rust candidates. No host installs.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$source="$root\output\Rustified-0.1-alpha1-20261129-102431-78323191.iso"
$sourceHash='C96A0627E7A8052CCC65F9EAC12AFEDFBA3BD9E67F9AE75E4BAED34451C097A2'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or -not [Environment]::Is64BitProcess) { throw 'STOP: elevated 64-bit Windows PowerShell required.' }
foreach ($p in @($root,"$root\output","$root\work","$root\scratch","$root\logs","$root\reports","$root\packages")) {
    $i=Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
if ((Get-PSDrive C).Free -lt 40GB) { throw 'STOP: 40 GiB free required.' }
function Assert-Hash($p,$expected) {
    $i=Get-Item -LiteralPath $p
    if ($i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $expected) { throw "STOP: input hash or path mismatch: $p" }
}
Assert-Hash $source $sourceHash
if ((Get-DiskImage -ImagePath $source).Attached) { throw 'STOP: source ISO mounted elsewhere.' }
$kit=Join-Path ([Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) 'Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64'
$oscdimg=Join-Path $kit 'Oscdimg\oscdimg.exe'
$sig=Get-AuthenticodeSignature -LiteralPath $oscdimg
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') { throw 'STOP: Oscdimg signature.' }
$id='alpha2-' + (Get-Date -Format yyyyMMdd-HHmmss) + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$work="$root\work\$id"
$media="$work\media"
$reports="$root\reports\$id"
$scratch="$root\scratch\$id"
$logs="$root\logs\$id"
foreach ($p in @($work,$media,$reports,$scratch,$logs)) { New-Item -ItemType Directory -Path $p | Out-Null }
$partial="$root\output\Rustified-0.1-$id.partial.iso"
$iso="$root\output\Rustified-0.1-$id.iso"
$oldTemp=$env:TEMP
$oldTmp=$env:TMP
$oldTls=[Net.ServicePointManager]::SecurityProtocol
$oldProgress=$ProgressPreference
$env:TEMP=$scratch
$env:TMP=$scratch
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$ProgressPreference='SilentlyContinue'
$sourceOwned=$false
$outputOwned=$false
function MediaRoot($disk) {
    $vol=@($disk | Get-Volume | Where-Object DriveLetter)
    if ($vol.Count -ne 1) { throw 'STOP: expected one mounted media volume.' }
    "$($vol[0].DriveLetter):\"
}
try {
    Write-Host '=== COPY VERIFIED ALPHA 1 ==='
    $disk=Mount-DiskImage -ImagePath $source -Access ReadOnly -PassThru
    $sourceOwned=$true
    $src=MediaRoot $disk
    $null=& "$env:SystemRoot\System32\robocopy.exe" $src $media /E /COPY:DAT /DCOPY:DA /R:1 /W:1 /XJ "/LOG:$logs\copy.log"
    if ($LASTEXITCODE -ge 8) { throw 'STOP: media copy failed.' }
    Dismount-DiskImage -ImagePath $source | Out-Null
    $sourceOwned=$false
    $payloadRelative='sources\$OEM$\$1\Rustified'
    $payload=Join-Path $media $payloadRelative
    Assert-Hash "$media\sources\install.wim" '707358572A525D75B5A425A67775C5E6EE3CC127EB341348803D1411604FECA9'
    $checks=@(
        @{Rel="$payloadRelative\rustyfiles\rustyfiles-win-Portable.zip";Hash='C25EED7E524719D7B69840493013797C33E316E5BC5EC128E190712401C6C65E'},
        @{Rel="$payloadRelative\oculante\oculante.exe";Hash='85BF65B56FAA3F353384A9CAFBCA83E969D73CF7D6D0E0C10E5CD85C0070A6D9'},
        @{Rel="$payloadRelative\alacritty\Alacritty-v0.17.0-portable.exe";Hash='5AD70DDC5C2A2BFE84084A2C4C73558E9360914F035A902D7A69277BE7249F1F'}
    )
    foreach ($c in $checks) { Assert-Hash (Join-Path $media $c.Rel) $c.Hash }
    Write-Host '=== MSVC RUNTIME ==='
    $dep=Join-Path $payload 'dependencies'
    New-Item -ItemType Directory -Path $dep | Out-Null
    $runtime="$dep\vc_redist.x64.exe"
    $reused=$false
    foreach ($d in @(Get-ChildItem "$root\packages" -Directory -Filter 'msvc-x64-*' | Sort-Object LastWriteTime -Descending)) {
        if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        try {
            $lock=Get-Content -LiteralPath "$($d.FullName)\dependency.lock.json" -Raw | ConvertFrom-Json
            $candidate=Join-Path $d.FullName 'vc_redist.x64.exe'
            if ($lock.SHA256 -notmatch '^[0-9A-Fa-f]{64}$') { continue }
            Assert-Hash $candidate $lock.SHA256
            $s=Get-AuthenticodeSignature -LiteralPath $candidate
            if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') { continue }
            Copy-Item -LiteralPath $candidate -Destination $runtime
            $reused=$true
            break
        } catch { continue }
    }
    if (-not $reused) {
        Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/vc14/vc_redist.x64.exe' -OutFile $runtime -TimeoutSec 300
    }
    $s=Get-AuthenticodeSignature -LiteralPath $runtime
    if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') { throw 'STOP: invalid runtime signature.' }
    $runtimeHash=(Get-FileHash -LiteralPath $runtime -Algorithm SHA256).Hash
    $runtimeLock=[ordered]@{Source='https://aka.ms/vc14/vc_redist.x64.exe';Version=(Get-Item -LiteralPath $runtime).VersionInfo.ProductVersion;SHA256=$runtimeHash;Signature='Valid';Reused=$reused}
    $runtimeLock | ConvertTo-Json | Set-Content -LiteralPath "$dep\dependency.lock.json" -Encoding UTF8
    $checks+=@{Rel="$payloadRelative\dependencies\vc_redist.x64.exe";Hash=$runtimeHash}
    Write-Host "PASS: MSVC $($runtimeLock.Version), reused=$reused"
    Write-Host '=== OPTIONAL RUST BATCH 02 ==='
    $spec=@(
        @{Id='krokiet';Repo='qarmin/czkawka';Tag='12.0.2';Pattern='^windows_krokiet_on_linux\.exe$'},
        @{Id='ripgrep';Repo='BurntSushi/ripgrep';Tag='15.2.0';Pattern='^ripgrep-15\.2\.0-x86_64-pc-windows-msvc\.zip$'},
        @{Id='fd';Repo='sharkdp/fd';Tag='v10.5.0';Pattern='^fd-v10\.5\.0-x86_64-pc-windows-msvc\.zip$'},
        @{Id='bat';Repo='sharkdp/bat';Tag='v0.26.1';Pattern='^bat-v0\.26\.1-x86_64-pc-windows-msvc\.zip$'},
        @{Id='uv';Repo='astral-sh/uv';Tag='';Pattern='^uv-x86_64-pc-windows-msvc\.zip$'},
        @{Id='ruff';Repo='astral-sh/ruff';Tag='';Pattern='^ruff-x86_64-pc-windows-msvc\.zip$'},
        @{Id='nushell';Repo='nushell/nushell';Tag='';Pattern='^nu-[0-9.]+-x86_64-pc-windows-msvc\.zip$'}
    )
    $extra=Join-Path $payload 'batch02'
    New-Item -ItemType Directory -Path $extra | Out-Null
    $headers=@{'User-Agent'='RustifiedLab';'Accept'='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'}
    $results=@()
    foreach ($c in $spec) {
        $r=[ordered]@{Id=$c.Id;Repository=$c.Repo;Tag=$c.Tag;Asset=$null;SHA256=$null;Status='BLOCKED';Error=$null}
        $tmp=Join-Path $scratch "$($c.Id).download"
        try {
            $api="https://api.github.com/repos/$($c.Repo)/releases/"
            if ($c.Tag) { $api+="tags/$($c.Tag)" } else { $api+='latest' }
            $release=Invoke-RestMethod -Uri $api -Headers $headers -TimeoutSec 30
            if ($release.draft -or $release.prerelease -or $release.tag_name -notmatch '^[A-Za-z0-9._-]+$' -or ($c.Tag -and $release.tag_name -cne $c.Tag)) { throw 'Unexpected release.' }
            $r.Tag=$release.tag_name
            $a=@($release.assets | Where-Object { $_.name -match $c.Pattern -and $_.state -eq 'uploaded' })
            if ($a.Count -ne 1) { throw "Expected one matching asset, found $($a.Count)." }
            $a=$a[0]
            $r.Asset=$a.name
            if ($a.name -notmatch '^[A-Za-z0-9._-]+$' -or $a.size -le 0 -or $a.size -gt 512MB -or $a.digest -notmatch '^sha256:[0-9A-Fa-f]{64}$') { throw 'Asset metadata or digest unavailable.' }
            $url="https://github.com/$($c.Repo)/releases/download/$($release.tag_name)/$($a.name)"
            if ($a.browser_download_url -ine $url) { throw 'Unexpected asset URL.' }
            $r.SHA256=$a.digest.Substring(7).ToUpperInvariant()
            $tmp=Join-Path $scratch ($c.Id + "-" + $a.name)
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp -TimeoutSec 300
            Assert-Hash $tmp $r.SHA256
            if ((Get-Item -LiteralPath $tmp).Length -ne [long]$a.size) { throw 'Asset length mismatch.' }
            if ($a.name.EndsWith('.exe')) {
                $signature=Get-AuthenticodeSignature -LiteralPath $tmp
                if ($signature.Status -notin @('Valid','NotSigned')) { throw "Unexpected signature status: $($signature.Status)" }
            }
            $folder=Join-Path $extra $c.Id
            New-Item -ItemType Directory -Path $folder | Out-Null
            Move-Item -LiteralPath $tmp -Destination (Join-Path $folder $a.name)
            $checks+=@{Rel="$payloadRelative\batch02\$($c.Id)\$($a.name)";Hash=$r.SHA256}
            $r.Status='HASH-VERIFIED-VM-ONLY'
            Write-Host "PASS: $($c.Id) $($r.Tag)"
        } catch {
            $r.Error=$_.Exception.Message
            Write-Warning "$($c.Id): $($r.Error)"
        }
        $results+=[pscustomobject]$r
    }
    $results | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$extra\packages.lock.json" -Encoding UTF8
    Copy-Item -LiteralPath "$extra\packages.lock.json" -Destination "$reports\packages.lock.json"
    # No third-party app is extracted or auto-executed. Only signed MSVC is installed.
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\unattend\Provision-Alpha2.ps1') -Destination "$payload\Provision-Alpha2.ps1"
    'Private disposable Hyper-V evaluation only. No physical deployment.' | Set-Content -LiteralPath "$payload\ALPHA2-VM-ONLY.txt" -Encoding ascii
    $checks+=@{Rel="$payloadRelative\Provision-Alpha2.ps1";Hash=(Get-FileHash -LiteralPath "$payload\Provision-Alpha2.ps1" -Algorithm SHA256).Hash}
    $checks+=@{Rel="$payloadRelative\dependencies\dependency.lock.json";Hash=(Get-FileHash -LiteralPath "$dep\dependency.lock.json" -Algorithm SHA256).Hash}
    $checks+=@{Rel="$payloadRelative\batch02\packages.lock.json";Hash=(Get-FileHash -LiteralPath "$extra\packages.lock.json" -Algorithm SHA256).Hash}
    Write-Host '=== GENERATE PRIVATE UNATTENDED ANSWER FILE ==='
    $answer="$media\Autounattend.xml"
    if (Test-Path -LiteralPath $answer) { throw 'STOP: unexpected existing answer file.' }
    $password='A9!' + [guid]::NewGuid().ToString('N')
    $xml=@'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
  <settings pass="specialize">
    <component name="Microsoft-Windows-Deployment" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add">
          <Order>1</Order>
          <Description>Rustified privacy and runtime</Description>
          <Path>cmd.exe /c powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "%SystemDrive%\Rustified\Provision-Alpha2.ps1" -Setup</Path>
          <WillReboot>Never</WillReboot>
        </RunSynchronousCommand>
      </RunSynchronous>
    </component>
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <TimeZone>Romance Standard Time</TimeZone>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <InputLocale>040c:0000040c</InputLocale>
      <SystemLocale>fr-FR</SystemLocale>
      <UILanguage>fr-FR</UILanguage>
      <UserLocale>fr-FR</UserLocale>
    </component>
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <OOBE>
        <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
        <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
      </OOBE>
      <UserAccounts>
        <LocalAccounts>
          <LocalAccount wcm:action="add">
            <Name>RustLab</Name>
            <DisplayName>RustLab</DisplayName>
            <Group>Administrators</Group>
            <Password><Value>__PASSWORD__</Value><PlainText>true</PlainText></Password>
          </LocalAccount>
        </LocalAccounts>
      </UserAccounts>
    </component>
  </settings>
</unattend>
'@
    $xml=$xml.Replace('__PASSWORD__',$password)
    $null=[xml]$xml
    [IO.File]::WriteAllText($answer,$xml,(New-Object System.Text.UTF8Encoding($false)))
    # The answer file contains a unique disposable test password. Never commit or share it.
    $checks+=@{Rel='Autounattend.xml';Hash=(Get-FileHash -LiteralPath $answer -Algorithm SHA256).Hash}
    foreach ($p in @('sources\install.wim','sources\boot.wim','boot\etfsboot.com','efi\microsoft\boot\efisys.bin','efi\boot\bootx64.efi','setup.exe')) {
        $checks+=@{Rel=$p;Hash=(Get-FileHash -LiteralPath (Join-Path $media $p) -Algorithm SHA256).Hash}
    }
    Write-Host '=== MASTER ALPHA 2 ISO ==='
    $boot='-bootdata:2#p0,e,b'+(Join-Path $media 'boot\etfsboot.com')+'#pEF,e,b'+(Join-Path $media 'efi\microsoft\boot\efisys.bin')
    & $oscdimg -m -o -u2 -udfver102 -h -lRUSTIFIED_A2 $boot $media $partial | Tee-Object -FilePath "$logs\oscdimg.log" | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $partial -PathType Leaf)) { throw 'STOP: ISO mastering failed.' }
    $disk=Mount-DiskImage -ImagePath $partial -Access ReadOnly -PassThru
    $outputOwned=$true
    $check=MediaRoot $disk
    foreach ($c in $checks) { Assert-Hash (Join-Path $check $c.Rel) $c.Hash }
    Dismount-DiskImage -ImagePath $partial | Out-Null
    $outputOwned=$false
    Move-Item -LiteralPath $partial -Destination $iso
    $ok=@($results | Where-Object Status -eq 'HASH-VERIFIED-VM-ONLY').Count
    $result=[ordered]@{Status='ISO-CONTENT-VERIFIED';BootTest='NOT-RUN';VMQualification='NOT-RUN';ISO=$iso;SHA256=(Get-FileHash -LiteralPath $iso -Algorithm SHA256).Hash;Bytes=(Get-Item -LiteralPath $iso).Length;MSVCVersion=$runtimeLock.Version;NewCandidates=$ok;RequestedCandidates=$spec.Count;TotalCandidates=($ok+3);Reports=$reports}
    $result | ConvertTo-Json | Set-Content -LiteralPath "$reports\result.json" -Encoding UTF8
    [pscustomobject]$result | Format-List | Out-Host
    $results | Select-Object Id,Tag,Status,Error | Format-Table -AutoSize | Out-Host
    Write-Host 'PRIVATE VM ONLY: local account RustLab'
    Write-Host 'The unique disposable password is in Autounattend.xml within the private staging media.'
    Write-Host 'Do not paste the password or XML into chat, GitHub, or reports.'
    Write-Host "Answer file: $answer"
    Write-Host '=== ALPHA 2 ISO COMPLETE ==='
} finally {
    try {
        if ($outputOwned) { Dismount-DiskImage -ImagePath $partial | Out-Null }
    } finally {
        try {
            if ($sourceOwned) { Dismount-DiskImage -ImagePath $source | Out-Null }
        } finally {
            $env:TEMP=$oldTemp
            $env:TMP=$oldTmp
            [Net.ServicePointManager]::SecurityProtocol=$oldTls
            $ProgressPreference=$oldProgress
        }
    }
}
