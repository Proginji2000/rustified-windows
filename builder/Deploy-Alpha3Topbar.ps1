[CmdletBinding()]
param(
    [ValidateSet('Deploy','Rollback')][string]$Mode='Deploy',
    [string]$ZipPath=(Join-Path $env:USERPROFILE 'Downloads\topbar-candidate.zip'),
    [System.Management.Automation.PSCredential]$Credential
)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$commit='da1450d8950cfb8acf6c87873ed82cc6a38c90a8'
$zipHash='9B6696E083CFDF7AC51A47FCD6EAF31B474DE8C5743A6BA1957330D64C801213'
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$vm=Get-VM -Name $name
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected lab guest.' }
if (@(Get-VMSnapshot -VMName $name | Where-Object { $_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476' }).Count -ne 1) { throw 'STOP: recovery checkpoint missing.' }
foreach ($dir in @($root,"$root\packages","$root\reports")) {
    $d=Get-Item -LiteralPath $dir
    if (-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab path $dir" }
}
$expected=''
if ($Mode -eq 'Deploy') {
    if (-not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) { throw 'STOP: download the topbar-candidate.zip artifact first.' }
    if ((Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash -ne $zipHash) { throw 'STOP: artifact ZIP digest mismatch.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $names=@($archive.Entries | ForEach-Object FullName)
        if ($names.Count -ne 3 -or @(Compare-Object ($names | Sort-Object) (@('commit.txt','sha256.txt','topbar.exe') | Sort-Object)).Count -ne 0) { throw 'STOP: unexpected ZIP entries.' }
        $dir="$root\packages\topbar-46270213250-$([guid]::NewGuid().ToString('N').Substring(0,8))"
        New-Item -ItemType Directory -Path $dir | Out-Null
        [IO.Compression.ZipFileExtensions]::ExtractToDirectory($archive,$dir)
    } finally { $archive.Dispose() }
    if ((Get-Content -LiteralPath "$dir\commit.txt" -Raw).Trim() -ne $commit) { throw 'STOP: build commit mismatch.' }
    $expected=(Get-Content -LiteralPath "$dir\sha256.txt" -Raw).Trim().ToUpperInvariant()
    if ($expected -notmatch '^[A-F0-9]{64}$' -or (Get-FileHash -LiteralPath "$dir\topbar.exe" -Algorithm SHA256).Hash -ne $expected) { throw 'STOP: binary digest mismatch.' }
    Write-Host "PASS: archive, commit and binary SHA256 verified. $expected"
}
if (-not $Credential) { $Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02' }
if (-not $Credential) { throw 'STOP: credential required.' }
$s=New-PSSession -VMName $name -Credential $Credential
try {
    $pre=Invoke-Command -Session $s -ArgumentList $Mode -ScriptBlock {
        param($mode)
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: wrong guest.' }
        $d=Get-Item -LiteralPath 'C:\Program Files\topbar'
        if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: topbar directory is a reparse point.' }
        $base=$d.FullName
        foreach ($n in @('topbar','reshell')) {
            $task=Get-ScheduledTask -TaskPath '\' -TaskName $n
            if (@($task.Actions).Count -ne 1 -or $task.Actions[0].Execute.Trim('"') -ine "$base\$n.exe" -or $task.Actions[0].Arguments -or $task.State -eq 'Disabled') { throw "STOP: unexpected $n task." }
            $p=@(Get-CimInstance Win32_Process -Filter "Name='$n.exe'")
            if ($p.Count -ne 1 -or $p[0].ExecutablePath -ine "$base\$n.exe" -or $p[0].SessionId -eq 0) { throw "STOP: expected one interactive $n process." }
        }
        $updater=Get-ScheduledTask -TaskPath '\' -TaskName 'WinRust-update' -ErrorAction SilentlyContinue
        if ($updater -and $updater.State -ne 'Disabled') { throw 'STOP: WinRust auto updater not disabled.' }
        $exe="$base\topbar.exe"
        $backup="$base\topbar.pre-rustified.bak"
        $new="$base\topbar.rustified.new"
        if ($mode -eq 'Deploy' -and ((Test-Path -LiteralPath $backup) -or (Test-Path -LiteralPath $new))) { throw 'STOP: previous deployment files exist; inspect or roll back first.' }
        if ($mode -eq 'Rollback' -and (-not (Test-Path -LiteralPath $backup -PathType Leaf) -or (Test-Path -LiteralPath $new))) { throw 'STOP: original backup missing or staging file exists.' }
        [pscustomobject]@{OldHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash;SessionId=(Get-CimInstance Win32_Process -Filter "Name='topbar.exe'").SessionId}
    }
    if ($Mode -eq 'Deploy') { Copy-Item -ToSession $s -LiteralPath "$dir\topbar.exe" -Destination 'C:\Program Files\topbar\topbar.rustified.new' }
    $result=Invoke-Command -Session $s -ArgumentList $Mode,$expected,$pre.OldHash,$pre.SessionId -ScriptBlock {
        param($mode,$expected,$oldHash,$sessionId)
        $ErrorActionPreference='Stop'
        $base='C:\Program Files\topbar'
        $exe="$base\topbar.exe"
        $backup="$base\topbar.pre-rustified.bak"
        $new="$base\topbar.rustified.new"
        $failed="$base\topbar.failed-$([guid]::NewGuid().ToString('N')).bak"
        if ((Get-FileHash -LiteralPath $exe).Hash -ne $oldHash) { throw 'STOP: installed binary changed.' }
        if ($mode -eq 'Deploy') {
            if ((Get-FileHash -LiteralPath $new).Hash -ne $expected) { throw 'STOP: transfer digest mismatch.' }
        } else {
            $expected=(Get-FileHash -LiteralPath $backup).Hash
        }
        function Stop-BarComponent([string]$n) {
            $task=Get-ScheduledTask -TaskPath '\' -TaskName $n
            if ($task.State -eq 'Running') { Stop-ScheduledTask -TaskPath '\' -TaskName $n }
            $p=@(Get-CimInstance Win32_Process -Filter "Name='$n.exe'")
            foreach ($x in $p) {
                if ($x.ExecutablePath -ine "$base\$n.exe" -or $x.SessionId -ne $sessionId) { throw "STOP: unexpected process $n." }
                Stop-Process -Id $x.ProcessId -Force -ErrorAction Stop
            }
            for ($i=0;$i -lt 10;$i++) {
                if (-not (Get-CimInstance Win32_Process -Filter "Name='$n.exe'")) { return }
                Start-Sleep -Milliseconds 300
            }
            throw "STOP: $n did not stop."
        }
        function Start-BarComponent([string]$n) {
            $p=@(Get-CimInstance Win32_Process -Filter "Name='$n.exe'")
            if ($p.Count -eq 0) { Start-ScheduledTask -TaskPath '\' -TaskName $n }
            for ($i=0;$i -lt 15;$i++) {
                $p=@(Get-CimInstance Win32_Process -Filter "Name='$n.exe'")
                if ($p.Count -eq 1 -and $p[0].ExecutablePath -ieq "$base\$n.exe" -and $p[0].SessionId -eq $sessionId) { return }
                Start-Sleep -Seconds 1
            }
            throw "STOP: $n did not restart in the interactive session."
        }
        $swapped=$false
        try {
            Stop-BarComponent 'reshell'
            Stop-BarComponent 'topbar'
            if ($mode -eq 'Deploy') { [IO.File]::Replace($new,$exe,$backup) }
            else { [IO.File]::Replace($backup,$exe,$failed) }
            $swapped=$true
            if ((Get-FileHash -LiteralPath $exe).Hash -ne $expected) { throw 'STOP: installed binary digest mismatch.' }
            Start-BarComponent 'topbar'
            Start-BarComponent 'reshell'
            Start-Sleep -Seconds 4
            foreach ($n in @('topbar','reshell','rust-explorer','rs-shell')) {
                if (-not (Get-Process -Name $n -ErrorAction SilentlyContinue | Where-Object SessionId -eq $sessionId)) { throw "STOP: $n absent after restart." }
            }
            [pscustomobject]@{Mode=$mode;InstalledSHA256=$expected;PreviousSHA256=$oldHash;OriginalBackupPresent=(Test-Path -LiteralPath $backup);SessionId=$sessionId;Status='PASS: binary installed and shell processes running; GUI behavior not tested'}
        } catch {
            $reason=$_.Exception.Message
            if ($swapped -and $mode -eq 'Deploy') {
                Stop-BarComponent 'reshell'
                Stop-BarComponent 'topbar'
                [IO.File]::Replace($backup,$exe,$failed)
                if ((Get-FileHash -LiteralPath $exe).Hash -ne $oldHash) { throw 'STOP: rollback digest mismatch; use recovery checkpoint.' }
            }
            Start-BarComponent 'topbar'
            Start-BarComponent 'reshell'
            throw "Deployment interrupted: $reason. Review installed state; recovery checkpoint retained."
        }
    }
    $result | Format-List | Out-Host
    $result | Select-Object Mode,InstalledSHA256,PreviousSHA256,OriginalBackupPresent,SessionId,Status | ConvertTo-Json | Set-Content -LiteralPath "$root\reports\alpha3-topbar-$Mode-$(Get-Date -Format yyyyMMdd-HHmmss).json" -Encoding UTF8
} finally { Remove-PSSession $s }
