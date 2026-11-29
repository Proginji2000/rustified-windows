[CmdletBinding()]
param([System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$vmName='RUSTIFIED-DEV-02'
$run='20261129-165350-fed2bbc3'
$dest="C:\Rustified\Alpha4-A-$run"
$sha='B1F473E011EB81866ACC6A0F1C3535A5E30B53FB018957CA565F39FC39264963'
$asset='FastPad-0.8.0-windows-x64.zip'
$url='https://github.com/coccor/Fastpad/releases/download/v0.8.0/FastPad-0.8.0-windows-x64.zip'
foreach($p in @($root,"$root\packages","$root\reports")){
    $d=Get-Item -LiteralPath $p
    if(-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "STOP: invalid lab directory $p"}
}
$stage=Get-Content -LiteralPath "$root\reports\alpha4-a-$run.json" -Raw | ConvertFrom-Json
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
function Assert-Lab {
    $vm=Get-VM -Name $vmName
    if($stage.Status -ne 'PASS' -or $stage.VM -ne $vmName -or $stage.GuestPath -ne $dest -or [string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $vmName | Where-Object SwitchName).Count -ne 0){throw 'STOP: incorrect or connected lab VM.'}
    if(@(Get-VMSnapshot -VMName $vmName | Where-Object {$_.Name -eq $stage.Checkpoint.Name -and [string]$_.Id -eq $stage.Checkpoint.Id}).Count -ne 1){throw 'STOP: original staging checkpoint missing.'}
}
Assert-Lab
$dir="$root\packages\fastpad-0.8.0-$([guid]::NewGuid().ToString('N').Substring(0,8))"
New-Item -ItemType Directory -Path $dir | Out-Null
$file=Join-Path $dir $asset
& "$env:SystemRoot\System32\curl.exe" --fail --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 120 --output $file $url
if($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $file).Length -ne 8352508 -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $sha){throw 'STOP: FastPad download integrity failure.'}
if(-not $Credential){$Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02'}
if(-not $Credential){throw 'STOP: credential required.'}
Assert-Lab
$s=New-PSSession -VMName $vmName -Credential $Credential
try{
    Invoke-Command -Session $s -ArgumentList $dest,$asset -ScriptBlock {
        param($dest,$asset)
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not(Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')){throw 'STOP: wrong guest.'}
        foreach($p in @('C:\Rustified',$dest,"$dest\assets","$dest\apps")){
            $d=Get-Item -LiteralPath $p
            if(-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'STOP: invalid guest path.'}
        }
        $mp=Get-MpComputerStatus
        if(-not $mp.AntivirusEnabled -or -not $mp.RealTimeProtectionEnabled -or @(Get-NetFirewallProfile | Where-Object {-not $_.Enabled}).Count -ne 0){throw 'STOP: security controls not active.'}
        if((Test-Path -LiteralPath "$dest\assets\$asset") -or (Test-Path -LiteralPath "$dest\apps\fastpad")){throw 'STOP: prior FastPad staging exists; inspect first.'}
    }
    Copy-Item -ToSession $s -LiteralPath $file -Destination "$dest\assets\$asset"
    $result=Invoke-Command -Session $s -ArgumentList $dest,$asset,$sha -ScriptBlock {
        param($dest,$asset,$sha)
        $ErrorActionPreference='Stop'
        $src="$dest\assets\$asset"
        if((Get-Item -LiteralPath $src).Length -ne 8352508 -or (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -ne $sha){throw 'STOP: guest digest mismatch.'}
        $m=[pscustomobject]@{packages=@([pscustomobject]@{id='fastpad';asset=$asset;kind='portable-zip'})}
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
    }
    $result | Select-Object Id,Status,Kind,Executables,Error | Format-List
    [pscustomobject]@{Run=$run;Id='fastpad';Version='0.8.0';Source=$url;SHA256=$sha;License='MIT (repository metadata)';Guest=$dest;Result=$result;Execution='NOT EXECUTED'} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$root\reports\alpha4-fastpad-$run.json" -Encoding UTF8
    if($result.Status -ne 'STAGED'){throw 'STOP: FastPad extraction incomplete.'}
    Write-Host 'PASS: FastPad staged; no application executed.'
}finally{Remove-PSSession $s}
