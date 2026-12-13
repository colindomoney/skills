---
name: meta-agent-skill-pack-install
description: Install third-party agent skill packs (plugins, marketplaces, SKILL.md folders) user-wide for Claude Code, Codex CLI and Google Antigravity (agy CLI), vetting each repo first and verifying discovery after. Use when asked to "install these skill packs", "add X's skills to Claude, Codex and agy", "install a plugin for all my agents", when running npx skills add, claude plugin install, codex plugin add or agy plugin install, or when working out which skills directory agy actually reads.
license: MIT
metadata:
  author: colindomoney
  tags: "meta, claude-code, codex, antigravity, agy, skills-cli, plugins"
  version: "0.1.0"
  last-verified: "2026-12-13"
  status: live
---

# Agent skill-pack install (Claude Code, Codex, agy)

Install skill packs at user level for three agents, in four phases: preflight (read only), plan (stop for approval), install (one pack at a time), verify. Use each agent's own plugin mechanism where the pack ships one. Use the `skills` CLI in `--copy` mode or a plain `cp -R` otherwise. The reason for `--copy`: the CLI's default symlink mode puts the real files in `~/.agents/skills`, which Codex and agy both read. A symlinked install for one agent would leak into the others and duplicate their plugin installs.

## When to use / when not to

- Use when: installing someone else's skill pack or plugin globally for any of Claude Code, Codex CLI or agy.
- Don't use when: installing your own skills from this repo. Use `just install` (symlinks).
- Don't use when: setting up per-project skills. This skill is user scope only.

## The canonical form

- Directory map, with the evidence for each path: `references/agent-skill-dirs.md`.
- Exact command shapes per mechanism: `references/install-commands.md`.

Short version:

| Agent | Plugin route | Skill-folder route (`skills` CLI `--agent`) |
|---|---|---|
| Claude Code | `claude plugin marketplace add <owner/repo>` then `claude plugin install <plugin>@<marketplace>` | `~/.claude/skills` (`claude-code`) |
| Codex | `codex plugin marketplace add <owner/repo>` then `codex plugin add <plugin>@<marketplace>` | `~/.agents/skills` (`codex`) |
| agy | `agy plugin install <git-url>`, which installs to `~/.gemini/config/plugins/<name>` | `~/.gemini/config/skills` (`antigravity`) |

Run every `skills` CLI call as `DISABLE_TELEMETRY=1 DO_NOT_TRACK=1 npx -y skills@latest add … --global --copy --yes`.

## Steps

1. **Preflight (read only).**
   - Record the versions of `node npx git claude codex agy` and `npx -y skills@latest --version`.
   - Record `claude plugin list`, `claude plugin marketplace list`, `codex plugin list` (slow, allow at least 3 min) and `agy plugin list`.
   - `ls -la` each directory in the map.
   - Stop if any skills directory is itself a symlink (`[ -L dir ]`) or is managed by a dotfile manager (`chezmoi managed | grep -E '^\.(claude|agents|codex|gemini)'`, stow). Per-skill symlinks from this repo are fine: `just uninstall` removes only its own links.
   - Flag every pack that is already present. Compare existing copies to upstream with `diff -r`.
2. **Re-derive the agy path on every agy version.** Don't trust README paths. Check:
   - `strings $(readlink -f $(command -v agy)) | grep -E 'gemini/config/skills|agents/skills'`
   - `agy changelog | grep -i skills`
   - the `skills` CLI's `globalSkillsDir` for `antigravity` in `~/.npm/_npx/*/node_modules/skills/dist/_chunks/list-state.mjs`
3. **Vet each pack.**
   - `git clone --depth 1` into a fresh scratch directory and record `git rev-parse HEAD`.
   - Read the README install lines, the manifests (`.claude-plugin/{plugin,marketplace}.json`, `.codex-plugin/plugin.json`, `.agents/plugins/marketplace.json`, root `plugin.json`), every `hooks/` script and `hooks.json`, `package.json` scripts, and any script a SKILL.md tells the agent to run.
   - Grep for `curl|wget|fetch\(|http|telemetry|postinstall|npx`.
   - Check whether any manifest actually wires up the hooks; a `hooks/` folder alone does nothing.
   - Report everything that runs at session start, downloads a binary or sends data, and say "none" explicitly where there is none.
   - Fan out one read-only subagent per pack or two if needed.
4. **Plan, then stop.**
   - List the exact commands per pack per agent.
   - List the README deviations.
   - List the hooks and network endpoints.
   - List decisions for the user: upgrade vs leave existing, duplicate vs shared copy for agy.
   - Wait for an explicit go.
5. **Install** one pack at a time across all three agents.
   - Order: packs that need no new marketplace first, then marketplace packs.
   - Never install a plugin and loose copies of the same pack for the same agent.
   - Where an agent has no plugin route, use the `skills` CLI `--copy`, passing explicit `--skill` names. Prefer the names in the plugin manifest's `skills[]` over everything a bare scan finds.
   - For clone-and-copy packs: clone once, copy to each target, check each target is absent first, then delete the clone.
   - If a step fails, record it and move on. Don't improvise another route without asking.
6. **Verify.** See below. Then write an install log containing:
   - the environment
   - a pack × agent matrix: command, source, SHA or version, path, verification command and its result
   - deviations
   - hooks and egress
   - manual steps
   - notes for repeating the run

## Gotchas

- **agy's real global path is `~/.gemini/config/skills`** (agy 1.5.30, skills CLI 1.10.1). It also reads `~/.agents/skills` and `~/.gemini/skills`; `~/.gemini` wins on a name clash. It doesn't read `~/.gemini/antigravity/skills` (skills CLI docs) or `~/.gemini/antigravity-cli/skills` (several READMEs, and this repo's own `install.sh` `agy` target).
- **The `skills` CLI's default symlink mode writes the real files to `~/.agents/skills`.** Always pass `--copy` unless the target is `--agent codex`, which installs into `~/.agents/skills` anyway. Anything installed for Codex that way is also visible to agy.
- **`DISABLE_TELEMETRY` / `DO_NOT_TRACK` also turn off the skills.sh security audit** (`isAuditEnabled()` is the same switch as telemetry). Telemetry goes to `www.skills.sh/tele/t`; the audit sends source and skill names to `www.skills.sh/tele/audit`. If you opt out, do the vetting yourself.
- **`skills add --dry-run` is ignored. It installs.**
- **zsh doesn't word-split `for s in $S`.** Build `--skill` lists with an array or `${=S}`, otherwise the CLI gets one bogus name and fails with `SKILLS_NO_MATCHING_SKILLS`. That failure installs nothing.
- **A bare `skills add <repo>` installs everything it finds**, including draft folders. For example, `mattpocock/skills` offers 40 skills, but its plugin ships 27.
- **Skills with `disable-model-invocation: true` are slash-only.** They're missing from an agent's self-listing (`agy -p`, `codex exec`), but they're still installed and offered in the slash menu.
- **A running agy session doesn't see new skills.** "No matches" in the `/` menu usually means the session started before the install. Restart it.
- **README slash forms (`/plugin install …`) can't run from inside another agent's session.** Use the `claude plugin …` CLI equivalents.
- **Plugin hooks run only if a manifest wires them up.** Read the manifests, not just the `hooks/` folder.
- **`agy plugin install` converts Claude TOML commands into skills.** In some agy releases they don't show up.
- **Skill-delivery sites (e.g. `https://archify.si`) serve zips from `/.well-known/agent-skills/index.json`, not from git.** Check each zip's sha256 against the index, and `diff -r` the contents against the GitHub repo.
- **`codex plugin list` queries remote marketplaces** and can take over 2 minutes.
- **`cp -R` into an existing skill directory nests the copy.** Check the target is absent, or use `rsync -a --delete`.

## Verify

```bash
claude plugin list | grep -A3 '<plugin>@'
codex plugin list | grep '<plugin>@'          # expect "installed, enabled"
agy plugin list
ls ~/.claude/skills ~/.agents/skills ~/.codex/skills ~/.gemini/config/skills
# check that each new <dir>/SKILL.md has a name: line
agy -p "Without using tools, list every skill name available to you, comma separated."
codex exec --skip-git-repo-check -s read-only "Without running commands, list every skill name available to you, comma separated."
```

agy slash-menu ground truth: start `agy acp` and send `initialize` then `session/new`. The `available_commands_update` notification lists every slash command; see `references/install-commands.md`.

Duplicates: list each agent's directories, extract the `name:` values, and report any name that appears more than once per agent and any collisions between packs. Claude and Codex plugin skills are namespaced (`plugin:skill`); loose copies are not.

## References

- `references/agent-skill-dirs.md`: directory map and how each path was established.
- `references/install-commands.md`: command shapes, the ACP probe, and the archive check.
- Worked run, 2026-12-13: find-skills, mattpocock/skills, addyosmani/agent-skills, tt-a1i/archify, nicobailon/visual-explainer.
