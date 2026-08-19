#!/usr/bin/env bash

set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CODEX_HOME_DIR="${CODEX_HOME:-$HOME/.codex}"
AGENTS_HOME_DIR="${AGENTS_HOME:-$HOME/.agents}"
FORCE=false

for argument in "$@"; do
  case "$argument" in
    --force) FORCE=true ;;
    -h|--help)
      printf 'Usage: %s [--force]\n' "$0"
      exit 0
      ;;
    *) printf 'Unknown argument: %s\n' "$argument" >&2; exit 2 ;;
  esac
done

copy_tree() {
  local source="$1" destination="$2"
  if [ -e "$destination" ] && [ "$FORCE" != true ]; then
    printf 'Refusing to overwrite %s; rerun with --force after reviewing it.\n' "$destination" >&2
    return 1
  fi
  mkdir -p "$destination"
  rsync -a "$source/" "$destination/"
}

mkdir -p "$CODEX_HOME_DIR" "$AGENTS_HOME_DIR"
copy_tree "$ROOT/agents" "$CODEX_HOME_DIR/agents"
copy_tree "$ROOT/skills" "$AGENTS_HOME_DIR/skills"

if [ ! -f "$CODEX_HOME_DIR/config.toml" ]; then
  cp "$ROOT/config/config.toml.example" "$CODEX_HOME_DIR/config.toml"
fi
if [ ! -f "$CODEX_HOME_DIR/hooks.json" ]; then
  cp "$ROOT/config/hooks.json.example" "$CODEX_HOME_DIR/hooks.json"
fi
if [ ! -f "$CODEX_HOME_DIR/AGENTS.md" ]; then
  cp "$ROOT/AGENTS.md" "$CODEX_HOME_DIR/AGENTS.md"
fi

printf 'Installed curated agents and skills. Restart Codex to reload them.\n'
