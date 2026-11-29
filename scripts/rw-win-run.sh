#!/usr/bin/env bash
# Run a PowerShell file on pc-principal as p21-exec (non-admin) and remove it. Usage: [RW_ARGS="-Name x"] rw-win-run.sh <local.ps1> [file-to-stage...]
set -euo pipefail
f=${1:?script.ps1}; shift || true; r="rw-$(basename "$f" .ps1)-$$.ps1"
scp -q "$f" "pc-principal:C:/P21Workspace/$r"; for a in "$@"; do scp -q "$a" "pc-principal:C:/P21Workspace/$(basename "$a")"; done
set +e; ssh pc-principal "powershell -NoProfile -ExecutionPolicy Bypass -File C:\\P21Workspace\\$r ${RW_ARGS:-}" </dev/null 2>&1 | tr -d '\r'; rc=${PIPESTATUS[0]}
ssh pc-principal "cmd /c del C:\\P21Workspace\\$r" </dev/null >/dev/null 2>&1; exit $rc
