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

AGENTS_DESTINATION="$CODEX_HOME_DIR/agents"
SKILLS_DESTINATION="$AGENTS_HOME_DIR/skills"

# Check every destination before writing anything, so a conflict never leaves
# a half-finished install behind.
if [ "$FORCE" != true ]; then
  conflicts=()
  for destination in "$AGENTS_DESTINATION" "$SKILLS_DESTINATION"; do
    if [ -e "$destination" ] || [ -L "$destination" ]; then
      conflicts+=("$destination")
    fi
  done
  if [ "${#conflicts[@]}" -gt 0 ]; then
    printf 'Refusing to overwrite existing paths; nothing was installed. Rerun with --force after reviewing them:\n' >&2
    for destination in "${conflicts[@]}"; do
      printf '  %s\n' "$destination" >&2
    done
    exit 1
  fi
fi

copy_tree() {
  local source="$1" destination="$2"
  mkdir -p "$destination"
  rsync -a "$source/" "$destination/"
}

mkdir -p "$CODEX_HOME_DIR" "$AGENTS_HOME_DIR"
copy_tree "$ROOT/agents" "$AGENTS_DESTINATION"
copy_tree "$ROOT/skills" "$SKILLS_DESTINATION"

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
