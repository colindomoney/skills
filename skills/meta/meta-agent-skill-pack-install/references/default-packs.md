# Default pack list

This is the list to install when the user names no packs ("install all these", "the usual skills", "the default list", a bare invocation). Do not ask which packs. Start preflight with every **Keep** row.

Source: ClickUp list "Agent Skills Inventory" (space All Things AI, list id `1500470000012829`, https://app.clickup.com/90121870877/v/l/li/1500470000012829). Copied 2026-12-14. If ClickUp tools are available, re-read the list first and use its `Decision` field; where it differs from this file, ClickUp wins and you say what changed. Its `Installed` and `Agents` fields describe Colin's Mac, not the machine in front of you: establish local state in preflight.

## Keep: install these

| Pack | Source | Method | Notes |
|---|---|---|---|
| find-skills | https://github.com/vercel-labs/skills (`skills/find-skills`) | Skills CLI | |
| Matt Pocock's skills | https://github.com/mattpocock/skills | Plugin | Never the plugin and loose copies on the same agent. Do not run `/setup-matt-pocock-skills`: it is per repo and Colin runs it. |
| Addy Osmani's agent-skills | https://github.com/addyosmani/agent-skills | Plugin | Ships `hooks/`; no manifest wires them up (checked at 57d90c8). Re-check. |
| Archify | https://github.com/tt-a1i/archify, delivered from https://archify.si | Skills CLI | Skills `archify`, `archify-pr`. Daily update check unless `ARCHIFY_UPDATE_CHECK_DISABLED=1`; tell Colin, don't edit shell profiles. |
| visual-explainer | https://github.com/nicobailon/visual-explainer | Plugin (Claude), clone and copy (others) | Do not run `install-pi.sh`. Do not install the video, PPTX or MCP extras. Skip the `~/.codex/prompts` copy. |
| Hyperframes | https://github.com/heygen-com/hyperframes | Plugin | Claude Code only so far (`hyperframes@hyperframes`). No Codex, agy or Hermes install has been run: derive from the live README in the vet step and put it in the plan. |
| Impeccable | https://github.com/pbakaus/impeccable | Plugin | Claude Code only so far (`impeccable@impeccable`). Same as Hyperframes for the other agents. Where already present, leave it alone. |
| Cloudflare Security Audit | https://github.com/cloudflare/security-audit-skill | Clone and copy | Skill `security-audit`, in `~/.agents/skills`. Where already present, leave it alone. One copy per agent: Codex reads both `~/.agents/skills` and `~/.codex/skills`. |
| hyperresearch | https://github.com/jordan-gibbs/hyperresearch | Pip or CLI tool | Not a skill folder: a Python CLI wired per vault, with hooks. Out of scope for this skill. Report whether it is present and stop there. |

## Not installed

| Pack | Decision | Why |
|---|---|---|
| Superpowers (https://github.com/obra/superpowers) | Undecided | Claude Code plugin is installed on the Mac; overlaps Pocock and Osmani. Don't install it elsewhere and don't remove it. |
| claude-mem | Skip | Claude Code only; ships analytics. |
| Ponytail | Skip | Read its SKILL.md for rules to lift; not an install. |
| pstack | Skip | Cursor-native. |
| UI UX Pro Max | Skip | Overlaps Impeccable. |
| Hallmark | Skip | Overlaps Impeccable. |
| Unslop | Skip | Overlaps Impeccable. |

## Commands that worked (2026-12-13, Hermes 2026-12-14)

Read each live README first. If it differs, the README wins and you report the difference. Every `skills` CLI call is prefixed `DISABLE_TELEMETRY=1 DO_NOT_TRACK=1` and ends `--global --copy --yes`.

| Pack | Claude Code | Codex | agy | Hermes |
|---|---|---|---|---|
| find-skills | `npx -y skills@latest add vercel-labs/skills --skill find-skills --agent claude-code` | same, `--agent codex` | same, `--agent antigravity` (already reads the Codex copy in `~/.agents/skills`; skip if so) | `hermes skills install skills-sh/vercel-labs/skills/skills/find-skills --yes </dev/null` |
| Pocock | `claude plugin marketplace add mattpocock/skills`, `claude plugin install mattpocock-skills@mattpocock`. It is also listed as `@claude-plugins-official`: use one, never both. | `codex plugin marketplace add mattpocock/skills`, `codex plugin add mattpocock-skills@mattpocock` | `npx -y skills@latest add mattpocock/skills --skill <each name in .claude-plugin/plugin.json skills[]> --agent antigravity` (27 names at 7dd7987; a bare add finds 40) | One call per skill: `hermes skills install skills-sh/mattpocock/skills/skills/<engineering\|productivity>/<name> --category mattpocock --yes </dev/null`. `grill-me` must come from the raw URL (see SKILL.md gotchas). |
| Osmani | `claude plugin marketplace add addyosmani/agent-skills`, `claude plugin install agent-skills@addy-agent-skills` | `codex plugin marketplace add addyosmani/agent-skills`, `codex plugin add agent-skills@agent-skills` | `agy plugin install https://github.com/addyosmani/agent-skills.git` | One call per skill: `hermes skills install skills-sh/addyosmani/agent-skills/skills/<name> --yes </dev/null` (26 at 57d90c8) |
| Archify | `npx -y skills@latest add https://archify.si --skill archify --skill archify-pr --agent claude-code` | same, `--agent codex` | same, `--agent antigravity` (not a target the project supports; a second copy beside the Codex one, by Colin's choice) | same, `--agent hermes-agent` |
| visual-explainer | `claude plugin marketplace add nicobailon/visual-explainer`, `claude plugin install visual-explainer@visual-explainer-marketplace` | clone once, `cp -R <clone>/plugins/visual-explainer ~/.codex/skills/visual-explainer` | `cp -R <same clone>/plugins/visual-explainer ~/.gemini/config/skills/visual-explainer` | `cp -R <same clone>/plugins/visual-explainer ~/.hermes/skills/visual-explainer` |

Pocock skill names at 7dd7987, for the Hermes paths. Take the live list from the manifest; these show which folder each sits in.

- `engineering/`: ask-matt, diagnosing-bugs, grill-with-docs, triage, improve-codebase-architecture, setup-matt-pocock-skills, tdd, to-spec, to-tickets, wayfinder, implement, implement-spec, prototype, research, domain-modeling, codebase-design, code-review, pr, retro, wizard
- `productivity/`: grill-me, grilling, handoff, teach, to-questionnaire, wait-what, writing-for-agents

## Standing rules for a default run

- User scope only. Install nothing that is not a Keep row.
- No sudo, no curl-pipe-shell, no edits to shell profiles, CLAUDE.md, AGENTS.md or any existing skill. If a persistent environment variable is needed, say so and let Colin set it.
- Skip an agent that is not installed on the machine and say so.
- After the run, list what changed per pack and agent so the ClickUp `Installed` and `Agents` fields can be updated. Update ClickUp only if asked.
