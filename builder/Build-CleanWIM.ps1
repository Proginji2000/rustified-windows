# Clean v0.1 - offline servicing only. Elevated Windows PowerShell 5.1.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or -not [Environment]::Is64BitProcess) { throw 'STOP: elevated 64-bit PowerShell required.' }
$baselineDir = Join-Path $root 'work\baseline-20261129-094339-f413a7c8'
foreach ($p in @($root, "$root\work", "$root\mount", "$root\scratch", "$root\logs", "$root\reports", $baselineDir)) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid directory $p" }
}
if ((Get-Volume -DriveLetter C).FileSystem -ne 'NTFS' -or (Get-PSDrive C).Free -lt 80GB) { throw 'STOP: NTFS and 80 GiB free required.' }
$baseline = Get-Item -LiteralPath (Join-Path $baselineDir 'install.wim')
$expectedHash = '77FEDDCED5CEDE0268D4C2C515BB4E5F68698F283AE677E4E14636BBA31C3388'
if (($baseline.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $baseline.Length -ne 7603169398) { throw 'STOP: invalid baseline file.' }
$profilePath = Join-Path $PSScriptRoot '..\profiles\clean-v0.1.json'
$profile = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
$allowed = @('Clipchamp.Clipchamp','Microsoft.BingNews','Microsoft.BingWeather','Microsoft.MicrosoftOfficeHub','Microsoft.MicrosoftSolitaireCollection','Microsoft.OutlookForWindows','Microsoft.PowerAutomateDesktop','Microsoft.Todos','Microsoft.Windows.DevHome','Microsoft.WindowsFeedbackHub','Microsoft.YourPhone','MSTeams')
$requested = @($profile.operations.removeProvisionedAppxByExactDisplayName)
if ($requested.Count -ne $allowed.Count -or @(Compare-Object ($allowed | Sort-Object) ($requested | Sort-Object) -CaseSensitive).Count -ne 0 -or $profile.baseline.exportSha256 -ne $expectedHash -or $profile.operations.onlineServicing -ne $false) { throw 'STOP: profile differs from reviewed scope.' }
Write-Host '=== ADK PREFLIGHT ==='
$kitRoots = @(
    (Join-Path $root 'tools\ADK'),
    (Join-Path ([Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) 'Windows Kits\10\Assessment and Deployment Kit'),
    (Join-Path $env:ProgramFiles 'Windows Kits\10\Assessment and Deployment Kit')
)
$dism = $null
$oscdimg = $null
foreach ($kit in $kitRoots) {
    $d = Join-Path $kit 'Deployment Tools\amd64\DISM\dism.exe'
    $o = Join-Path $kit 'Deployment Tools\amd64\Oscdimg\oscdimg.exe'
    if ((Test-Path -LiteralPath $d -PathType Leaf) -and (Test-Path -LiteralPath $o -PathType Leaf)) {
        $dism = $d
        $oscdimg = $o
        break
    }
}
if (-not $dism) { throw 'STOP: ADK x64 Deployment Tools not found in expected paths. No WIM copied.' }
$tool = Get-Item -LiteralPath $dism
$signature = Get-AuthenticodeSignature -LiteralPath $dism
Write-Host "DISM: $dism"
Write-Host "Version: $($tool.VersionInfo.FileVersion)"
Write-Host "Signature: $($signature.Status)"
Write-Host "Oscdimg: $oscdimg"
if ($tool.VersionInfo.FileBuildPart -lt 26100 -or $signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'Microsoft') { throw 'STOP: ADK DISM version or signature check failed.' }
Write-Host '=== BASELINE SHA256 ==='
if ((Get-FileHash -LiteralPath $baseline.FullName -Algorithm SHA256).Hash -ne $expectedHash) { throw 'STOP: baseline hash mismatch.' }
$id = 'clean-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$work = Join-Path $root "work\$id"
$mount = Join-Path $root "mount\$id"
$scratch = Join-Path $root "scratch\$id"
$reports = Join-Path $root "reports\$id"
$logs = Join-Path $root "logs\$id"
foreach ($p in @($work,$mount,$scratch,$reports,$logs)) { New-Item -ItemType Directory -Path $p | Out-Null }
$wim = Join-Path $work 'install.wim'
$state = Join-Path $work 'STATUS.txt'
'INCOMPLETE - DO NOT USE' | Set-Content -LiteralPath $state -Encoding ascii
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$env:TEMP = $scratch
$env:TMP = $scratch
$owned = $false
function Invoke-LabDism {
    param([string]$Name,[string[]]$Arguments)
    if ($Arguments -contains '/Online') { throw 'STOP: online servicing prohibited.' }
    Write-Host "=== $Name ==="
    $lines = @(& $dism /English "/ScratchDir:$scratch" "/LogPath:$logs\$Name.log" @Arguments)
    $rc = $LASTEXITCODE
    $lines | Out-File -LiteralPath "$reports\$Name.txt" -Encoding utf8
    if ($rc -ne 0) {
        $lines | Out-Host
        throw "STOP: $Name returned $rc. See $reports\$Name.txt"
    }
    Write-Host "PASS: $Name"
    return $lines
}
function Read-AppxInventory {
    param([string]$Name)
    $lines = Invoke-LabDism $Name @("/Image:$mount",'/Get-ProvisionedAppxPackages')
    $display = $null
    $items = @()
    foreach ($line in $lines) {
        if ($line -match '^\s*DisplayName\s*:\s*(\S+)\s*$') {
            if ($display) { throw 'STOP: missing PackageName in inventory.' }
            $display = $Matches[1]
        } elseif ($line -match '^\s*PackageName\s*:\s*(\S+)\s*$') {
            if (-not $display) { throw 'STOP: missing DisplayName in inventory.' }
            $items += [pscustomobject]@{DisplayName=$display;PackageName=$Matches[1]}
            $display = $null
        }
    }
    if ($display -or $items.Count -eq 0 -or @($items.PackageName | Sort-Object -Unique).Count -ne $items.Count) { throw 'STOP: inventory parse incomplete or ambiguous.' }
    return $items
}
function Assert-AppxSet {
    param([object[]]$Actual,[string[]]$Expected)
    $delta = @(Compare-Object ($Expected | Sort-Object) ($Actual.PackageName | Sort-Object) -CaseSensitive)
    if ($delta.Count -ne 0) { $delta | Out-Host; throw 'STOP: unexpected provisioned Appx package delta.' }
}
try {
    Write-Host "Working copy: $wim"
    Copy-Item -LiteralPath $baseline.FullName -Destination $wim
    if ((Get-FileHash -LiteralPath $wim -Algorithm SHA256).Hash -ne $expectedHash) { throw 'STOP: working copy hash mismatch.' }
    $detail = Invoke-LabDism 'edition-before' @('/Get-WimInfo',"/WimFile:$wim",'/Index:1')
    if (($detail -join [Environment]::NewLine) -notmatch '(?m)^\s*Edition\s*:\s*ProfessionalWorkstation\s*$') { throw 'STOP: wrong image edition.' }
    $null = Invoke-LabDism 'mount' @('/Mount-Image',"/ImageFile:$wim",'/Index:1',"/MountDir:$mount",'/CheckIntegrity')
    $owned = $true
    $before = @(Read-AppxInventory 'appx-before')
    $remove = @($before | Where-Object { $_.DisplayName -cin $allowed })
    foreach ($name in $allowed) {
        if (@($remove | Where-Object { $_.DisplayName -ceq $name }).Count -ne 1) { throw "STOP: expected exactly one provisioned package for $name" }
    }
    $keep = @($before | Where-Object { $_.DisplayName -cnotin $allowed } | ForEach-Object PackageName)
    $remove | Export-Csv -LiteralPath "$reports\removal-plan.csv" -NoTypeInformation -Encoding UTF8
    foreach ($p in $remove) {
        $null = Invoke-LabDism "remove-$($p.DisplayName)" @("/Image:$mount",'/Remove-ProvisionedAppxPackage',"/PackageName:$($p.PackageName)")
    }
    $after = @(Read-AppxInventory 'appx-after')
    Assert-AppxSet -Actual $after -Expected $keep
    $null = Invoke-LabDism 'commit' @('/Unmount-Image',"/MountDir:$mount",'/Commit','/CheckIntegrity')
    $owned = $false
    $null = Invoke-LabDism 'verify-mount' @('/Mount-Image',"/ImageFile:$wim",'/Index:1',"/MountDir:$mount",'/ReadOnly','/CheckIntegrity')
    $owned = $true
    $verified = @(Read-AppxInventory 'appx-verified')
    Assert-AppxSet -Actual $verified -Expected $keep
    $null = Invoke-LabDism 'verify-unmount' @('/Unmount-Image',"/MountDir:$mount",'/Discard')
    $owned = $false
    $final = Invoke-LabDism 'edition-after' @('/Get-WimInfo',"/WimFile:$wim",'/Index:1')
    if (($final -join [Environment]::NewLine) -notmatch '(?m)^\s*Edition\s*:\s*ProfessionalWorkstation\s*$') { throw 'STOP: final edition mismatch.' }
    if ((Get-FileHash -LiteralPath $baseline.FullName -Algorithm SHA256).Hash -ne $expectedHash) { throw 'STOP: baseline changed.' }
    $result = [ordered]@{
        Status='OFFLINE-APPX-VERIFIED'
        VMQualification='NOT-RUN'
        WIM=$wim
        SHA256=(Get-FileHash -LiteralPath $wim -Algorithm SHA256).Hash
        Bytes=(Get-Item -LiteralPath $wim).Length
        BaselineSHA256=$expectedHash
        AppxBefore=$before.Count
        AppxAfter=$verified.Count
        Removed=@($remove.DisplayName)
        DISM=$tool.VersionInfo.FileVersion
        Reports=$reports
    }
    $result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$reports\result.json" -Encoding UTF8
    'OFFLINE-APPX-VERIFIED - NOT VM QUALIFIED' | Set-Content -LiteralPath $state -Encoding ascii
    [pscustomobject]$result | Format-List | Out-Host
} finally {
    try {
        if ($owned) { $null = Invoke-LabDism 'cleanup-discard' @('/Unmount-Image',"/MountDir:$mount",'/Discard') }
    } finally {
        $env:TEMP = $oldTemp
        $env:TMP = $oldTmp
    }
}
Write-Host '=== CLEAN WIM COMPLETE ==='
