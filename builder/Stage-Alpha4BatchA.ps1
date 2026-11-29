[CmdletBinding()]
param([System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$vmName='RUSTIFIED-DEV-02'
foreach($p in @($root,"$root\packages","$root\reports")) {
    $d=Get-Item -LiteralPath $p
    if(-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "STOP: invalid lab directory $p"}
}
$manifestPath=Join-Path (Split-Path -Parent $PSScriptRoot) 'packages\alpha4-a.lock.json'
$manifestJson=Get-Content -LiteralPath $manifestPath -Raw
$m=ConvertFrom-Json -InputObject $manifestJson
if($m.schema -ne 1 -or $m.batch -ne 'alpha4-a' -or @($m.packages).Count -ne 10){throw 'STOP: unexpected package manifest.'}
$ids=@()
foreach($p in $m.packages){
    if($p.id -notmatch '^[a-z0-9-]+$' -or $ids -contains $p.id -or $p.repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $p.tag -notmatch '^v[0-9.]+$' -or $p.asset -notmatch '^[A-Za-z0-9_.-]+\.(exe|zip)$' -or $p.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or $p.size -le 0 -or $p.size -gt 512MB -or $p.url -cne "https://github.com/$($p.repository)/releases/download/$($p.tag)/$($p.asset)"){throw "STOP: invalid package $($p.id)"}
    $ids+=$p.id
}
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
function Assert-LabVM {
    $v=Get-VM -Name $vmName
    if([string]$v.Id -ne $config.VMId -or $v.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $vmName | Where-Object SwitchName).Count -ne 0){throw 'STOP: expected running disconnected lab VM.'}
    if(@(Get-VMSnapshot -VMName $vmName | Where-Object {$_.Name -eq 'ALPHA2-PRE-SHELL' -and [string]$_.Id -eq '5f4125c3-c814-48fa-96e6-ec9614b6f476'}).Count -ne 1){throw 'STOP: original checkpoint missing.'}
}
Assert-LabVM
if((Get-PSDrive -Name C).Free -lt 20GB){throw 'STOP: host disk headroom below 20 GiB.'}
$run=(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,8)
$dir="$root\packages\alpha4-a-$run"
$reportPath="$root\reports\alpha4-a-$run.json"
$guest="C:\Rustified\Alpha4-A-$run"
$checkpoint="ALPHA4-A-PRE-$run"
$report=[ordered]@{Batch=$m.batch;Run=$run;VM=$vmName;ManifestSHA256=(Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash;Checkpoint=$null;GuestPath=$guest;Status='PARTIAL';Downloads=@();GuestResults=@();Execution='NOT EXECUTED';Failure=$null}
function Save-Report { $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8 }
New-Item -ItemType Directory -Path $dir | Out-Null
Copy-Item -LiteralPath $manifestPath -Destination "$dir\manifest.json"
$s=$null
try{
    foreach($p in $m.packages){
        $dest=Join-Path $dir $p.asset
        Write-Host "DOWNLOAD $($p.id) $($p.tag)"
        & "$env:SystemRoot\System32\curl.exe" --fail --location --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 20 --max-time 300 --output "$dest.part" $p.url
        if($LASTEXITCODE -ne 0){throw "STOP: download failed for $($p.id)"}
        if((Get-Item -LiteralPath "$dest.part").Length -ne [long]$p.size -or (Get-FileHash -LiteralPath "$dest.part" -Algorithm SHA256).Hash -ne $p.sha256){throw "STOP: digest or length mismatch for $($p.id)"}
        Move-Item -LiteralPath "$dest.part" -Destination $dest
        $report.Downloads+= [pscustomobject]@{Id=$p.id;Tag=$p.tag;Asset=$p.asset;SHA256=$p.sha256;Bytes=$p.size;Status='PASS'}
        Save-Report
        Write-Host "PASS: $($p.id) SHA256"
    }
    if(-not $Credential){$Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02'}
    if(-not $Credential){throw 'STOP: credential required.'}
    Assert-LabVM
    $s=New-PSSession -VMName $vmName -Credential $Credential
    Invoke-Command -Session $s -ArgumentList $guest -ScriptBlock {
        param($dest)
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not(Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')){throw 'STOP: wrong guest.'}
        if((Get-Item -LiteralPath 'C:\Rustified').Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'STOP: invalid guest directory.'}
        if(Test-Path -LiteralPath $dest){throw 'STOP: destination already exists.'}
        if((Get-PSDrive -Name C).Free -lt 10GB){throw 'STOP: guest disk headroom below 10 GiB.'}
        $mp=Get-MpComputerStatus
        if(-not $mp.AntivirusEnabled -or -not $mp.RealTimeProtectionEnabled -or @(Get-NetFirewallProfile | Where-Object {-not $_.Enabled}).Count -gt 0){throw 'STOP: guest security controls not active.'}
    }
    Remove-PSSession $s
    $s=$null
    Assert-LabVM
    Set-VM -Name $vmName -CheckpointType Standard
    Checkpoint-VM -Name $vmName -SnapshotName $checkpoint
    $snap=@()
    for($i=0;$i -lt 20;$i++){
        $snap=@(Get-VMSnapshot -VMName $vmName | Where-Object Name -eq $checkpoint)
        if($snap.Count -eq 1){break}
        Start-Sleep -Seconds 1
    }
    if($snap.Count -ne 1){throw 'STOP: checkpoint not verified.'}
    $report.Checkpoint=[pscustomobject]@{Name=$checkpoint;Id=[string]$snap[0].Id}
    Save-Report
    Assert-LabVM
    $s=New-PSSession -VMName $vmName -Credential $Credential
    Invoke-Command -Session $s -ArgumentList $guest -ScriptBlock {
        param($dest)
        $ErrorActionPreference='Stop'
        New-Item -ItemType Directory -Path $dest | Out-Null
        New-Item -ItemType Directory -Path "$dest\assets" | Out-Null
        New-Item -ItemType Directory -Path "$dest\apps" | Out-Null
    }
    foreach($p in $m.packages){
        Copy-Item -ToSession $s -LiteralPath (Join-Path $dir $p.asset) -Destination "$guest\assets\$($p.asset)"
    }
    Copy-Item -ToSession $s -LiteralPath "$dir\manifest.json" -Destination "$guest\manifest.json"
    $report.GuestResults=@(Invoke-Command -Session $s -ArgumentList $guest,$manifestJson -ScriptBlock {
        param($dest,$expectedManifest)
        $ErrorActionPreference='Stop'
        if((Get-Content -LiteralPath "$dest\manifest.json" -Raw) -cne $expectedManifest){throw 'STOP: guest manifest differs.'}
        $m=ConvertFrom-Json -InputObject $expectedManifest
        foreach($p in $m.packages){
            $src=Join-Path "$dest\assets" $p.asset
            if((Get-Item -LiteralPath $src).Length -ne [long]$p.size -or (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne $p.sha256){throw "STOP: guest digest mismatch: $($p.id)"}
        }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        foreach($p in $m.packages){
            $src=Join-Path "$dest\assets" $p.asset
            $app=Join-Path "$dest\apps" $p.id
            try{
                if($p.asset.EndsWith('.zip')){
                    $zip=[IO.Compression.ZipFile]::OpenRead($src)
                    try{
                        $prefix=[IO.Path]::GetFullPath($app).TrimEnd('\')+'\'
                        $seen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
                        [long]$total=0
                        if($zip.Entries.Count -gt 20000){throw 'Excessive archive entry count.'}
                        foreach($e in $zip.Entries){
                            $entry=$e.FullName.Replace('/','\').TrimEnd('\')
                            if([string]::IsNullOrWhiteSpace($entry) -or [IO.Path]::IsPathRooted($entry) -or $entry -match '[:*?"<>|]' -or @($entry.Split('\') | Where-Object {$_ -eq '' -or $_ -eq '.' -or $_ -eq '..' -or $_ -match '[. ]$' -or $_ -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)'}).Count -ne 0){throw "Unsafe ZIP path: $entry"}
                            $target=[IO.Path]::GetFullPath((Join-Path $app $entry))
                            if(-not $target.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or -not $seen.Add($target)){throw 'Unsafe or duplicate ZIP target.'}
                            $total+=$e.Length
                            if($total -gt 2GB){throw 'Archive expansion exceeds limit.'}
                        }
                        New-Item -ItemType Directory -Path $app | Out-Null
                        [IO.Compression.ZipFileExtensions]::ExtractToDirectory($zip,$app)
                    }finally{$zip.Dispose()}
                }else{
                    New-Item -ItemType Directory -Path $app | Out-Null
                    Copy-Item -LiteralPath $src -Destination (Join-Path $app $p.asset)
                }
                $exe=@(Get-ChildItem -LiteralPath $app -Recurse -File -Filter '*.exe' | ForEach-Object {$_.FullName})
                if($exe.Count -eq 0){throw 'No executable found; inspect package manually.'}
                [pscustomobject]@{Id=$p.id;Status='STAGED';Kind=$p.kind;Executables=$exe;Error=$null}
            }catch{
                [pscustomobject]@{Id=$p.id;Status='PARTIAL';Kind=$p.kind;Executables=@();Error=$_.Exception.Message}
            }
        }
    } | Select-Object Id,Status,Kind,Executables,Error)
    if(@($report.GuestResults).Count -eq 10 -and @($report.GuestResults | Where-Object Status -ne 'STAGED').Count -eq 0){$report.Status='PASS'}else{$report.Status='PARTIAL'}
    $report.GuestResults | Select-Object Id,Status,Kind,@{Name='ExeCount';Expression={@($_.Executables).Count}},Error | Format-Table -AutoSize
    Write-Host "$($report.Status): guest staging only; no candidate executed. Guest: $guest"
}catch{
    $report.Failure=$_.Exception.Message
    throw
}finally{
    if($s){Remove-PSSession $s -ErrorAction SilentlyContinue}
    Save-Report
    Write-Host "REPORT: $reportPath"
}
