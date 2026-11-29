# RustifiedLab admin gate. Runs as SYSTEM from an ADMIN-ONLY directory (C:\ProgramData\RustifiedLabGate). PowerShell 5.1.
# Only the verbs below exist. No free-form command, no shell string, no path outside C:\RustifiedLab, no reparse points.
[CmdletBinding()]
param([string]$ValidateOnly)
$ErrorActionPreference = 'Stop'
$Lab = 'C:\RustifiedLab'
$Cfg = if ($env:RLGATE_CONFIG) { $env:RLGATE_CONFIG } else { 'C:\ProgramData\RustifiedLabGate\config.json' }
$Inbox = "$Lab\gate\inbox"; $Outbox = "$Lab\gate\outbox"; $Work = "$Lab\gate\work"; $Log = "$Lab\logs\gate.log"

function Fail([string]$m) { throw [System.ArgumentException]$m }
function Test-Name([string]$v, [string]$re) { if ($null -eq $v -or $v -notmatch $re) { Fail "argument invalide" } $v }
function Get-LabPath([string]$p, [string]$sub) {
    if ([string]::IsNullOrWhiteSpace($p) -or $p.Length -gt 240 -or $p -match '[\x00-\x1f"|<>*?]' -or $p -match '\.\.') { Fail 'chemin invalide' }
    $full = [IO.Path]::GetFullPath($p); $root = "$Lab\$sub\"
    if (-not $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { Fail "chemin hors de $root" }
    $cur = $full
    while ($cur.Length -gt $Lab.Length) {          # refuse junctions/symlinks anywhere between the lab root and the target
        if (Test-Path -LiteralPath $cur) { if ((Get-Item -LiteralPath $cur -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { Fail 'lien symbolique refusé' } }
        $cur = Split-Path $cur -Parent
    }
    $full
}
function Get-LabVm([string]$n) {
    Test-Name $n '^RL-[A-Za-z0-9._-]{1,40}$' | Out-Null
    $vm = @(Get-VM -Name $n -ErrorAction Stop | Where-Object { $_.Name -ceq $n })
    if ($vm.Count -ne 1) { Fail 'VM introuvable' }; $vm[0]
}
# Validation returns only checked values + a human plan; it never touches Hyper-V/DISM. Execution is a separate switch.
function Resolve-Request([string]$json) {
    if ($json.Length -gt 4096) { Fail 'requête trop grande' }
    $r = $json | ConvertFrom-Json
    $id = Test-Name ([string]$r.id) '^[a-z0-9][a-z0-9-]{7,39}$'
    $a = $r.args; $v = [string]$r.verb; $x = @{ Id = $id; Verb = $v }
    switch ($v) {
        'vm-list'       { $x.Plan = 'Get-VM RL-*' }
        { $_ -in 'vm-status', 'vm-start', 'vm-stop' } { $x.Vm = Test-Name $a.vm '^RL-[A-Za-z0-9._-]{1,40}$'; $x.Plan = "$v $($x.Vm)" }
        { $_ -in 'vm-checkpoint', 'vm-restore' } { $x.Vm = Test-Name $a.vm '^RL-[A-Za-z0-9._-]{1,40}$'; $x.Name = Test-Name $a.name '^[A-Za-z0-9._-]{1,40}$'; $x.Plan = "$v $($x.Vm) $($x.Name)" }
        'dism-wiminfo'  { $x.Wim = Get-LabPath $a.wim 'images'; if ($x.Wim -notmatch '\.(wim|esd)$') { Fail 'extension' }; $x.Plan = "dism /Get-WimInfo $($x.Wim)" }
        'dism-mount'    { $x.Wim = Get-LabPath $a.wim 'images'; $x.Mount = Get-LabPath $a.mountdir 'mount'; $x.Index = [int](Test-Name ([string]$a.index) '^[0-9]{1,2}$')
                          if ($x.Wim -notmatch '\.(wim|esd)$') { Fail 'extension' }
                          if (Test-Path -LiteralPath $x.Mount) { if (-not (Test-Path -LiteralPath $x.Mount -PathType Container) -or @(Get-ChildItem -LiteralPath $x.Mount -Force).Count -ne 0) { Fail 'mountdir doit être vide' } } else { Fail 'mountdir doit exister' }
                          $x.Plan = "dism /Mount-Image /ReadOnly $($x.Wim) #$($x.Index) -> $($x.Mount)" }
        'dism-unmount'  { $x.Mount = Get-LabPath $a.mountdir 'mount'; $x.Plan = "dism /Unmount-Image /Discard $($x.Mount)" }
        default         { Fail 'verbe inconnu' }
    }
    $x
}
function Invoke-Action($x) {
    $dism = "$env:SystemRoot\System32\dism.exe"
    switch ($x.Verb) {
        'vm-list'       { Get-VM | Where-Object { $_.Name -like 'RL-*' } | Select-Object Name, State | Out-String }
        'vm-status'     { Get-LabVm $x.Vm | Select-Object Name, State, Uptime | Out-String }
        'vm-start'      { Start-VM -VM (Get-LabVm $x.Vm) -Confirm:$false; 'started' }
        'vm-stop'       { Stop-VM -VM (Get-LabVm $x.Vm) -Confirm:$false; 'stopped' }          # graceful only: no -TurnOff, no -Force
        'vm-checkpoint' { Checkpoint-VM -VM (Get-LabVm $x.Vm) -SnapshotName $x.Name -Confirm:$false; 'checkpoint created' }
        'vm-restore'    { Get-LabVm $x.Vm | Out-Null; Restore-VMCheckpoint -VMName $x.Vm -Name $x.Name -Confirm:$false; 'restored' }
        'dism-wiminfo'  { & $dism '/English' '/Get-WimInfo' "/WimFile:$($x.Wim)" 2>&1 | Out-String }
        'dism-mount'    { & $dism '/English' '/Mount-Image' "/ImageFile:$($x.Wim)" "/Index:$($x.Index)" "/MountDir:$($x.Mount)" '/ReadOnly' 2>&1 | Out-String }
        'dism-unmount'  { & $dism '/English' '/Unmount-Image' "/MountDir:$($x.Mount)" '/Discard' 2>&1 | Out-String }
    }
}
if ($ValidateOnly) {            # dry run: no Hyper-V, no DISM, no write; usable as a non-admin account
    try { $x = Resolve-Request (Get-Content -LiteralPath $ValidateOnly -Raw); "ACCEPTED $($x.Verb): $($x.Plan)"; exit 0 }
    catch { "REJECTED: $($_.Exception.Message)"; exit 3 }
}
# --- service loop (one pass per scheduled run) ---
$owner = (Get-Content -LiteralPath $Cfg -Raw | ConvertFrom-Json).allowedOwner
function Write-Log([string]$m) { Add-Content -LiteralPath $Log -Value ("{0} {1}" -f (Get-Date).ToUniversalTime().ToString('o'), $m) }
foreach ($f in (Get-ChildItem -LiteralPath $Inbox -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -First 5)) {
    $res = @{ file = $f.Name; status = 'rejected'; output = '' }
    $work = Join-Path $Work $f.Name
    try {
        Move-Item -LiteralPath $f.FullName -Destination $work -Force      # take it out of the user-writable inbox before reading
        $acl = Get-Acl -LiteralPath $work
        if ($acl.Owner -ne $owner) { Fail "propriétaire inattendu ($($acl.Owner))" }
        $x = Resolve-Request (Get-Content -LiteralPath $work -Raw)
        $res.id = $x.Id; $res.verb = $x.Verb; $res.plan = $x.Plan
        Write-Log "RUN id=$($x.Id) verb=$($x.Verb) plan=$($x.Plan)"
        $out = Invoke-Action $x
        $res.status = 'ok'; $res.output = ([string]$out).Substring(0, [Math]::Min(20000, ([string]$out).Length))
    } catch { $res.status = if ($res.status -eq 'ok') { 'ok' } else { 'rejected_or_failed' }; $res.output = $_.Exception.Message }
    $name = if ($res.id) { $res.id } else { [IO.Path]::GetFileNameWithoutExtension($f.Name) -replace '[^A-Za-z0-9-]', '_' }
    ($res | ConvertTo-Json -Depth 4) | Set-Content -LiteralPath "$Outbox\$name.json" -Encoding UTF8
    Remove-Item -LiteralPath $work -Force -ErrorAction SilentlyContinue
    Write-Log "DONE file=$($f.Name) status=$($res.status)"
}
