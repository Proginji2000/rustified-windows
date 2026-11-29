#!/usr/bin/env bash
# Coordinator only. Usage: new-agent-workspace.sh <name> [base-branch]
# One distinct registered Agent Workspace project per writing agent: ~/projects/rw-agent-<name>, branch agent/<name>.
set -euo pipefail
name=${1:?name}; base=${2:-main}
[[ $name =~ ^[a-z0-9]([a-z0-9-]{0,30})$ ]] || { echo "nom invalide" >&2; exit 2; }
main=$HOME/projects/rustified-windows; dir=$HOME/projects/rw-agent-$name
resolver=$HOME/projects/agent-workspace/scripts/aw-project-resolve.mjs
git -C "$main" rev-parse -q --verify "refs/heads/$base" >/dev/null || { echo "branche $base absente" >&2; exit 2; }
[[ -z $(git -C "$main" status --porcelain) ]] || { echo "main non propre: commite d'abord (handoff inclus)" >&2; exit 3; }
dry=$(cd "$HOME/projects" && node "$resolver" --cwd "$HOME/projects" --text "rw-agent-$name")
[[ $dry == *'"found":false'* && $dry == *"\"path\":\"$dir\""* ]] || { echo "résolveur: nom déjà pris ou chemin inattendu: $dry" >&2; exit 4; }
out=$(cd "$HOME/projects" && node "$resolver" --cwd "$HOME/projects" --text "rw-agent-$name" --register)
echo "$out" | head -1
# The resolver created an empty `git init` dir: swap it for a worktree at the same registered path (no symlink, no second registration).
[[ $(ls -A "$dir") == ".git" && -z $(git -C "$dir" rev-list --all 2>/dev/null) ]] || { echo "dossier inattendu: $dir" >&2; exit 4; }
rm -rf "$dir/.git" && rmdir "$dir"
git -C "$main" worktree add -q -b "agent/$name" "$dir" "$base"
echo "workspace: $dir (branch agent/$name @ $(git -C "$dir" rev-parse --short HEAD))"
