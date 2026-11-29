# Read-only Alpha 2 guest audit via PowerShell Direct. No password output.
[CmdletBinding()]
param([System.Management.Automation.PSCredential]$Credential)
$ErrorActionPreference='Stop'
$root='C:\RustifiedLab'
$name='RUSTIFIED-DEV-02'
$vm=Get-VM -Name $name
$config=Get-Content -LiteralPath "$root\reports\alpha2-vm-config.json" -Raw | ConvertFrom-Json
if ([string]$vm.Id -ne $config.VMId -or $vm.State -ne 'Running' -or @(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: expected running disconnected Alpha 2 VM.' }
if (-not $Credential) {
    $Credential=Get-Credential -UserName '.\RustLab' -Message 'Current local credentials of disconnected RUSTIFIED-DEV-02'
}
if (-not $Credential) { throw 'STOP: credentials not supplied.' }
$report="$root\reports\alpha2-guest-audit.txt"
Invoke-Command -VMName $name -Credential $Credential -ScriptBlock {
    $ErrorActionPreference='Stop'
    $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path 'C:\Rustified\ALPHA2-VM-ONLY.txt')) { throw 'STOP: unexpected guest.' }
    '=== OS ==='
    $os | Select-Object EditionID,DisplayVersion,CurrentBuild,UBR | Format-List
    '=== PROVISIONING LOG ==='
    if (Test-Path 'C:\Rustified\alpha2-provision.log') { Get-Content 'C:\Rustified\alpha2-provision.log' } else { 'FAIL: provisioning log missing.' }
    '=== SECURITY ==='
    Get-MpComputerStatus | Select-Object AntivirusEnabled,RealTimeProtectionEnabled,AMServiceEnabled | Format-List
    "SecureBoot: $(Confirm-SecureBootUEFI)"
    Get-Tpm | Select-Object TpmPresent,TpmReady | Format-List
    Get-NetFirewallProfile | Select-Object Name,Enabled | Format-Table
    Get-Service wuauserv,WinDefend | Select-Object Name,Status,StartType | Format-Table
    '=== PRIVACY REGISTRY (configured values, not proof of effective UI) ==='
    $checks=@(
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors','DisableLocation',1),
        @('HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice','AllowFindMyDevice',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection','AllowTelemetry',1),
        @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput','AllowLinguisticDataCollection',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization','AllowInputPersonalization',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo','DisabledByGroupPolicy',1),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\System','EnableActivityFeed',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\System','PublishUserActivities',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\System','UploadUserActivities',0),
        @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE','DisablePrivacyExperience',1),
        @('HKCU:\Software\Policies\Microsoft\Windows\CloudContent','DisableTailoredExperiencesWithDiagnosticData',1),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy','TailoredExperiencesWithDiagnosticDataEnabled',0),
        @('HKCU:\Software\Microsoft\InputPersonalization','RestrictImplicitTextCollection',1),
        @('HKCU:\Software\Microsoft\InputPersonalization','RestrictImplicitInkCollection',1),
        @('HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo','Enabled',0)
    )
    $privacyResults=foreach ($c in $checks) {
        $v=Get-ItemPropertyValue -LiteralPath $c[0] -Name $c[1] -ErrorAction SilentlyContinue
        [pscustomobject]@{Setting=$c[1];Expected=$c[2];Actual=$v;Status=$(if ($null -ne $v -and $v -eq $c[2]){'PASS'}else{'REVIEW'})}
    }
    $privacyResults | Format-Table -AutoSize
    '=== RUNTIME ==='
    Get-Item "$env:windir\System32\vcruntime140*.dll" -ErrorAction SilentlyContinue | Select-Object Name,@{N='Version';E={$_.VersionInfo.FileVersion}} | Format-Table
    '=== PAYLOAD ==='
    $manifest=Get-Content 'C:\Rustified\manifest.json' -Raw | ConvertFrom-Json
    $items=@()
    foreach ($p in $manifest.Packages) { $items += @{File=(Join-Path 'C:\Rustified' $p.File);Hash=$p.Hash;Id=$p.Id} }
    $batch02=Get-Content 'C:\Rustified\batch02\packages.lock.json' -Raw | ConvertFrom-Json
    foreach ($p in $batch02) {
        if ($p.Status -eq 'HASH-VERIFIED-VM-ONLY') { $items += @{File="C:\Rustified\batch02\$($p.Id)\$($p.Asset)";Hash=$p.SHA256;Id=$p.Id} }
    }
    $payloadResults=foreach ($p in $items) {
        $actual=if (Test-Path -LiteralPath $p.File -PathType Leaf) {(Get-FileHash -LiteralPath $p.File -Algorithm SHA256).Hash}else{''}
        [pscustomobject]@{Id=$p.Id;Status=$(if ($actual -eq $p.Hash -and $actual){'PASS'}else{'FAIL'});SHA256=$actual}
    }
    $payloadResults | Format-Table -AutoSize
    "Payload verified: $(@($payloadResults | Where-Object Status -eq 'PASS').Count)/10; enumerated: $($items.Count)"
    '=== AUDIT COMPLETE; application runtime and OOBE observation separate ==='
} | Out-String -Width 240 | Tee-Object -FilePath $report
