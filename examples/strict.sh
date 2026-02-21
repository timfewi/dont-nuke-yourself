#!/usr/bin/env bash
# strict.sh — extended blocklist for high-stakes environments
# Blocks everything in the default script plus force-push, DROP TABLE,
# TRUNCATE, and a handful of other footguns.
set -euo pipefail

allow() { printf '{"permissionDecision":"allow"}\n'; exit 0; }
deny()  { printf '{"permissionDecision":"deny","permissionDecisionReason":"%s"}\n' "$1"; exit 0; }

payload="$(cat)"

tool_name=""
command_text=""

if command -v jq >/dev/null 2>&1; then
  tool_name="$(echo "$payload" | jq -r '.toolName // .tool_name // ""' 2>/dev/null || true)"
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

# ── Destructive git / filesystem ───────────────────────────────────────────────
echo "$command_text" | grep -qiE \
  'git[[:space:]]+reset[[:space:]]+--hard|git[[:space:]]+clean[[:space:]]+-fd|git[[:space:]]+checkout[[:space:]]+--[[:space:]]|rm[[:space:]]+-rf[[:space:]]+/' \
  && deny "Blocked destructive command (git/fs) by repository hook policy."

# ── Force pushes ───────────────────────────────────────────────────────────────
echo "$command_text" | grep -qiE \
  'git[[:space:]]+push[[:space:]]+.*--force|git[[:space:]]+push[[:space:]]+.*-f[[:space:]]|git[[:space:]]+push[[:space:]]+.*--force-with-lease' \
  && deny "Blocked force-push by repository hook policy."

# ── Destructive SQL ────────────────────────────────────────────────────────────
echo "$command_text" | grep -qiE \
  'drop[[:space:]]+table|drop[[:space:]]+database|truncate[[:space:]]+table|delete[[:space:]]+from[[:space:]]+[a-z_]+[[:space:]]*(;|$)' \
  && deny "Blocked destructive SQL by repository hook policy."

# ── Credential / secret exposure ──────────────────────────────────────────────
echo "$command_text" | grep -qiE \
  'cat[[:space:]]+.*\.env|echo[[:space:]]+.*AWS_SECRET|printenv[[:space:]]+.*SECRET|env[[:space:]]*\|[[:space:]]*grep' \
  && deny "Blocked potential secret-exposure command by repository hook policy."

# Fast-allow read-only commands.
if [[ -z "$tool_name" || "$tool_name" =~ ^(bash|execute_command|run_in_terminal|terminal|shell)$ ]]; then
  echo "$command_text" | grep -qiE \
    '^\s*((cd[[:space:]]+[^;&|]+[[:space:]]*&&[[:space:]]*)?)(pwd|ls|cat|head|tail|wc|grep|rg|find|which|type|command[[:space:]]+-v|git[[:space:]]+(status|diff|log|show|branch))\b' \
    && allow
fi

allow
