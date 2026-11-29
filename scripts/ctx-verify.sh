#!/usr/bin/env bash
# Read-only. Usage: ctx-verify.sh <id>. Exit 0 only if every sha256 matches and every listed commit exists.
set -euo pipefail
id=${1:?id}; root=$(git rev-parse --show-toplevel); cd "$root"
sha256sum --check --strict --quiet "handoff/$id.sha256" || { echo "CONTEXT INVALID: sha256" >&2; exit 1; }
c=$(sed -n 's/^commits: //p' "handoff/$id.md")
if [[ $c != "-" ]]; then IFS=, read -ra arr <<<"$c"; for x in "${arr[@]}"; do git cat-file -e "${x}^{commit}" 2>/dev/null || { echo "CONTEXT INVALID: commit $x absent" >&2; exit 1; }; done; fi
echo "CONTEXT OK: $id (base $(sed -n 's/^base_commit: //p' "handoff/$id.md" | cut -c1-12))"
