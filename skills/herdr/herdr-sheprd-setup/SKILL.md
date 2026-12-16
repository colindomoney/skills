---
name: herdr-sheprd-setup
description: "Set up, audit, debug and repair Herdr TUI, the official Herdr App, standalone herdr-core (hc) and Sheprd on macOS and Linux, working out which daemon owns each session without disturbing live ones. Use when asked to check or confirm a Herdr or Sheprd setup, for hc command not found, hc machine add failing, an empty Herdr App or missing workspaces, competing herdr-core installs, a Sheprd.app code signature failure, SSH host enrolment, npm or agents missing in Sheprd, or Sheprd Agent setup in a macOS guest. To drive panes and agents in a running Herdr, use the herdr skill."
license: MIT
metadata:
  author: colindomoney
  tags: "herdr, sheprd, herdr-core, hc, macos, linux, codesign, ssh"
  version: "0.1.0"
  last-verified: "2026-12-16"
  status: live
---

# Set up Herdr and Sheprd

Work on the requested machine as its normal login user. Distinguish a workstation, an SSH target and a VM guest. Use the host's actual architecture and current vendor instructions. Keep the original TUI on machines that use it. For new machines default to standalone core and add only requested clients. Never infer permission to enrol other hosts from a local setup request.

## 1. Establish a baseline

Run this block in Bash. It lists metadata without starting daemons, reading scrollback or logging in remotely. Repeat after changes. Missing tools or denied process inspection leave gaps in the evidence.

```bash
(
printf 'Platform: '; uname -sm
for cmd in herdr herdr-app sheprd herdr-core hc node npm codex claude; do
  type -a "$cmd" 2>/dev/null || printf '%s missing from PATH\n' "$cmd"
done
for dir in "$HOME/.local/bin" /opt/homebrew/bin /usr/local/bin /usr/bin; do
  for name in hc herdr-core herdr herdr-app sheprd; do
    f="$dir/$name"
    if [ -e "$f" ] || [ -L "$f" ]; then ls -ldi "$f"; fi
  done
done
if [ "$(uname -s)" = Darwin ]; then
  for app in /Applications/{Herdr,Sheprd}.app "$HOME"/Applications/{Herdr,Sheprd}.app; do
    [ -d "$app" ] || continue
    echo "$app"
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist"
    ls -li "$app/Contents/MacOS/" | grep -Ei 'herdr|sheprd'
  done
fi
cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
state="${XDG_STATE_HOME:-$HOME/.local/state}"
for root in "$cfg/herdr" "$cfg/herdr-app" "$state/herdr-core" "$state/herdr/gpui"; do
  [ -d "$root" ] || continue
  find "$root" -maxdepth 3 -type s -print
done
if command -v lsof >/dev/null; then
  lsof -nP -R -a -d txt -c herdr -c Herdr -c sheprd -c hc |
    grep -Ei '/(herdr(-core|-app)?|hc|sheprd(-acp|-notify)?)$' || :
  # No awk here: skill loaders replace dollar-digit fields with the slash command's arguments.
  lsof -nP -U | grep -Ei '^(herdr|sheprd|hc )' | grep '\.sock$' | grep -v '/herdr-ssh-' |
    while read -r cmd pid rest; do printf '%s %s %s\n' "$cmd" "$pid" "${rest##* }"; done | sort -u
else
  ps -eo pid,ppid,comm | grep -Ei 'herdr|sheprd| hc$' || :
fi
)
```

Inspect executable provenance before running unfamiliar binaries. Check `herdr --version`, `herdr-core --version`, `hc --version`, and `sheprd --build-info` where available. A command named hc can belong to another product. Compare resolved paths with `ls -liL` and `cmp -s`. In zsh compare `whence -va hc herdr-core` in the actual terminal with a fresh login shell. A sandbox can hide process details or deny socket access. Record unavailable checks explicitly.

| Layer | What proves ownership |
|---|---|
| Original Herdr | TUI and server share the herdr executable. Look for herdr.sock, herdr-client.sock and session.json under the Herdr config directory. Use `herdr status server` when supported. |
| New core | Look for default.sock, a holder socket and terminals.json under the selected core session. Check `hc server status` first. With a running core, use `hc ls --table` (0.1.23+; plain `hc ls` on older cores) and `hc machine ls`. |
| Official Herdr App | Look for Herdr.app, its herdr-app socket and a core client child. Check the space and terminal IDs in the active session. |
| Sheprd | Check its running app with `sheprd status` and `sheprd host list` after checking help. Inspect the terminal backend per pane. Its own control.sock is separate from either terminal daemon. |

A saved socket path alone proves little. On macOS use `lsof -nP -U` locally, matching one endpoint's arrow value to the peer DEVICE and PID. Follow child clients with `lsof -R`. On Linux use `ss -xnp` if available. Match session names and UID. Report the executable path, daemon, holder and clients separately. Keep private paths, host labels and terminal content out of shared logs.

## 2. Install or repair with minimal disruption

For audit-only requests stop before changes. For setup, inventory existing files including dangling links. Record paths, versions and the previous PATH order. Keep changes per user. Leave working TUI installations, live daemons, SSH profiles and signed app bundles intact.

1. If hc and herdr-core resolve to the same working standalone executable, skip installation. If only one exists independently, add the missing name using the block below. If either resolves inside Sheprd.app, install a separately managed core before making aliases. Avoid making a permanent alias to a cask-owned binary.
2. For a fresh core, check [Herdr's install page](https://herdr.dev/core/) and the [upstream README](https://github.com/herdrdev/herdr-core). Fetch the installer into a private temporary directory with `curl -fsSL --proto '=https' --proto-redir '=https' https://releases.herdr.dev/core/install.sh -o "$tmp/install.sh"` after `tmp=$(mktemp -d)`. Inspect the script, target architecture, verification and destinations. Run `sh "$tmp/install.sh"` only after checking it won't overwrite another installation or follow a link into an app bundle. If it would, use the vendor's supported destination option or a verified standalone release. Stop on a signature or checksum failure. Do not copy an unverified binary, defeat Gatekeeper or assume a version from a different machine.
3. For an existing verified standalone binary in ~/.local/bin, run the following Bash block. It only links a missing name to a regular executable there. For standalone packages elsewhere, verify ownership and use their supported link mechanism. Resolve conflicts individually.

```bash
(
set -eu
cd "$HOME/.local/bin"
if [ -x ./herdr-core ] && [ ! -L ./herdr-core ]; then src=herdr-core; dst=hc
elif [ -x ./hc ] && [ ! -L ./hc ]; then src=hc; dst=herdr-core
else echo 'Inspect the standalone installation first'; exit 1; fi
[ -f "$src" ] || exit 1
case "$("./$src" --version)" in "hc "*|"herdr-core "*) ;; *) echo 'Unexpected CLI'; exit 1;; esac
if [ -e "$dst" ] || [ -L "$dst" ]; then
  [ "$src" -ef "$dst" ] || { echo "Conflict at $dst"; exit 1; }
else
  ln -s "$src" "$dst"
fi
"./$dst" --version
)
```

4. Put ~/.local/bin before Homebrew in the appropriate login PATH if necessary. For zsh use `typeset -U path PATH` then `path=("$HOME/.local/bin" $path)` after other PATH setup in ~/.zprofile. For Bash inspect which login file is read and prepend once. Back up changed files, preserve existing shell customisations, and verify in a fresh shell. Clear the existing shell's command cache with `rehash` or `hash -r`. Never use sudo for per-user links.
5. Install the [official app](https://herdr.dev/download/) only when wanted. On a Mac requesting Sheprd, verify [its current installation instructions](https://github.com/sheprd-labs/sheprd) and inspect `brew info --cask sheprd-labs/tap/sheprd` before `brew install --cask sheprd-labs/tap/sheprd`. Check cask-owned links again afterwards. Use the upstream platform build on supported Linux desktops. A headless host only needs the requested runtime. For legacy TUI setup use [Herdr TUI releases](https://github.com/herdrdev/herdr/releases) and preserve the known working version.
6. Verify both CLI names, versions, `hc machine add --help` and previous workspaces. A PATH change affects future launches. Use process paths to verify GUI selection after a planned relaunch. Report an old live daemon separately. Avoid restarting an active server to make paths match. Before any migration test reconnection and recovery with disposable work, including agent continuity after reboot if required.

## 3. Debug by symptom

- **Missing hc** — If `herdr-core --version` prints hc, the long command already works. Run `herdr-core machine ls` on a running core. Check aliases, symlinks, login PATH and pasted non-breaking spaces. If the error quotes a whole command, retype it with ASCII spaces.
- **Empty official app** — Compare the legacy session and core terminal list. The clients have separate layouts and machine registries. In Sheprd check the selected host, backend and session. A new backend setting may affect only new panes. Do not import JSON between runtimes.
- **Several core processes** — Compare executable inodes, PPIDs and holder sockets. A holder can survive an upgrade. A second PID alone does not prove a second competing server. Check app signatures on the actual Mac with `codesign --verify --deep --strict --verbose=2 /Applications/Sheprd.app`. If validation fails, compare with a trusted distribution and plan repair separately.
- **Sheprd.app seal broken by its core** — If deep verification names only the nested herdr-core, run `codesign -dvv` on that file and on the app. A valid Herdr, Inc. signature on the core inside an app signed by Sheprd's developer fits an in-place core replacement, but does not identify what replaced it. Compare the file's ctime with the core daemon's start time. Reinstalling the cask should restore the seal (untested). Plan it around live core terminals.
- **Standalone core goes stale** — A ~/.local/bin/herdr-core copied out of Sheprd.app is not managed by the cask. Compare `--version` and `cmp -s` against the bundled copy after every Sheprd or Herdr App upgrade. The daemon can run from one path while new clients launch from the other.
- **SSH add fails** — Compare `ssh -G "$target" | grep -E '^(hostname|user|port|proxyjump) '` for the exact aliases. With permission to contact the host, use `ssh -o BatchMode=yes -o ConnectTimeout=8 "$target" 'uname -sm; command -v herdr; command -v herdr-core; command -v hc'`. Inspect individual results. Verify host keys through a trusted channel. Use `herdr machine list` for legacy and `hc machine ls` for core. Enrol only the requested backend with `herdr machine add "$target"` or `hc machine add "$target"` in an interactive terminal. Check local help first. Treat remote installs as changes to that host. Avoid automatic --install on first contact. Never copy a Darwin executable to Linux.
- **Agent says npm missing** — Check the exact row under Agents & chat and its selected host. Compare `command -v node npm claude codex gemini copilot` in that terminal, a clean login shell and the GUI environment. NVM often loads only in .zshrc. If required, expose the managed Node path in the login environment and verify discovery again. Do not reinstall unrelated agents. Model discovery alone does not confirm authentication.
- **Guest setup stalls** — In the guest check Finder → Go → Computer and /Volumes. On the host check Sheprd.app/Contents/Resources/MachineAgent.img. Consult the matching tag's [VM guide](https://github.com/sheprd-labs/sheprd/blob/main/docs/cli.md#working-inside-a-virtual-mac) and scripts/build-machine-agent.sh. Some releases omit the disk. Prefer a vendor installer or build the matching tag after review. Install in the guest only. Check `sheprd machine agent default` on the host using the actual VM name, and `launchctl print "gui/$(id -u)/so.pen.sheprd.machine-agent"` inside the guest. A successful handshake means the guest agent answers over vsock. Check input and capture permissions separately.
- **Empty Accessibility list** — On macOS 27.3 check Privacy & Security → System & App Protection Override for Sheprd Agent. Earlier versions may use Device Control and Data Access or Accessibility. Confirm against [Apple's guidance](https://support.apple.com/en-us/149699). Explain the scope before granting control or screen recording. Check the guest's setup ticks. Save a clean image only when requested and free of credentials. Closing a VM tab can leave it running.

## 4. Close out

Summarise observed state, changes, verification and unresolved items for each host. Roll back only links created during this run after checking their exact targets with readlink. Restore only your PATH edits. Keep the independent binary until all consumers have been checked. Never delete a session, replace a live socket, uninstall a cask or stop a daemon as a diagnostic shortcut.
