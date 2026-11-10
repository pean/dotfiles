#!/usr/bin/env bash
# Kill throwaway Rex sessions: an auto-generated label (e.g. "still-summit"),
# exactly one pane, and that pane idle at a shell prompt.
# Usage: rex-prune-sessions.sh [-n|--dry-run] [--keep LABEL]...
# Always keeps $REX_SESSION (the session this runs from) and any --keep labels.
set -euo pipefail

dry_run=0
keep=()
while [ $# -gt 0 ]; do
  case "$1" in
    -n|--dry-run) dry_run=1 ;;
    --keep) keep+=("$2"); shift ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
  shift
done

# Rex names new sessions adjective-noun. Anything else was named by you or twine.
auto_label='^[a-z]+-[a-z]+$'
shells='^-?(fish|zsh|bash|sh|login)$'

is_throwaway() {
  local sid="$1" blocks proc fg
  blocks=$(rex block ls -s "$sid" -q --short=false)
  [ "$(wc -l <<<"$blocks" | tr -d ' ')" = 1 ] || return 1
  proc=$(rex block call -s "$sid" -b "$blocks" process 2>/dev/null) || return 1  # non-terminal block
  fg=$(jq -r '.foreground.argv0 // .foreground.name // ""' <<<"$proc")
  [[ "$fg" =~ $shells ]]
}

pruned=0
while IFS=$'\t' read -r sid label; do
  [ "$sid" = "${REX_SESSION:-}" ] && continue
  [[ "$label" =~ $auto_label ]] || continue
  for k in "${keep[@]+"${keep[@]}"}"; do [ "$label" = "$k" ] && continue 2; done
  is_throwaway "$sid" || continue
  if [ "$dry_run" = 1 ]; then
    echo "would kill: $label"
  else
    rex kill "$sid" && echo "killed: $label"
  fi
  pruned=$((pruned + 1))
done < <(rex ls --json | jq -r '.sessions[] | [.session_id, .label] | @tsv')

echo "$pruned session(s)"
