# skills

How I do things, as [Agent Skills](https://agentskills.io). One directory per pattern, one `SKILL.md` each. Works in Claude Code, Codex CLI, Kimi Code CLI, Gemini CLI, Antigravity (`agy` CLI / App / IDE), Hermes Agent and anything else that reads the spec.

This is the pattern-library half of a two-repo setup. The private `context` repo holds who I am; this public repo holds how I do things. They're separate because the trust boundary is different.

## Install

```sh
git clone https://github.com/colindomoney/skills ~/skills
cd ~/skills
just install                         # everything, into every detected client
just install homelab mcp             # only these groups — per-machine install sets
just install-to hermes               # only one client target (or comma-separated: antigravity,agy)
just install-to hermes homelab       # selected groups into one client without touching others
just targets                         # list supported targets and whether each is present
just uninstall                       # remove repo symlinks from all clients
just uninstall-from hermes           # remove repo symlinks from one client
```

Symlinks into every detected target:

| Target | Path | Client |
|---|---|---|
| `agents` | `~/.agents/skills` | Codex CLI, Kimi Code CLI (shared) |
| `claude` | `~/.claude/skills` | Claude Code |
| `gemini` | `~/.gemini/skills` | Gemini CLI (also read by `agy` CLI) |
| `codex` | `~/.codex/skills` | older Codex builds |
| `antigravity` | `~/.gemini/config/skills` | Antigravity App, IDE, and CLI (shared) |
| `agy` | `~/.gemini/antigravity-cli/skills` | Antigravity CLI (`agy`) |
| `hermes` | `~/.hermes/skills/personal` | Hermes Agent (grouped under the `personal` category) |

`git pull` is the update. Re-running `just install` (or `just install-to <target>`) with a different group set replaces the previous set for the targeted client(s). Note: Hermes clips skill descriptions in its system-prompt index to `skills.index_desc_limit` (default 60 chars); raise that in `~/.hermes/config.yaml` if you want Hermes to see more trigger phrases.

On a machine without `just`: `npx skills add colindomoney/skills`.

## Skills

<!-- skills-table -->
| Skill | Group | Status | Tags | What it does |
|---|---|---|---|---|
| `forgejo-etckeeper` | forgejo | live | forgejo, etckeeper, git, debian, ssh, systemd | Version /etc with etckeeper on a Debian/Ubuntu host and auto-push every commit (apt runs, daily autocommit, manual etckeeper commit) to a private per-host repo on Forgejo, using a write-enabled SSH deploy key or a repo-scoped token |
| `herdr` | herdr | live | herdr, multiplexer, terminal, agents, cli | Control Herdr, a terminal multiplexer for coding agents |
| `herdr-sheprd-setup` | herdr | live | herdr, sheprd, herdr-core, hc, macos, linux, codesign, ssh | Set up, audit, debug and repair Herdr TUI, the official Herdr App, standalone herdr-core (hc) and Sheprd on macOS and Linux, working out which daemon owns each session without disturbing live ones |
| `hermes-desktop-mtls-dmg` | hermes | live | hermes, electron, macos, mtls, codesign, dmg, git | Build, port, debug and install the patched Hermes Desktop (Electron) macOS DMG with mTLS client-certificate support, the "-cd" version marker and an update-proof "external" stamp, from a Hermes Agent release tag or commit, ad-hoc signed with upstream's own routine |
| `hermes-docker-profiles` | hermes | skeleton | hermes, docker, compose, hermes-agent, telegram, oauth | Stand up or rebuild a custom Hermes Agent (Nous Research) in Docker from the nousresearch/hermes-agent image (above 0.22.0), with the Hermes home bind-mounted from ./hermes-home to /opt/data, one multiplexing gateway serving N profiles, an idempotent bootstrap.sh that halts for the human logins (portal, bot tokens in profile .env, MCP OAuth paste-back) and a deploy.sh that syncs SOUL.md, skills and scripts from git |
| `hermes-hindsight-memory` | hermes | live | hermes, hindsight, docker, compose, postgres, groq, memory | Run, upgrade, diagnose and recover the self-hosted Hindsight memory server (vectorize-io/hindsight in Docker, embedded pg0 Postgres, Groq gpt-oss) that Hermes Agent uses as its memory.provider in local_external mode on localhost:8888 |
| `hermes-lmstudio-provider` | hermes | live | hermes, lmstudio, llm, local-models, gguf, mlx | Add a local LM Studio server (OpenAI-compatible, 127.0.0.1:1234) as a selectable provider in Hermes Agent so its models show in the dashboard/web UI model picker, including reloading the LM Studio model at 64k context and restarting the Hermes dashboard |
| `hermes-macos-launchd` | hermes | live | hermes, macos, launchd, launchagent, plist, debugging | Install, run, inspect, clean up and debug a local Hermes Agent on a Mac, where the dashboard (127.0.0.1:9119) and gateway run as per-user launchd LaunchAgents (ai.hermes.dashboard, ai.hermes.gateway), not the central hermes host's tmux stack |
| `hermes-macos-nas-backup` | hermes | live | hermes, macos, backup, rclone, sftp, cron, nas | Set up a simple daily backup of a local Hermes Agent (Nous Research) on a Mac, using `hermes backup` plus rclone over SFTP to a NAS, scheduled as a no-agent Hermes cron job |
| `hermes-tmux-stack` | hermes | live | hermes, tmux, macos, launchd, local-network-privacy, zsh, nvm | Run, restart, upgrade or debug the Hermes Agent service stack on macOS (gateway :8642, dashboard :9119, Paperclip :3100, Obsidian ob sync), with one tmux session per service, launched at login by the ai.hermes.tmux-stack LaunchAgent through Terminal.app, via tmux-respawn-all.sh and hermes-upgrade.sh |
| `hermes-web-search` | hermes | live | hermes, searxng, keenable, docker, tavily, firecrawl, web-search | Set up or switch the web search backend for Hermes Agent, prompting for the choice between self-hosted SearXNG in Docker and the Keenable API with an API key |
| `homelab-nm-source-routing` | homelab | live | homelab, networkmanager, iproute2, tailscale, linux | Set up source-based routing (SBR, policy routing) on a dual-homed Linux host with a public wired uplink and a WiFi/home uplink, using a NetworkManager dispatcher script with per-interface ip rules and routing tables, rolled out safely over Tailscale SSH |
| `homelab-traefik-ingress` | homelab | live | homelab, traefik, docker, compose, letsencrypt, forgejo | Put a website or container on the public internet behind the homelab Traefik (host-installed Traefik v3, Docker provider, Let's Encrypt HTTP-01) using Compose labels, with HTTP→HTTPS and www→apex redirects, and deploy it via a Forgejo Actions runner on the Docker host |
| `homelab-uptime-kuma-api` | homelab | live | homelab, uptime-kuma, python, socketio, monitoring | Create or update Uptime Kuma 2.x monitors (push, HTTP, groups) from a script with the uptime-kuma-api2 Python library over socket.io, logging in with username, password and a prompted 2FA code from a throwaway .env |
| `infrastructure-traefik-stale-acme-certs` | infrastructure | live | infrastructure, traefik, letsencrypt, acme, docker, tls | Diagnose and fix stale or split Let's Encrypt certificates in a host-installed (bare-metal, systemd) Traefik v3 fronting Docker Compose deployments, by inspecting and pruning /var/lib/traefik/acme.json |
| `macos-backblaze-diagnostics` | macos | live | macos, backblaze, uptime-kuma, launchd, pmset, dns | Diagnose a Backblaze Personal Backup client on macOS that is not uploading, from its own logs and state files under /Library/Backblaze.bzpkg/bzdata, and the Uptime Kuma push monitor (backblaze-endpoint-monitor.sh, local.backblaze-monitor LaunchAgent) that reports it |
| `macos-backblaze-setup` | macos | live | macos, backblaze, launchd, uptime-kuma, monitoring, backup | Set up Backblaze Personal Backup on a Mac the house way |
| `macos-local-network-privacy` | macos | live | macos, local-network-privacy, launchd, herdr, tmux, codesign, tn3179 | Diagnose and fix macOS Local Network Privacy (LNP) denials, where CLI tools, MCP servers, node or python inside herdr, tmux, a launchd agent or a long-lived terminal multiplexer get EHOSTUNREACH / "No route to host" / errno 65 (sometimes ECONNREFUSED) for LAN IPs while curl, ssh and the same command in a fresh terminal window work |
| `context-portfolio-interview` | meta | live | meta, context, nlw | Interview the user to build one file of their personal context portfolio (identity, role-and-responsibilities, current-projects, team-and-relationships, tools-and-systems, communication-style, goals-and-priorities, preferences-and-constraints, domain-knowledge or decision-log) following the NLW protocol, then write portfolio/<name>.md |
| `extract-pattern` | meta | live | meta, authoring | Capture a how-to pattern that was just explained in conversation, or that lives in a repo, as a new reusable Agent Skill in the skills repo |
| `meta-agent-skill-pack-install` | meta | live | meta, claude-code, codex, antigravity, agy, hermes, skills-cli, plugins | Install third-party agent skill packs (plugins, marketplaces, SKILL.md folders) user-wide for Claude Code, Codex CLI, Google Antigravity (agy CLI) and Hermes Agent, vetting each repo first and verifying discovery after |
| `pr-review` | meta | live | meta, review, github, forgejo, linear | The default entry point for any request to review a PR or branch |
| `supbro` | meta | live | meta, linear, github, forgejo, status | Say where the project in the current folder stands and the one thing to do next, by comparing its Linear project with its GitHub or Forgejo repo, read-only |
| `research-crawl4ai-macos-keychain` | research | live | research, crawl4ai, hyperresearch, macos, keychain | Stop hyperresearch / Crawl4AI fetches from triggering repeated macOS keychain prompts ("Google Chrome for Testing wants to use your confidential information stored in Chromium Safe Storage") and ":9222" CDP connection errors |
| `website-race2ride-stats` | website | live | website, race2ride, 1password, curl, json | Read Colin's live Race2Ride health and fitness numbers (weight, 7-day trend, fitness/fatigue/form, sleep, steps, recovery, ketones and GKI, meditation) from the race2ride.app /api/stats JSON feed, with the bearer token pulled from 1Password by the op CLI |
| `website-security-hardening` | website | live | website, security-headers, csp, hsts, traefik, astro, security.txt, tls, privacy | Harden one public website in phases, from inventory to verification from outside, so it sends a full security header set (HSTS ramp, report-only then enforced CSP, Permissions-Policy, COOP and CORP) and serves security.txt and robots.txt, with no third-party loads before interaction |
<!-- /skills-table -->

`just list --tag traefik`, `just list --group homelab`, `just skeletons`. This table is generated: `just readme`.

## Layout and hierarchy

```
skills/<group>/<group>-<name>/SKILL.md    the pattern; references/ and scripts/ beside it
skills/_archive/                          dormant skills, out of the install path, still in git
templates/SKILL.md                        starting point for a new pattern
scripts/install.sh                        flattening symlink installer with group selection
scripts/skills.py                         inventory, checks, README generation
.claude-plugin/                           plugin + marketplace manifests (one plugin per group)
```

The spec gives you no hierarchy: names must be globally unique and clients scan one flat directory. So hierarchy lives in three places that survive flattening:

1. **Name prefix** = group. `homelab-traefik-ingress`, `mcp-server-scaffold`, `hw-kicad-tamper-mesh`. This is the only taxonomy an agent sees. Prefixes are decided once and never renamed.
2. **Group directory** = install set. Which skills load on which machine. Nothing else.
3. **`metadata.tags`** = for humans and `just list`. Agents never read tags during activation; don't expect them to help triggering.

Current groups: `meta` (tooling for this repo and the context portfolio; exempt from the prefix rule), `homelab`. Add groups by making the directory.

## Adding a pattern

In any agent CLI, right after you've explained the thing:

```
/extract-pattern
```

Or by hand: `just new homelab k3s-bootstrap`, fill in the template, `just check`, `just readme`.

## Conventions

- Description is an activation trigger, not a summary. Name the technologies and the phrases you'd actually say. It is the only thing the agent sees before deciding to load the skill.
- Canonical form is real config copied from a working repo, in `references/` if long. Never prose describing config.
- `metadata.status`: `skeleton` means an agent must not trust it and should say so; `live` means verified against something running; `dormant` means archived.
- `metadata.last-verified` gets bumped when the pattern is confirmed against something running, not when the file is touched.
- Under 200 lines per `SKILL.md`. Reference material in `references/`, deterministic steps in `scripts/`.
- Every installed skill costs ~50 tokens of context per turn in every client (name + description). Past ~100 skills, use install sets or push project-specific patterns into that repo's own `.agents/skills/`.
- A skill nobody has invoked in six months gets `just archive <name>`.
- Nothing private. No hostnames you wouldn't put on a slide, no tokens, no internal IPs. Those belong in the `context` repo or in secrets management.
