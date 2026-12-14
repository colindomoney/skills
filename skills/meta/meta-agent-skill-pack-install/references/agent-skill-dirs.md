# User-level skill directories (verified 2026-12-13; Hermes 2026-12-14)

Versions: claude 2.1.346, codex-cli 0.177.4, agy 1.5.30, skills CLI 1.10.1, Hermes Agent v1.0.3+408.

| Agent | Reads | Precedence / notes | skills CLI `--agent` → `--global` target |
|---|---|---|---|
| Claude Code | `~/.claude/skills/<name>/SKILL.md` | Plugin skills are namespaced `plugin:skill` | `claude-code` → `~/.claude/skills` |
| Codex CLI | `~/.agents/skills`, `~/.codex/skills` | Both are read, and a name in both is listed twice. Plugin skills are namespaced. | `codex` → `~/.agents/skills` |
| agy (Antigravity CLI) | `~/.gemini/config/skills`, `~/.gemini/skills`, `~/.agents/skills` | On a clash the `~/.gemini` copy wins. Plugins install to `~/.gemini/config/plugins/<name>` | `antigravity` → `~/.gemini/config/skills` |
| Hermes Agent | `~/.hermes/skills/**` (any depth, so `<category>/<name>/SKILL.md` works) plus every path in `skills.external_dirs` in `~/.hermes/config.yaml` | Hub installs are recorded in `~/.hermes/skills/.hub/lock.json`; `hermes skills list` shows source `local` for hand copies and `external` for `external_dirs` | `hermes-agent` → `~/.hermes/skills` (prefer `hermes skills install`, which scans and tracks updates) |

Paths that do **not** work for agy 1.5.30: `~/.gemini/antigravity/skills` and `~/.gemini/antigravity-cli/skills`.

## Evidence

- agy binary, from `strings $(readlink -f ~/.local/bin/agy)`. It documents the global location as:
  - `` `~/.gemini/config/skills/<name>/` ``
  - `` `~/.gemini/config/skills/<name>/SKILL.md` ``
- agy changelog, from `agy changelog | grep -i skills`:
  > Added discovery of user-global skills in `~/.agents/skills` … with skills in `~/.gemini` taking precedence on name collisions.
- skills CLI 1.10.1, `dist/_chunks/list-state.mjs`:
  ```js
  antigravity: { skillsDir: ".agents/skills", globalSkillsDir: join(home, ".gemini/config/skills"), globalReadsCanonical: false, ... }
  codex:       { skillsDir: ".agents/skills", globalSkillsDir: join(home, ".agents", "skills"), ... }
  "claude-code": { skillsDir: ".claude/skills", globalSkillsDir: join(claudeHome, "skills"), ... }
  ```
- Experiment: after copying skills into `~/.gemini/config/skills`, both `agy -p` and the ACP `available_commands_update` list them.

## skills CLI network endpoints (`dist/cli.mjs`, `dist/_chunks/list-state.mjs`)

```
TELEMETRY_URL     = "https://www.skills.sh/tele/t"
AUDIT_URL         = "https://www.skills.sh/tele/audit"
AUDIT_DETAIL_URL  = "https://skills.sh/api/v1/skills/audit"
```

Telemetry and the audit share one switch: `isAuditEnabled()` returns `isEnabled()`. That is false when `DISABLE_TELEMETRY` or `DO_NOT_TRACK` is set.
