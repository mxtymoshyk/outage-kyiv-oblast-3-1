#!/usr/bin/env bash
# Keeps the bot's files (state.json, outage.ics) in the branch `data`, as one commit that every
# run replaces, so main's history stays about the code.
#   state_sync.sh load   take the files from `data` (from main while `data` doesn't exist)
#   state_sync.sh save   put them into `data`; copy them to main only when the schedule changed,
#                        because calendars and other readers still use the main addresses
set -euo pipefail
FILES=(state.json outage.ics)
BRANCH=data

retry() {
  local i
  for i in 1 2 3; do
    "$@" && return 0
    sleep "$((i * ${RETRY_S:-3}))"
  done
  return 1
}

data_exists() {   # 0 = yes, 1 = no; a network error stops the run (old state would repeat messages)
  local out
  out=$(retry git ls-remote origin "refs/heads/$BRANCH") || { echo "::error::cannot reach origin"; exit 1; }
  [ -n "$out" ]
}

load() {
  data_exists || { echo "no branch $BRANCH yet, using main"; return 0; }
  retry git fetch -q --depth=1 origin "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH"
  local f
  for f in "${FILES[@]}"; do
    git show "origin/$BRANCH:$f" > "$f.tmp"
    mv "$f.tmp" "$f"
  done
}

save_data() {
  local index tree commit
  index=$(mktemp -u)
  GIT_INDEX_FILE=$index git add -f "${FILES[@]}" || return 1
  tree=$(GIT_INDEX_FILE=$index git write-tree) || return 1
  rm -f "$index"
  if [ "$tree" = "$(git rev-parse -q --verify "origin/$BRANCH^{tree}" || true)" ]; then
    return 0
  fi
  commit=$(git commit-tree "$tree" -m "state: update [skip ci]") || return 1
  retry git push -q --force origin "$commit:refs/heads/$BRANCH"
}

same_schedule() {   # is main's copy still right for its readers?
  git diff --quiet HEAD -- outage.ics || return 1
  git show HEAD:state.json | python3 -c '
import json, sys
new = json.load(open("state.json", encoding="utf-8"))
sys.exit(json.load(sys.stdin).get("cal") != new.get("cal"))'
}

save_main() {
  same_schedule && return 0
  git add "${FILES[@]}"
  git commit -q -m "schedule: update [skip ci]"
  retry sh -c 'git pull -q --rebase origin main && git push -q origin HEAD:main'
}

save() {
  git config user.name  "outage-bot"
  git config user.email "outage-bot@users.noreply.github.com"
  local rc=0
  save_data || { echo "::error::state not saved to $BRANCH"; rc=1; }
  save_main || { echo "::error::schedule not copied to main"; rc=1; }
  return "$rc"
}

case "${1:-}" in
  load|save) "$1" ;;
  *) echo "usage: $0 load|save" >&2; exit 2 ;;
esac
