# Interactive guest diagnostics via PowerShell Direct; no host app execution.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = 'C:\RustifiedLab'
$name = 'RUSTIFIED-DEV-01'
$vm = Get-VM -Name $name
if ([string]$vm.Id -ne 'dfef189d-0a12-4196-b70e-104c2cda041a' -or $vm.State -ne 'Running') { throw 'STOP: expected running Alpha 1 VM.' }
if (@(Get-VMNetworkAdapter -VMName $name | Where-Object SwitchName).Count -ne 0) { throw 'STOP: disconnect guest network first.' }
foreach ($p in @($root,"$root\reports")) {
    $i = Get-Item -LiteralPath $p
    if (-not $i.PSIsContainer -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "STOP: invalid lab directory $p" }
}
$id = 'gui-' + (Get-Date -Format yyyyMMdd-HHmmss) + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$local = Join-Path "$root\reports" $id
$guest = "C:\Rustified\diagnostics\$id"
$task = "Rustified-$id"
New-Item -ItemType Directory -Path $local | Out-Null
$guestScript = @'
param([string]$OutDir)
$ErrorActionPreference = 'Stop'
$report = Join-Path $OutDir 'summary.txt'
$done = Join-Path $OutDir 'complete.txt'
function Log([string]$Text) { Add-Content -LiteralPath $report -Value $Text -Encoding UTF8 }
$start = Get-Date
try {
    Log "=== SESSION ==="
    Log "Interactive process session: $((Get-Process -Id $PID).SessionId)"
    if ((Get-Process -Id $PID).SessionId -eq 0) { throw 'Not an interactive session.' }
    Log ((Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,VideoProcessor | Format-List | Out-String).Trim())
    Log "=== MSVC ==="
    Log ((Get-ChildItem "$env:windir\System32\vcruntime140*.dll" | Select-Object Name,@{N='Version';E={$_.VersionInfo.FileVersion}} | Format-Table -AutoSize | Out-String).Trim())
    $env:RUST_LOG = 'debug'
    $env:RUST_BACKTRACE = '1'
    $env:ALACRITTY_EXTRA_LOG_TARGETS = 'winit'
    $oldTemp = $env:TEMP
    $tests = @(
        @{Name='Oculante';Exe='C:\Rustified\oculante\oculante.exe';Hash='85BF65B56FAA3F353384A9CAFBCA83E969D73CF7D6D0E0C10E5CD85C0070A6D9';Args=''},
        @{Name='Alacritty';Exe='C:\Rustified\alacritty\Alacritty-v0.17.0-portable.exe';Hash='5AD70DDC5C2A2BFE84084A2C4C73558E9360914F035A902D7A69277BE7249F1F';Args='-vvv -o debug.persistent_logging=true'}
    )
    foreach ($t in $tests) {
        Log "=== $($t.Name) ==="
        try {
            if ((Get-FileHash -LiteralPath $t.Exe -Algorithm SHA256).Hash -ne $t.Hash) { throw 'Executable hash mismatch.' }
            $stdout = Join-Path $OutDir "$($t.Name)-stdout.txt"
            $stderr = Join-Path $OutDir "$($t.Name)-stderr.txt"
            $p = @{
                FilePath=$t.Exe
                WorkingDirectory=(Split-Path -Parent $t.Exe)
                RedirectStandardOutput=$stdout
                RedirectStandardError=$stderr
                PassThru=$true
            }
            if ($t.Args) { $p.ArgumentList=$t.Args }
            $proc = Start-Process @p
            Start-Sleep -Seconds 8
            $proc.Refresh()
            if ($proc.HasExited) {
                Log "EXIT CODE: $($proc.ExitCode)"
            } else {
                Log "RUNNING: PID $($proc.Id); window handle $($proc.MainWindowHandle). Visual check required."
            }
            foreach ($f in @($stdout,$stderr)) {
                if (Test-Path -LiteralPath $f) {
                    Log "=== $(Split-Path -Leaf $f) ==="
                    $lines = @(Get-Content -LiteralPath $f -Tail 80 -ErrorAction SilentlyContinue)
                    if ($lines.Count) { Log ($lines -join [Environment]::NewLine) } else { Log '(empty)' }
                }
            }
        } catch { Log "ERROR: $($_.Exception.Message)" }
    }
    Log '=== ALACRITTY LOGS ==='
    Get-ChildItem -LiteralPath $oldTemp -Filter 'Alacritty-*.log' -File -ErrorAction SilentlyContinue |
        Where-Object LastWriteTime -ge $start |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 2 |
        ForEach-Object {
            Log $_.Name
            Log ((Get-Content -LiteralPath $_.FullName -Tail 100 -ErrorAction SilentlyContinue) -join [Environment]::NewLine)
        }
    Log '=== APPLICATION EVENTS ==='
    $events = @(Get-WinEvent -FilterHashtable @{LogName='Application';StartTime=$start;Id=@(1000,1001,1002,1026)} -ErrorAction SilentlyContinue |
        Where-Object Message -match 'oculante|alacritty' | Select-Object -First 6 TimeCreated,Id,Message)
    if ($events.Count) { Log ($events | Format-List | Out-String) } else { Log '(no matching events)' }
    'COMPLETE' | Set-Content -LiteralPath $done -Encoding ascii
} catch {
    Log "FATAL: $($_.Exception.Message)"
    'FAILED' | Set-Content -LiteralPath $done -Encoding ascii
    exit 1
}
'@
$credential = Get-Credential -Message 'Local administrator account of the VM'
$session = New-PSSession -VMName $name -Credential $credential
$registered = $false
try {
    $account = Invoke-Command -Session $session -ArgumentList $guest,$guestScript -ScriptBlock {
        param($dir,$script)
        $ErrorActionPreference='Stop'
        $os = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        if ($os.EditionID -ne 'ProfessionalWorkstation' -or $os.CurrentBuild -ne '26300' -or -not (Test-Path -LiteralPath 'C:\Rustified\manifest.json')) { throw 'STOP: unexpected guest.' }
        $users = @(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Where-Object SessionId -gt 0 | ForEach-Object {
            $owner = Invoke-CimMethod -InputObject $_ -MethodName GetOwner
            if ($owner.ReturnValue -eq 0) { "$($owner.Domain)\$($owner.User)" }
        } | Sort-Object -Unique)
        if ($users.Count -ne 1) { throw 'STOP: exactly one interactive Explorer user required.' }
        $base = 'C:\Rustified\diagnostics'
        if (-not (Test-Path -LiteralPath $base)) { New-Item -ItemType Directory -Path $base | Out-Null }
        foreach ($p in @('C:\Rustified',$base)) {
            if ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'STOP: guest directory is a reparse point.' }
        }
        New-Item -ItemType Directory -Path $dir | Out-Null
        Set-Content -LiteralPath "$dir\probe.ps1" -Value $script -Encoding UTF8
        $acl = Get-Acl -LiteralPath $dir
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($users[0],'Modify','ContainerInherit,ObjectInherit','None','Allow')
        $acl.SetAccessRule($rule)
        Set-Acl -LiteralPath $dir -AclObject $acl
        $users[0]
    }
    Invoke-Command -Session $session -ArgumentList $guest,$task,$account -ScriptBlock {
        param($dir,$taskName,$user)
        $ErrorActionPreference='Stop'
        $exe = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
        $args = '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + "$dir\probe.ps1" + '" -OutDir "' + $dir + '"'
        $action = New-ScheduledTaskAction -Execute $exe -Argument $args
        $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 3)
        Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -ErrorAction Stop | Out-Null
    }
    $registered = $true
    Invoke-Command -Session $session -ArgumentList $task -ScriptBlock { param($t) Start-ScheduledTask -TaskName $t }
    Write-Host '=== GUI TEST RUNNING IN GUEST ==='
    $completed = $false
    for ($i=0; $i -lt 40; $i++) {
        Start-Sleep -Seconds 2
        $completed = Invoke-Command -Session $session -ArgumentList $guest -ScriptBlock { param($d) Test-Path -LiteralPath "$d\complete.txt" }
        if ($completed) { break }
    }
    foreach ($file in @('summary.txt','complete.txt','Oculante-stdout.txt','Oculante-stderr.txt','Alacritty-stdout.txt','Alacritty-stderr.txt')) {
        $exists = Invoke-Command -Session $session -ArgumentList "$guest\$file" -ScriptBlock { param($p) Test-Path -LiteralPath $p -PathType Leaf }
        if ($exists) { Copy-Item -FromSession $session -LiteralPath "$guest\$file" -Destination (Join-Path $local $file) }
    }
    if (Test-Path -LiteralPath "$local\summary.txt") { Get-Content -LiteralPath "$local\summary.txt" }
    Write-Host "Report directory: $local"
    if (-not $completed) { throw 'PARTIAL: interactive task timed out; inspect saved report.' }
    if ((Get-Content -LiteralPath "$local\complete.txt") -ne 'COMPLETE') { throw 'PARTIAL: probe failed; inspect report.' }
    Write-Host '=== DIAGNOSTIC COLLECTED ==='
} finally {
    try {
        if ($registered) {
            Invoke-Command -Session $session -ArgumentList $task -ScriptBlock {
                param($t)
                if ((Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue).State -eq 'Running') { Stop-ScheduledTask -TaskName $t }
                Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction SilentlyContinue
            }
        }
    } finally { Remove-PSSession $session }
}
