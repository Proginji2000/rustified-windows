# Runs on pc-principal as p21-exec. Usage (via rw-win-run.sh): win-build.ps1 stages nothing itself; expects C:\P21Workspace\<Name>.zip
param([Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9._-]{1,40}$')][string]$Name, [switch]$Run)
$env:Path = "$env:USERPROFILE\.cargo\bin;$env:Path"
$w = "C:\P21Workspace\build-$Name"; if (Test-Path $w) { Remove-Item -Recurse -Force $w }
Expand-Archive "C:\P21Workspace\$Name.zip" -DestinationPath $w; Set-Location $w
cmd /c "cargo test 2>&1"; $t = $LASTEXITCODE
cmd /c "cargo build --release 2>&1" | Select-Object -Last 3; $b = $LASTEXITCODE
"RESULT test=$t build=$b rustc=$((rustc --version))"
Get-ChildItem "$w\target\release\*.exe" -ErrorAction SilentlyContinue | ForEach-Object { "ARTIFACT $($_.Name) sha256=$((Get-FileHash $_.FullName).Hash)" }
Set-Location C:\P21Workspace; Remove-Item -Recurse -Force $w, "C:\P21Workspace\$Name.zip"; exit ([int]($t -ne 0 -or $b -ne 0))
