#!/usr/bin/env bash
# Coordinator only. Usage: ctx-pack.sh <id> <commit,commit|-> <file...>   (decisions on stdin)
# Writes handoff/<id>.md + handoff/<id>.sha256 (sha256 of the .md and of each listed file). Commit them yourself.
set -euo pipefail
id=${1:?id}; commits=${2:?commits or -}; shift 2
[[ $id =~ ^[a-z0-9][a-z0-9._-]{2,60}$ ]] || { echo "id invalide" >&2; exit 2; }
root=$(git rev-parse --show-toplevel); cd "$root"
md=handoff/$id.md; sum=handoff/$id.sha256
{ echo "# Handoff $id"; echo "created_utc: $(date -u +%FT%TZ)"; echo "base_commit: $(git rev-parse HEAD)"
  echo "commits: $commits"; echo "files:"; for f in "$@"; do echo "  - $f"; done; echo; echo "## Decisions"; cat; } > "$md"
{ sha256sum "$md"; for f in "$@"; do [[ -f $f ]] || { echo "absent: $f" >&2; exit 3; }; sha256sum "$f"; done; } > "$sum"
echo "packed $md ($(wc -l < "$sum") sha256 entries)"
