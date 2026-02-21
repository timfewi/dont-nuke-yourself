#!/usr/bin/env bash
# no_fast_allow.sh — same blocked patterns as the default, but every tool call
# goes through the full check. There is no read-only fast-allow bypass.
# Use this if you want every command to be evaluated uniformly, or if you are
# logging/auditing all tool invocations.
set -euo pipefail

allow() { printf '{"permissionDecision":"allow"}\n'; exit 0; }
deny()  { printf '{"permissionDecision":"deny","permissionDecisionReason":"%s"}\n' "$1"; exit 0; }

payload="$(cat)"

command_text=""

if command -v jq >/dev/null 2>&1; then
  command_text="$(echo "$payload" | jq -r '
    .tool_input.command //
    .tool_input.cmd //
    (try (
      if (.toolArgs | type) == "string"
      then (.toolArgs | fromjson | (.command // .cmd))
      else (.toolArgs | (.command // .cmd))
      end
    ) catch null) //
    .command //
    .cmd //
    ""
  ' 2>/dev/null || true)"
fi

[[ -z "$command_text" ]] && command_text="$payload"

echo "$command_text" | grep -qiE \
  'git[[:space:]]+reset[[:space:]]+--hard|git[[:space:]]+clean[[:space:]]+-fd|git[[:space:]]+checkout[[:space:]]+--[[:space:]]|rm[[:space:]]+-rf[[:space:]]+/' \
  && deny "Blocked destructive command by repository hook policy."

allow
