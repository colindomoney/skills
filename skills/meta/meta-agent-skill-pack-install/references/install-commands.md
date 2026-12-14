# Command shapes (all run successfully 2026-12-13)

## Plugin route

```bash
# Claude Code (user scope is the default)
claude plugin marketplace add addyosmani/agent-skills
claude plugin install agent-skills@addy-agent-skills
# upgrade an existing plugin
claude plugin marketplace update visual-explainer-marketplace
claude plugin update visual-explainer@visual-explainer-marketplace

# Codex
codex plugin marketplace add addyosmani/agent-skills
codex plugin add agent-skills@agent-skills

# agy (clones and installs to ~/.gemini/config/plugins/<name>)
agy plugin install https://github.com/addyosmani/agent-skills.git
```

The marketplace name is whatever `.claude-plugin/marketplace.json` (Claude) or `.agents/plugins/marketplace.json` (Codex) declares. When a repo has no Codex manifest, Codex falls back to `.claude-plugin/`. The marketplace name can differ per agent for the same repo, e.g. `addy-agent-skills` vs `agent-skills`.

## skills CLI route (copy mode, explicit names)

```zsh
export DISABLE_TELEMETRY=1 DO_NOT_TRACK=1
# names from the plugin manifest, not a bare scan
S=$(python3 -I -c "import json;print(' '.join(p.rstrip('/').split('/')[-1] for p in json.load(open('REPO/.claude-plugin/plugin.json'))['skills']))")
A=(); for s in ${=S}; do A+=(--skill "$s"); done     # ${=S}: zsh does not word-split
npx -y skills@latest add mattpocock/skills "${A[@]}" --agent antigravity --global --copy --yes

# well-known index source (zip archives)
npx -y skills@latest add https://archify.si --skill archify --skill archify-pr --agent claude-code --global --copy --yes
```

## Clone-and-copy route

```bash
C=$(mktemp -d "$SCRATCH/ve.XXXX"); git clone -q --depth 1 https://github.com/nicobailon/visual-explainer.git "$C/repo"
git -C "$C/repo" rev-parse HEAD
for T in ~/.codex/skills/visual-explainer ~/.gemini/config/skills/visual-explainer; do
  [ -e "$T" ] && { echo "EXISTS $T"; exit 1; }
  cp -R "$C/repo/plugins/visual-explainer" "$T"
done
rm -rf "$C"
```

## Check a well-known index archive

```bash
curl -sS https://SITE/.well-known/agent-skills/index.json -o index.json
# for each skill: download url, compare `shasum -a 256` to the digest, unzip,
# then diff -rq against the installed dir and the GitHub repo folder
```

## Hermes Agent route (own hub, one skill per call)

```zsh
# identifier = skills-sh/<owner>/<repo>/<path to the skill folder>
for n in ${=NAMES}; do
  hermes skills install skills-sh/mattpocock/skills/skills/engineering/$n --category mattpocock --yes </dev/null
done
hermes skills install skills-sh/addyosmani/agent-skills/skills/source-driven-development --yes </dev/null
hermes skills install skills-sh/vercel-labs/skills/skills/find-skills --yes </dev/null
# raw URL, pinned to a commit; --name when the URL path alone is not enough
hermes skills install https://raw.githubusercontent.com/mattpocock/skills/<sha>/skills/productivity/grill-me/SKILL.md \
  --category mattpocock --name grill-me --force --yes </dev/null
# preview without installing
hermes skills inspect skills-sh/mattpocock/skills/skills/engineering/tdd
# updates: check, then update by name (skips skills with local edits)
hermes skills check; hermes skills update <name>
# packs Hermes cannot fetch (zip well-known index): use the skills CLI's Hermes target
DISABLE_TELEMETRY=1 DO_NOT_TRACK=1 npx -y skills@latest add https://archify.si --skill archify --skill archify-pr --agent hermes-agent --global --copy --yes
```

Verify with `hermes skills list | grep <name>` and the `identifier` in `~/.hermes/skills/.hub/lock.json`.

## agy slash-command probe (ACP)

```bash
( printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{}}}'; sleep 3
  printf '%s\n' "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"session/new\",\"params\":{\"cwd\":\"$PWD\",\"mcpServers\":[]}}"; sleep 25
) | timeout 40 agy acp > acp.out
# parse: params.update.sessionUpdate == "available_commands_update" -> availableCommands[].name
```
