#!/usr/bin/env bash
# Symlink skills into each agent CLI's user-level skills directory found on
# this machine. Symlinks, not copies: edit once, every client sees it.
#
#   install.sh [GROUP...]                       install groups to all found clients
#   install.sh --target CLIENT [GROUP...]       install only to CLIENT (repeatable or comma-separated)
#   install.sh --uninstall [GROUP...]           remove repo symlinks (all, or only GROUP's) from all clients
#   install.sh --target CLIENT --uninstall      remove repo symlinks only from CLIENT
#   install.sh --targets                        list supported client targets and status
#   install.sh --list [GROUP...]                show skills that would be installed
#
# With no GROUP, install is a full resync: every repo symlink is removed first,
# so skills deleted from the repo disappear. With GROUP(s), only those groups'
# symlinks are refreshed; other groups' links are never touched.
#
# Repo layout is skills/<group>/<name>/SKILL.md. Clients scan one flat level
# (or one category level in Hermes), so every skill is flattened to
# <client-dir>/<name>. Names are globally unique (enforced by `just check`),
# so groups never collide.
#
# Targets:
#   agents       ~/.agents/skills                  Codex CLI, Kimi Code CLI (shared)
#   claude       ~/.claude/skills                  Claude Code
#   gemini       ~/.gemini/skills                  Gemini CLI (also read by agy CLI)
#   codex        ~/.codex/skills                   older Codex builds
#   antigravity  ~/.gemini/config/skills           Antigravity App, IDE, and CLI (shared)
#   agy          ~/.gemini/antigravity-cli/skills  Antigravity CLI (agy)
#   hermes       ~/.hermes/skills/personal         Hermes Agent ('personal' category)
#
# Alternative on a machine without this repo: `npx skills add <owner>/skills`.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PY="$ROOT/scripts/skills.py"

# name|install_dir|probe_dir|prune_empty_on_uninstall
TARGETS=(
  "agents|$HOME/.agents/skills|$HOME/.agents|0"
  "claude|$HOME/.claude/skills|$HOME/.claude|0"
  "gemini|$HOME/.gemini/skills|$HOME/.gemini|0"
  "codex|$HOME/.codex/skills|$HOME/.codex|0"
  "antigravity|$HOME/.gemini/config/skills|$HOME/.gemini/config|0"
  "agy|$HOME/.gemini/antigravity-cli/skills|$HOME/.gemini/antigravity-cli|0"
  "hermes|$HOME/.hermes/skills/personal|$HOME/.hermes|1"
)

target_names() {
  local entry name
  for entry in "${TARGETS[@]}"; do
    IFS='|' read -r name _ _ _ <<< "$entry"
    printf '%s ' "$name"
  done
}

find_target() {
  local want="$1" entry name
  for entry in "${TARGETS[@]}"; do
    IFS='|' read -r name _ _ _ <<< "$entry"
    if [[ "$name" == "$want" ]]; then echo "$entry"; return 0; fi
  done
  return 1
}

list_targets() {
  local entry name dir probe status display
  for entry in "${TARGETS[@]}"; do
    IFS='|' read -r name dir probe _ <<< "$entry"
    if [[ -d "$probe" ]]; then status="found"; else status="absent"; fi
    display="~${dir#"$HOME"}"
    printf '%-13s %-36s %s\n' "$name" "$display" "$status"
  done
}

selected() {
  if (( $# == 0 )); then python3 "$PY" list --paths; return; fi
  local g
  for g in "$@"; do python3 "$PY" list --group "$g" --paths; done
}

# Remove repo symlinks whose target is under one of the given prefixes
# (default: the whole repo). Real directories and foreign links are never touched.
uninstall() {
  local entry d prune l t pfx
  local prefixes=("$@")
  (( ${#prefixes[@]} )) || prefixes=("$ROOT/")
  for entry in "${ACTIVE_TARGETS[@]}"; do
    IFS='|' read -r _ d _ prune <<< "$entry"
    [[ -d "$d" ]] || continue
    for l in "$d"/*; do
      # `if`, not `&&`: a false test on the last entry would make the function
      # return 1 and trip `set -e` at the call site.
      [[ -L "$l" ]] || continue
      t="$(readlink "$l")"
      for pfx in "${prefixes[@]}"; do
        if [[ "$t" == "$pfx"* ]]; then rm "$l"; echo "rm     $l"; break; fi
      done
    done
    if [[ "$prune" == "1" ]]; then rmdir "$d" 2>/dev/null || true; fi
  done
}

ACTION="install"
REQ_TARGETS=()
SKILL_GROUPS=()

while (( $# > 0 )); do
  case "$1" in
    --uninstall|uninstall) ACTION="uninstall"; shift ;;
    --list|list)           ACTION="list"; shift ;;
    --targets|targets)     ACTION="targets"; shift ;;
    --help|-h)             sed -n '2,30p' "$0"; exit ;;
    -t|--target)
      (( $# >= 2 )) || { echo "missing argument for $1" >&2; exit 1; }
      IFS=',' read -r -a _parts <<< "$2"
      REQ_TARGETS+=("${_parts[@]}")
      shift 2
      ;;
    --target=*)
      IFS=',' read -r -a _parts <<< "${1#*=}"
      REQ_TARGETS+=("${_parts[@]}")
      shift
      ;;
    -*)
      echo "unknown option: $1 (try --help)" >&2
      exit 1
      ;;
    *)
      SKILL_GROUPS+=("$1"); shift ;;
  esac
done

case "$ACTION" in
  targets) list_targets; exit ;;
  list)    selected ${SKILL_GROUPS[@]+"${SKILL_GROUPS[@]}"}; exit ;;
esac

ACTIVE_TARGETS=()
if (( ${#REQ_TARGETS[@]} == 0 )); then
  ACTIVE_TARGETS=("${TARGETS[@]}")
else
  for req in "${REQ_TARGETS[@]}"; do
    entry="$(find_target "$req")" || {
      echo "unknown target: $req (valid: $(target_names))" >&2
      exit 1
    }
    ACTIVE_TARGETS+=("$entry")
  done
fi

# Link-target prefixes for the selected groups (empty = whole repo).
GROUP_PREFIXES=()
for g in ${SKILL_GROUPS[@]+"${SKILL_GROUPS[@]}"}; do GROUP_PREFIXES+=("$ROOT/skills/$g/"); done

if [[ "$ACTION" == "uninstall" ]]; then
  uninstall ${GROUP_PREFIXES[@]+"${GROUP_PREFIXES[@]}"}
  exit
fi

# Refresh only what is being installed: the whole repo with no groups (so
# deleted skills are pruned), otherwise just the named groups' links.
uninstall ${GROUP_PREFIXES[@]+"${GROUP_PREFIXES[@]}"} >/dev/null

PATHS=(); while IFS= read -r p; do PATHS+=("$p"); done < <(selected ${SKILL_GROUPS[@]+"${SKILL_GROUPS[@]}"})
group_suffix=""
if (( ${#SKILL_GROUPS[@]} )); then group_suffix=" from groups: ${SKILL_GROUPS[*]}"; fi
(( ${#PATHS[@]} )) || { echo "no skills matched:${group_suffix:- (all)}" >&2; exit 1; }

installed_targets=0
for entry in "${ACTIVE_TARGETS[@]}"; do
  IFS='|' read -r _ d probe _ <<< "$entry"
  [[ -d "$probe" ]] || { echo "skip   $d  ($probe absent)"; continue; }
  mkdir -p "$d"
  for s in "${PATHS[@]}"; do
    n="$(basename "$s")"
    if [[ -e "$d/$n" && ! -L "$d/$n" ]]; then echo "KEEP   $d/$n  (real dir exists)"; continue; fi
    ln -sfn "$s" "$d/$n"; echo "link   $d/$n"
  done
  installed_targets=$((installed_targets + 1))
done
echo "installed ${#PATHS[@]} skill(s) into $installed_targets target(s)${group_suffix}"
