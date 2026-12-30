#!/usr/bin/env bash
# Tests for install.sh. Every run uses a throwaway HOME, so a real home
# directory is never touched.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER="$ROOT/install.sh"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/codex-starter-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

FAILURES=0
PASSES=0

# install.sh uses rsync. If this machine has none, stand in a minimal
# `rsync -a SRC/ DST/` so the installer's conflict logic can still be tested.
if ! command -v rsync >/dev/null 2>&1; then
  mkdir -p "$WORK/bin"
  cat > "$WORK/bin/rsync" <<'SHIM'
#!/usr/bin/env bash
set -euo pipefail
[ "$1" = "-a" ] || { printf 'rsync shim: only -a is supported\n' >&2; exit 2; }
cp -a "$2." "$3"
SHIM
  chmod +x "$WORK/bin/rsync"
  PATH="$WORK/bin:$PATH"
  printf 'note: rsync not found; using a cp -a stand-in for these tests\n'
fi

pass() { PASSES=$((PASSES + 1)); printf 'ok   %s\n' "$1"; }
fail() { FAILURES=$((FAILURES + 1)); printf 'FAIL %s\n' "$1"; }

check() {
  local description="$1"
  shift
  if "$@"; then pass "$description"; else fail "$description"; fi
}

new_home() {
  local home
  home="$(mktemp -d "$WORK/home.XXXXXX")"
  printf '%s\n' "$home"
}

# Run the installer against a temporary HOME. Sets STATUS and OUTPUT.
run_install() {
  local home="$1"
  shift
  case "$home" in
    "$WORK"/*) ;;
    *) printf 'refusing to run install.sh outside the test directory: %s\n' "$home" >&2; exit 2 ;;
  esac
  set +e
  OUTPUT="$(env -u CODEX_HOME -u AGENTS_HOME HOME="$home" PATH="$PATH" bash "$INSTALLER" "$@" 2>&1)"
  STATUS=$?
  set -e
}

snapshot() {
  (cd "$1" && find . -print | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort)
}

contains() { printf '%s' "$OUTPUT" | grep -Fq -- "$1"; }
lacks() { ! contains "$1"; }
missing() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
same_tree() { diff -r "$1" "$2" >/dev/null; }
same_file() { cmp -s "$1" "$2"; }

# Every file in the first tree is in the second, unchanged; the second may
# also hold extra entries.
covers_tree() {
  local source="$1" destination="$2" file
  while IFS= read -r file; do
    cmp -s "$source/$file" "$destination/$file" || return 1
  done < <(cd "$source" && find . -type f)
}

test_clean_install() {
  local home
  home="$(new_home)"
  run_install "$home"
  check "clean install exits 0" [ "$STATUS" -eq 0 ]
  check "clean install copies agents" same_tree "$ROOT/agents" "$home/.codex/agents"
  check "clean install copies skills" same_tree "$ROOT/skills" "$home/.agents/skills"
  check "clean install writes config.toml" same_file "$ROOT/config/config.toml.example" "$home/.codex/config.toml"
  check "clean install writes hooks.json" same_file "$ROOT/config/hooks.json.example" "$home/.codex/hooks.json"
  check "clean install writes AGENTS.md" same_file "$ROOT/AGENTS.md" "$home/.codex/AGENTS.md"
}

test_skills_conflict() {
  local home before
  home="$(new_home)"
  mkdir -p "$home/.agents/skills/my-skill"
  printf 'mine\n' > "$home/.agents/skills/my-skill/SKILL.md"
  before="$(snapshot "$home")"
  run_install "$home"
  check "skills conflict exits 1" [ "$STATUS" -eq 1 ]
  check "skills conflict names the skills directory" contains "$home/.agents/skills"
  check "skills conflict does not name the agents directory" lacks "$home/.codex/agents"
  check "skills conflict writes nothing" [ "$before" = "$(snapshot "$home")" ]
  check "skills conflict creates no ~/.codex" missing "$home/.codex"

  # The original bug: a second run used to fail on the agents directory the
  # first run had left behind. It must report the same single conflict.
  run_install "$home"
  check "skills conflict rerun still exits 1" [ "$STATUS" -eq 1 ]
  check "skills conflict rerun still names only skills" lacks "$home/.codex/agents"
  check "skills conflict rerun still writes nothing" [ "$before" = "$(snapshot "$home")" ]
}

test_agents_conflict() {
  local home before
  home="$(new_home)"
  mkdir -p "$home/.codex/agents"
  printf 'mine\n' > "$home/.codex/agents/mine.toml"
  before="$(snapshot "$home")"
  run_install "$home"
  check "agents conflict exits 1" [ "$STATUS" -eq 1 ]
  check "agents conflict names the agents directory" contains "$home/.codex/agents"
  check "agents conflict does not name the skills directory" lacks "$home/.agents/skills"
  check "agents conflict writes nothing" [ "$before" = "$(snapshot "$home")" ]
  check "agents conflict creates no ~/.agents" missing "$home/.agents"
  check "agents conflict writes no config.toml" missing "$home/.codex/config.toml"
}

test_both_conflicts_reported_together() {
  local home before
  home="$(new_home)"
  mkdir -p "$home/.codex/agents" "$home/.agents/skills"
  before="$(snapshot "$home")"
  run_install "$home"
  check "two conflicts exit 1" [ "$STATUS" -eq 1 ]
  check "two conflicts name the agents directory" contains "$home/.codex/agents"
  check "two conflicts name the skills directory" contains "$home/.agents/skills"
  check "two conflicts print one refusal" [ "$(printf '%s\n' "$OUTPUT" | grep -c 'Refusing to overwrite')" -eq 1 ]
  check "two conflicts write nothing" [ "$before" = "$(snapshot "$home")" ]
}

test_force() {
  local home
  home="$(new_home)"
  mkdir -p "$home/.codex/agents" "$home/.agents/skills/my-skill"
  printf 'mine\n' > "$home/.agents/skills/my-skill/SKILL.md"
  printf 'my config\n' > "$home/.codex/config.toml"
  run_install "$home" --force
  check "--force exits 0" [ "$STATUS" -eq 0 ]
  check "--force copies agents" same_tree "$ROOT/agents" "$home/.codex/agents"
  check "--force copies every skill" covers_tree "$ROOT/skills" "$home/.agents/skills"
  check "--force keeps a skill that is not in the repo" [ -f "$home/.agents/skills/my-skill/SKILL.md" ]
  check "--force keeps an existing config.toml" [ "$(cat "$home/.codex/config.toml")" = "my config" ]
  check "--force writes a missing hooks.json" same_file "$ROOT/config/hooks.json.example" "$home/.codex/hooks.json"
  check "--force writes a missing AGENTS.md" same_file "$ROOT/AGENTS.md" "$home/.codex/AGENTS.md"
}

test_clean_install
test_skills_conflict
test_agents_conflict
test_both_conflicts_reported_together
test_force

printf '\n%d passed, %d failed\n' "$PASSES" "$FAILURES"
[ "$FAILURES" -eq 0 ]
