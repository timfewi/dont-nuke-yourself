# dont-nuke-yourself

![Shell: Bash](https://img.shields.io/badge/shell-bash-4EAA25?logo=gnu-bash&logoColor=white)
![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)

A single Bash script that acts as a **pre-tool hook** for any agentic coding tool. It blocks destructive shell commands before they execute — no `git reset --hard`, no `rm -rf /`, no silent data loss.


![Demo – deny in action](docs/demo.gif)

---

## Why this exists

Agentic coding tools execute shell commands autonomously. Most of the time that's fine. But some commands are effectively **one-way doors**:

| Command                  | What it silently destroys                             |
| ------------------------ | ----------------------------------------------------- |
| `git reset --hard`       | Every unstaged and staged change in your working tree |
| `git clean -fd`          | All untracked files and directories                   |
| `git checkout -- <file>` | Any unsaved edits to that file                        |
| `rm -rf /...`            | The obvious                                           |

An LLM working through a multi-step task can issue these as side-effects of an otherwise reasonable plan. Once the command runs, the work is gone. This hook intercepts the tool call **before execution** and rejects it.

---

## How it works

The script speaks a simple stdin → stdout JSON protocol that pre-tool hook systems use:

1. Before running a tool, the agent writes the tool name and arguments as JSON to stdin.
2. `pre_tool_guard.sh` reads the payload, extracts the command string, and checks it against blocked patterns.
3. It writes back either `{"permissionDecision":"allow"}` or `{"permissionDecision":"deny","permissionDecisionReason":"..."}` to stdout.
4. The agent either executes the command or surfaces the deny reason to the user.

```
╭─────────────────────────────────────────────────────────────────╮
│ Hook blocked execution                                           │
│                                                                  │
│ Blocked destructive command by repository hook policy.           │
│                                                                  │
│ Command: git reset --hard HEAD~1                                 │
╰─────────────────────────────────────────────────────────────────╯
```

---

## Installation

### 1. Copy the script into your project

```bash
curl -fsSL https://raw.githubusercontent.com/timfewi/dont-nuke-yourself/main/pre_tool_guard.sh \
  -o pre_tool_guard.sh
chmod +x pre_tool_guard.sh
```

### 2. Register it as a pre-tool hook

How you register the script depends on which agent tool you use. The pattern is always the same: point your tool's hook configuration at `./pre_tool_guard.sh`. It reads JSON from stdin and writes the decision to stdout.

Example for tools that use a JSON hook config:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "./pre_tool_guard.sh"
          }
        ]
      }
    ]
  }
}
```

Consult your agent tool's documentation for the exact config file name and location.

### 3. Commit it

```bash
git add pre_tool_guard.sh
git commit -m "chore: add pre-tool guard hook"
```

Any collaborator who opens the project gets the same protection automatically.

---

## What's blocked

| Pattern                  | Regex                                              |
| ------------------------ | -------------------------------------------------- |
| `git reset --hard`       | `git[[:space:]]+reset[[:space:]]+--hard`           |
| `git clean -fd`          | `git[[:space:]]+clean[[:space:]]+-fd`              |
| `git checkout -- <path>` | `git[[:space:]]+checkout[[:space:]]+--[[:space:]]` |
| `rm -rf /...`            | `rm[[:space:]]+-rf[[:space:]]+/`                   |

These are conservative patterns — they target the destructive forms specifically, not the safe variants (e.g. `git checkout main` is allowed).

---

## What's fast-allowed (read-only bypass)

Common read-only commands skip straight to allow:

`pwd`, `ls`, `cat`, `head`, `tail`, `wc`, `grep`, `rg`, `find`, `which`, `type`, `command -v`, `git status`, `git diff`, `git log`, `git show`, `git branch`

---

## Customising the blocklist

Open `pre_tool_guard.sh` and extend the `grep -qiE` pattern with `|YOUR_PATTERN`:

```bash
echo "$command_text" | grep -qiE \
  'git[[:space:]]+reset[[:space:]]+--hard|...|YOUR_PATTERN_HERE' \
  && deny "Blocked destructive command by repository hook policy."
```

To test a pattern without an agent tool running:

```bash
# Should deny:
echo '{"toolName":"bash","toolArgs":{"command":"git reset --hard HEAD"}}' \
  | bash pre_tool_guard.sh

# Should allow:
echo '{"toolName":"bash","toolArgs":{"command":"git status"}}' \
  | bash pre_tool_guard.sh
```

---

## Examples

The [`examples/`](examples/) folder has ready-to-drop-in variants:

| File                                                     | Description                                                               |
| -------------------------------------------------------- | ------------------------------------------------------------------------- |
| [`examples/strict.sh`](examples/strict.sh)               | Blocks additional patterns: `push --force`, `DROP TABLE`, secret exposure |
| [`examples/minimal.sh`](examples/minimal.sh)             | Deny-only, no fast-allow logic — smallest possible file                   |
| [`examples/no_fast_allow.sh`](examples/no_fast_allow.sh) | Full check on every tool call, no read-only bypass                        |

---

## Requirements

- Bash 4+
- `jq` (recommended — falls back to raw payload matching if unavailable)

---

## License

[MIT](LICENSE)
