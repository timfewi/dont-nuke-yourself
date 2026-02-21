#!/usr/bin/env bash
# minimal.sh — smallest possible guard: block the core footguns, allow everything else.
# No fast-allow logic, no jq fallback complexity. Drop this in if you want
# the simplest file to audit or understand.
set -euo pipefail

payload="$(cat)"

if echo "$payload" | grep -qiE \
  'git[[:space:]]+reset[[:space:]]+--hard|git[[:space:]]+clean[[:space:]]+-fd|git[[:space:]]+checkout[[:space:]]+--[[:space:]]|rm[[:space:]]+-rf[[:space:]]+/'
then
  printf '{"permissionDecision":"deny","permissionDecisionReason":"Blocked destructive command by repository hook policy."}\n'
  exit 0
fi

printf '{"permissionDecision":"allow"}\n'
