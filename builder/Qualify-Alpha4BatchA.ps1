[CmdletBinding()]
param(
    [ValidateSet('Prepare','Collect')][string]$Mode='Prepare',
    [string]$Run='20261129-165350-fed2bbc3',
    [System.Management.Automation.PSCredential]$Credential
)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$vmName='RUSTIFIED-DEV-02'
if($Run -notmatch '^\d{8}-\d{6}-[a-f0-9]{8}$'){throw 'STOP: invalid run ID.'}
foreach($p in @($root,"$root\reports")){
    $d=Get-Item -LiteralPath $p
    if(-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "STOP: invalid lab path $p"}
}
$stage=Get-Content -LiteralPath "$root\reports\alpha4-a-$Run.json" -Raw | ConvertFrom-Json
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
$dest="C:\Rustified\Alpha4-A-$Run"
$vm=Get-VM -Name $vmName
if($stage.Status -ne 'PASS' -or $stage.Run -ne $Run -or $stage.GuestPath -ne $dest -or $stage.VM -ne $vmName -or @($stage.GuestResults).Count -ne 10 -or @($stage.GuestResults | Where-Object Status -ne 'STAGED').Count -ne 0){throw 'STOP: staging evidence invalid.'}
if([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $vmName | Where-Object SwitchName).Count -ne 0){throw 'STOP: expected running disconnected lab VM.'}
if(@(Get-VMSnapshot -VMName $vmName | Where-Object {$_.Name -eq $stage.Checkpoint.Name -and [string]$_.Id -eq $stage.Checkpoint.Id}).Count -ne 1){throw 'STOP: staging checkpoint missing.'}
if(-not $Credential){$Credential=Get-Credential -UserName '.\RustLab' -Message 'Local account of disconnected RUSTIFIED-DEV-02'}
if(-not $Credential){throw 'STOP: credential required.'}
$s=New-PSSession -VMName $vmName -Credential $Credential
try{
    Invoke-Command -Session $s -ArgumentList $dest -ScriptBlock {
        param($dest)
        $ErrorActionPreference='Stop'
        $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not(Test-Path -LiteralPath 'C:\Rustified\ALPHA2-VM-ONLY.txt')){throw 'STOP: wrong guest.'}
        foreach($p in @('C:\Rustified',$dest,"$dest\apps")){
            $d=Get-Item -LiteralPath $p
            if(-not $d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "STOP: invalid guest path $p"}
        }
        $mp=Get-MpComputerStatus
        if(-not $mp.AntivirusEnabled -or -not $mp.RealTimeProtectionEnabled -or @(Get-NetFirewallProfile | Where-Object {-not $_.Enabled}).Count -ne 0){throw 'STOP: guest security controls not active.'}
    }
    if($Mode -eq 'Prepare'){
        $src=Join-Path (Split-Path -Parent $PSScriptRoot) 'tests\Invoke-Alpha4BatchAGUI.ps1'
        $tokens=$null;$errors=$null
        [void][System.Management.Automation.Language.Parser]::ParseFile($src,[ref]$tokens,[ref]$errors)
        if(@($errors).Count -ne 0){throw 'STOP: guest script syntax invalid.'}
        Copy-Item -ToSession $s -LiteralPath $src -Destination "$dest\Qualify.ps1"
        $hash=(Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash
        Invoke-Command -Session $s -ArgumentList $dest,$hash -ScriptBlock {
            param($dest,$hash)
            $ErrorActionPreference='Stop'
            if((Get-FileHash -LiteralPath "$dest\Qualify.ps1" -Algorithm SHA256).Hash -ne $hash){throw 'STOP: harness transfer digest mismatch.'}
            @('@echo off','powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Qualify.ps1"','pause') | Set-Content -LiteralPath "$dest\Qualification.cmd" -Encoding ASCII
        }
        Write-Host "PASS: qualification harness staged, no candidate executed."
        Write-Host "IN VM: $dest\Qualification.cmd"
    }else{
        $out="$root\reports\alpha4-a-gui-$Run-$((Get-Date).ToString('yyyyMMdd-HHmmss')).json"
        Copy-Item -FromSession $s -LiteralPath "$dest\gui-results.json" -Destination $out
        $r=Get-Content -LiteralPath $out -Raw | ConvertFrom-Json
        $r.Results | Format-Table Id,Status,Note -AutoSize
        Write-Host "REPORT: $out"
    }
}finally{Remove-PSSession $s}
