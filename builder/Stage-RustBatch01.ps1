# Fetch pinned experimental portable packages. No installation or execution.
# Windows PowerShell 5.1; run as normal user.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
foreach ($p in @($root,"$root\packages","$root\reports","$root\scratch")) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
$spec = @(
    @{Id='rustyfiles';Repo='gelenmedya/rustyfiles';Tag='v1.0.0';Pattern='^rustyfiles-win-(?:x64-|amd64-)?Portable\.zip$';Role='File manager'},
    @{Id='oculante';Repo='woelper/oculante';Tag='0.9.6';Pattern='^oculante\.exe$';Role='Image viewer'},
    @{Id='alacritty';Repo='alacritty/alacritty';Tag='v0.17.0';Pattern='^Alacritty-v0\.17\.0-portable\.exe$';Role='Terminal'}
)
$id = 'rust-batch01-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$dest = Join-Path $root "packages\$id"
$report = Join-Path $root "reports\$id"
$scratch = Join-Path $root "scratch\$id"
foreach ($p in @($dest,$report,$scratch)) { New-Item -ItemType Directory -Path $p | Out-Null }
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$oldProgress = $ProgressPreference
$oldTls = [Net.ServicePointManager]::SecurityProtocol
$env:TEMP = $scratch
$env:TMP = $scratch
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$headers = @{'User-Agent'='RustifiedLab-package-staging';'Accept'='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28'}
$results = @()
try {
    foreach ($s in $spec) {
        Write-Host "=== $($s.Id) $($s.Tag) ==="
        $entry = [ordered]@{Id=$s.Id;Repository=$s.Repo;Tag=$s.Tag;Role=$s.Role;Status='BLOCKED';Asset=$null;URL=$null;SHA256=$null;Bytes=$null;Signature=$null;File=$null;Error=$null;RuntimeQualification='NOT-RUN'}
        try {
            $api = "https://api.github.com/repos/$($s.Repo)/releases/tags/$($s.Tag)"
            $release = Invoke-RestMethod -Uri $api -Headers $headers -TimeoutSec 60
            if ($release.tag_name -cne $s.Tag -or $release.draft -or $release.prerelease) { throw 'Release does not match pinned stable tag.' }
            $release | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath "$report\$($s.Id)-release.json" -Encoding utf8
            $assets = @($release.assets | Where-Object { $_.name -match $s.Pattern -and $_.state -eq 'uploaded' })
            if ($assets.Count -ne 1) { throw "Expected one portable Windows asset; found $($assets.Count). See release metadata." }
            $a = $assets[0]
            $entry.Asset = $a.name
            $entry.URL = $a.browser_download_url
            $entry.Bytes = [long]$a.size
            if ($a.name -notmatch '^[A-Za-z0-9._-]+$' -or $a.size -le 0 -or $a.size -gt 512MB) { throw 'Unexpected asset filename or size.' }
            $expectedUrl = "https://github.com/$($s.Repo)/releases/download/$($s.Tag)/$($a.name)"
            if ($a.browser_download_url -cne $expectedUrl) { throw 'Unexpected upstream asset URL.' }
            if ($a.digest -notmatch '^sha256:([a-fA-F0-9]{64})$') { throw 'No SHA256 digest published in release asset metadata; do not download.' }
            $expected = $Matches[1].ToUpperInvariant()
            $entry.SHA256 = $expected
            $folder = Join-Path $dest $s.Id
            New-Item -ItemType Directory -Path $folder | Out-Null
            $tmp = Join-Path $scratch "$($s.Id).download"
            Invoke-WebRequest -UseBasicParsing -Uri $expectedUrl -OutFile $tmp -TimeoutSec 300
            if ((Get-Item -LiteralPath $tmp).Length -ne [long]$a.size -or (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) { throw 'Downloaded asset length or SHA256 mismatch. Not staged.' }
            $file = Join-Path $folder $a.name
            Move-Item -LiteralPath $tmp -Destination $file
            if ($a.name -match '\.exe$') {
                $sig = Get-AuthenticodeSignature -LiteralPath $file
                $entry.Signature = [string]$sig.Status
                if ($sig.Status -notin @('Valid','NotSigned')) { throw "Unexpected Authenticode status: $($sig.Status)" }
            } else {
                $entry.Signature = 'Archive - member signatures not inspected'
            }
            $entry.File = "$($s.Id)\$($a.name)"
            $entry.Status = 'HASH-VERIFIED-VM-ONLY'
            Write-Host "PASS: $($a.name) SHA256 $expected"
        } catch {
            $entry.Error = $_.Exception.Message
            Write-Warning "$($s.Id): $($entry.Error)"
        }
        $results += [pscustomobject]$entry
    }
    $lock = [ordered]@{SchemaVersion=1;Batch=$id;CreatedUtc=[datetime]::UtcNow.ToString('o');Purpose='Private VM evaluation only; no public redistribution; license and dependency review pending';Packages=$results}
    $lock | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$dest\packages.lock.json" -Encoding utf8
    $results | Select-Object Id,Tag,Status,Signature,Error | Format-List | Out-Host
    Write-Host "Package directory: $dest"
    Write-Host "Report directory: $report"
    Write-Host "Lock: $dest\packages.lock.json"
    Write-Host "Verified: $(@($results | Where-Object Status -eq 'HASH-VERIFIED-VM-ONLY').Count)/$($spec.Count)"
    Write-Host 'No package executed. No host installation performed.'
} finally {
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
    $ProgressPreference = $oldProgress
    [Net.ServicePointManager]::SecurityProtocol = $oldTls
}
if (@($results | Where-Object Status -ne 'HASH-VERIFIED-VM-ONLY').Count -gt 0) { throw 'PARTIAL: one or more assets blocked. Preserve successful packages and report; do not repeat the entire batch.' }
Write-Host '=== RUST PACKAGE STAGING COMPLETE ==='
