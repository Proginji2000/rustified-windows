# Client (p21-exec, non-admin). Usage: rl-request.ps1 -Verb vm-list [-Args @{vm='RL-test'}] [-TimeoutSec 90]
param([Parameter(Mandatory)][string]$Verb, [hashtable]$Args = @{}, [int]$TimeoutSec = 90)
$Lab = 'C:\RustifiedLab'; $id = 'req-' + [guid]::NewGuid().ToString('N').Substring(0, 16)
$tmp = "$Lab\gate\inbox\.$id.tmp"; $dst = "$Lab\gate\inbox\$id.json"
(@{ id = $id; verb = $Verb; args = $Args } | ConvertTo-Json -Depth 4 -Compress) | Set-Content -LiteralPath $tmp -Encoding UTF8
Rename-Item -LiteralPath $tmp -NewName "$id.json"            # atomic publish
$until = (Get-Date).AddSeconds($TimeoutSec)
while ((Get-Date) -lt $until) { if (Test-Path "$Lab\gate\outbox\$id.json") { Get-Content "$Lab\gate\outbox\$id.json" -Raw; exit 0 }; Start-Sleep 3 }
"TIMEOUT: gate not installed/running or request still queued ($id)"; exit 4
