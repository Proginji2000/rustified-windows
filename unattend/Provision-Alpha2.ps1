# Alpha 2 private guest provisioning, specialize pass only.
[CmdletBinding()]
param([switch]$Setup)
$ErrorActionPreference='Stop'
if (-not $Setup -or [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne 'S-1-5-18') { throw 'STOP: setup SYSTEM context required.' }
$root=Join-Path $env:SystemDrive 'Rustified'
$os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$cs=Get-CimInstance Win32_ComputerSystem
if ($PSScriptRoot -ne $root -or $os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or $cs.Model -ne 'Virtual Machine' -or -not (Test-Path -LiteralPath "$root\ALPHA2-VM-ONLY.txt")) { throw 'STOP: Alpha 2 disposable Hyper-V guest required.' }
$log=Join-Path $root 'alpha2-provision.log'
function Log($s) { Add-Content -LiteralPath $log -Value $s -Encoding UTF8 }
function Dword($key,$name,$value) {
    $out=& "$env:windir\System32\reg.exe" add $key /v $name /t REG_DWORD /d $value /f 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Failed $key $name" }
    Log "$key $name=$value"
}
try {
    Log 'START'
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'NoLocalPasswordResetQuestions' 1
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 1
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\FindMyDevice' 'AllowFindMyDevice' 0
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 1
    Dword 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput' 'AllowLinguisticDataCollection' 0
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization' 0
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1
    foreach ($n in @('EnableActivityFeed','PublishUserActivities','UploadUserActivities')) { Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' $n 0 }
    $defaultHive=Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
    & "$env:windir\System32\reg.exe" load HKU\RustifiedAlpha2Default $defaultHive | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Cannot load default user hive.' }
    try {
        Dword 'HKU\RustifiedAlpha2Default\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1
        Dword 'HKU\RustifiedAlpha2Default\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
        foreach ($n in @('RestrictImplicitTextCollection','RestrictImplicitInkCollection')) { Dword 'HKU\RustifiedAlpha2Default\Software\Microsoft\InputPersonalization' $n 1 }
        Dword 'HKU\RustifiedAlpha2Default\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
        # Best-effort version-dependent preferences; effective state checked in guest.
        foreach ($n in @('SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-310093Enabled','SoftLandingEnabled','SilentInstalledAppsEnabled')) { Dword 'HKU\RustifiedAlpha2Default\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n 0 }
    } finally {
        & "$env:windir\System32\reg.exe" unload HKU\RustifiedAlpha2Default | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Cannot unload default user hive.' }
    }
    $lock=Get-Content -LiteralPath "$root\dependencies\dependency.lock.json" -Raw | ConvertFrom-Json
    $exe=Join-Path $root 'dependencies\vc_redist.x64.exe'
    if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $lock.SHA256) { throw 'Runtime hash mismatch.' }
    $sig=Get-AuthenticodeSignature -LiteralPath $exe
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Microsoft Corporation(?:,|$)') { throw 'Runtime signature not valid.' }
    $p=Start-Process -FilePath $exe -ArgumentList ('/install /quiet /norestart /log "' + "$root\vc-redist-install.log" + '"') -Wait -PassThru
    Log "MSVC exit=$($p.ExitCode)"
    if ($p.ExitCode -notin @(0,3010,1641) -or -not (Test-Path -LiteralPath "$env:windir\System32\vcruntime140.dll")) { throw 'MSVC installation not verified.' }
    # Hide the privacy experience only after applying settings.
    Dword 'HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE' 'DisablePrivacyExperience' 1
    Log 'PROVISIONING-COMPLETE; effective settings and security require guest audit'
} catch {
    Log "FAILED: $($_.Exception.Message)"
    exit 1
}
