# Alpha 1: stage signed MSVC runtime on host, install in the isolated guest only.
# Alpha 2 must bundle the verified version for offline provisioning.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
$name = 'RUSTIFIED-DEV-01'
$vm = Get-VM -Name $name
if ([string]$vm.Id -ne 'dfef189d-0a12-4196-b70e-104c2cda041a' -or $vm.State -ne 'Running') {
    throw 'STOP: expected running Alpha 1 VM.'
}
if (@(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) {
    throw 'STOP: guest network must remain disconnected.'
}
foreach ($p in @($root,"$root\packages","$root\reports","$root\scratch")) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "STOP: invalid lab directory $p"
    }
}
$id = 'msvc-x64-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$dir = Join-Path "$root\packages" $id
$scratch = Join-Path "$root\scratch" $id
New-Item -ItemType Directory -Path $dir,$scratch | Out-Null
$file = Join-Path $dir 'vc_redist.x64.exe'
$url = 'https://aka.ms/vc14/vc_redist.x64.exe'
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$oldTls = [Net.ServicePointManager]::SecurityProtocol
$session = $null
try {
    $env:TEMP = $scratch
    $env:TMP = $scratch
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Host '=== DOWNLOAD MICROSOFT RUNTIME ==='
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $file -TimeoutSec 300
    $sig = Get-AuthenticodeSignature -LiteralPath $file
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') {
        throw 'STOP: Microsoft signature verification failed.'
    }
    $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    $meta = [ordered]@{Source=$url;Version=(Get-Item -LiteralPath $file).VersionInfo.ProductVersion;SHA256=$hash;Signature=[string]$sig.Status;Signer=$sig.SignerCertificate.Subject;File=$file}
    $meta | ConvertTo-Json | Set-Content -LiteralPath "$dir\dependency.lock.json" -Encoding UTF8
    [pscustomobject]$meta | Format-List | Out-Host
    $credential = Get-Credential -Message 'Local administrator account of RUSTIFIED-DEV-01 only'
    $session = New-PSSession -VMName $name -Credential $credential
    Invoke-Command -Session $session -ScriptBlock {
        $ErrorActionPreference = 'Stop'
        $p = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if ($p.EditionID -ne 'ProfessionalWorkstation' -or $p.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\manifest.json')) {
            throw 'STOP: unexpected guest.'
        }
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            throw 'STOP: guest administrator required.'
        }
        New-Item -ItemType Directory -Path 'C:\Rustified\dependencies' -Force | Out-Null
    }
    Copy-Item -LiteralPath $file -Destination 'C:\Rustified\dependencies\vc_redist.x64.exe' -ToSession $session
    Write-Host '=== INSTALL IN GUEST ONLY ==='
    $result = Invoke-Command -Session $session -ArgumentList $hash -ScriptBlock {
        param($expected)
        $ErrorActionPreference = 'Stop'
        $exe = 'C:\Rustified\dependencies\vc_redist.x64.exe'
        if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: transfer hash mismatch.' }
        $proc = Start-Process -FilePath $exe -ArgumentList '/install /quiet /norestart /log C:\Rustified\dependencies\vc-redist-install.log' -Wait -PassThru
        $dll = Join-Path $env:windir 'System32\vcruntime140.dll'
        $runtime = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue
        [pscustomobject]@{
            ExitCode=$proc.ExitCode
            RebootRequired=($proc.ExitCode -in 3010,1641)
            VCRUNTIME140Present=(Test-Path -LiteralPath $dll -PathType Leaf)
            RuntimeVersion=$runtime.Version
            RuntimeInstalled=$runtime.Installed
        }
    }
    $result | Format-List | Out-Host
    $result | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\$id.json" -Encoding UTF8
    if ($result.ExitCode -notin 0,3010,1641 -or -not $result.VCRUNTIME140Present) { throw 'PARTIAL: runtime install not verified; inspect guest log.' }
    if ($result.RebootRequired) { Write-Host 'REBOOT REQUIRED: guest only.' }
    Write-Host 'PASS: runtime installed in guest; application launch tests pending.'
} finally {
    if ($session) { Remove-PSSession $session }
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
    [Net.ServicePointManager]::SecurityProtocol = $oldTls
}
