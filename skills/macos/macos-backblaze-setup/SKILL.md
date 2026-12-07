---
name: macos-backblaze-setup
description: Set up Backblaze Personal Backup on a Mac the house way. This covers folder exclusions written straight into /Library/Backblaze.bzpkg/bzdata/bzinfo.xml with bzserv stopped, and an hourly LaunchAgent (local.backblaze-monitor) that reads the client's bzreports status files and pushes up/down to an Uptime Kuma push monitor. Use when setting up a new Mac, when asked to "set up Backblaze", "exclude folders from Backblaze", "add Backblaze exclusions", "set up the backup monitoring", "Backblaze monitor", or "install the Backblaze monitor". For a monitor that is down or a backup that is not uploading, use macos-backblaze-diagnostics instead.
license: MIT
metadata:
  author: colindomoney
  tags: "macos, backblaze, launchd, uptime-kuma, monitoring, backup"
  version: "0.1.0"
  last-verified: "2026-12-07"
  status: live
---

# Backblaze on a Mac: exclusions and Kuma monitoring

There are two parts, and they are independent.

1. **Exclusions.** Folders that can be rebuilt (repos, toolchains, caches, model files) are kept out of the backup. They are added as `<bzdirfilter>` lines in `bzinfo.xml`, and the file is edited with the daemon stopped. This is quicker than adding 17 folders through the app's Settings > Exclusions dialog, and the result is the same.
2. **Monitor.** A shell script runs every hour from a LaunchAgent. It reads Backblaze's own status files, decides whether the backup is up or down, and pushes the result to an Uptime Kuma push monitor. Kuma also alerts when the pushes stop, so the alert still fires if the Mac is off.

## When to use / when not to

- **Use when:** setting up a new Mac, adding or changing exclusions, installing or fixing the monitor, or when Kuma's Backblaze monitor turns red.
- **Don't use when:** you need a file back. Restores go through the Backblaze web UI or the app.
- **Don't use when:** the monitor is red or uploads have stalled. That is `macos-backblaze-diagnostics`.
- **Don't use when:** you're backing up Hermes. That is a separate job: `hermes-macos-nas-backup`.

## The canonical form

- `scripts/backblaze-endpoint-monitor.sh` is the monitor script, copied byte for byte from mbm4mini. It is checked against the running copy with `cmp`.
- `scripts/install-monitor.sh KUMA_PUSH_URL` installs the script, writes the config (mode 600, and only if there isn't one already), writes the LaunchAgent plist from `$HOME`, and loads it.
- `scripts/add-exclusions.py BZINFO HOME LIST` adds the exclusion lines. It skips folders already listed, so re-running it does no harm.
- `references/exclusions.txt` is the current list of excluded folders, plus the ones still undecided.

Each exclusion line in `bzinfo.xml` looks like this:

```xml
<bzdirfilter dir="/users/colind/.cache/" whichfiles="none" />
```

The monitor's files:

| File | Purpose |
|---|---|
| `~/Library/Application Support/BackblazeMonitor/backblaze-endpoint-monitor.sh` | The check script |
| `~/Library/LaunchAgents/local.backblaze-monitor.plist` | Runs the script every 3600 seconds and when you log in |
| `~/.config/backblaze-monitor/config` | `KUMA_PUSH_URL=`, `MAX_HOURS=48` and optionally `MAX_COMPLETED_DAYS=7`; mode 600 |
| `~/Library/Logs/backblaze-monitor.log` | One line per run, e.g. `up: completed 2026-12-07T16:02Z (0.4h ago); last upload 0.5h ago; remaining 0 files; ...` |

The script reports down if any of these hold:

- `bzserv` is not running.
- The backup timestamps can't be read.
- A timestamp is in the future.
- Nothing has finished or uploaded within `MAX_HOURS`.
- Files are still uploading, but no full backup has finished within `MAX_COMPLETED_DAYS`.

Its exit codes: 0 means up, 1 means down, 2 means a problem with the config or with the push to Kuma.

## Steps: exclusions

1. Backblaze must be installed and signed in, and must have finished its first scan, which is what creates `bzinfo.xml`. Check the file is valid: `xmllint --noout /Library/Backblaze.bzpkg/bzdata/bzinfo.xml`.
2. The user stops the daemon. It needs sudo, so give them the command to run in Terminal.app:
   `sudo launchctl bootout system/com.backblaze.bzserv`
   Check it stopped: `launchctl print system/com.backblaze.bzserv 2>&1 | head -1` should print `Bad request.` or `Could not find service`.
3. Back up the file: `cp -p /Library/Backblaze.bzpkg/bzdata/bzinfo.xml ~/bzinfo.xml.bak-$(date +%Y%m%d)`
4. Add the folders. Use sudo only if the file isn't writable; on mbm4mini it is mode 666.
   `python3 -I scripts/add-exclusions.py /Library/Backblaze.bzpkg/bzdata/bzinfo.xml "$HOME" references/exclusions.txt`
   Then run `xmllint --noout` on the file again.
5. The user starts the daemon again:
   `sudo launchctl bootstrap system /Library/LaunchDaemons/com.backblaze.bzserv.plist`
6. Check it worked, using the commands under Verify.

## Steps: monitor

1. In Uptime Kuma (`https://dashboard.domoney.online`), the user creates a new **Push** monitor for this Mac with a heartbeat interval of 3600 seconds, and copies its push URL. Each Mac gets its own monitor.
2. Run `scripts/install-monitor.sh '<push URL>'`. It can take the URL with `?status=up&msg=OK&ping=` still on the end, because the script strips everything after `?`.
3. If this Mac hasn't finished its first full backup yet, leave `MAX_COMPLETED_DAYS` out of the config. A first backup can take more than a week.
4. Test it: `/bin/sh "$HOME/Library/Application Support/BackblazeMonitor/backblaze-endpoint-monitor.sh" --collect`. No value should say `missing`. Then run it with `--dry-run`. Then run it with no argument, which pushes to Kuma.

## Gotchas

- **Stopping `bzserv` is the cautious route.** The exclusions on mbm4mini were added with it stopped. The diagnostics skill changed the schedule with `sed -i` while it was running, and the change was picked up within seconds. The Backblaze app rewrites this file when you change settings in it, so either way keep a backup and check the lines are still there afterwards.
- **Paths are lowercase with a trailing `/`.** `Documents/Repos` goes in as `documents/repos/`. Use the format the file already uses.
- **The file's layout differs between Macs.** On one Mac the `dir="/" whichfiles="all"` line was first; on another, the exclusions sat above it. So insert before `</do_backup>`, never after a particular line.
- **Write over the file in place; don't replace it.** Replacing it can change its owner or mode. Don't touch `bzinfo.xml.sidecopy`; Backblaze maintains it.
- **The daemon needs sudo; the agent doesn't have it.** Hand the user the stop and start commands and wait for them to say it's done.
- **One Kuma monitor per Mac.** If two Macs push to the same monitor, the healthy one keeps it green and hides the broken one.
- **The push token is a secret.** Don't print it, log it or commit it. Show the config with the token masked: `sed -E 's#(push/)[^?[:space:]]+#\1<TOKEN>#'`.
- **The monitor is a user LaunchAgent.** It only runs while the user is logged in. Kuma's missed-push alert covers the gaps.
- **Status files can be read mid-write.** The client rewrites its XML files in place. The script tries a second time after 3 seconds; don't take that retry out.
- **A folder that doesn't exist yet can still be listed.** The exclusion does no harm, and takes effect if the folder appears later (as with `.bun`).
- **After changing exclusions, `remaining N files` can jump** (from 0 to 78,058 on mbm4mini on 7 Dec 2026). Report the number; don't assume the cause.

## Verify

Exclusions:

```bash
X=/Library/Backblaze.bzpkg/bzdata/bzinfo.xml
launchctl print system/com.backblaze.bzserv | grep -E '^\s*(state|pid) ='       # state = running
grep -c "$(echo $HOME | tr A-Z a-z)/" $X                                          # count in exclusions.txt
grep -rh 'found [0-9]* bzdirfilter' /Library/Backblaze.bzpkg/bzdata/bzlogs | sort | tail -2
```

The last log line should be newer than the restart, and its count should be higher than before by the number of folders added. On mbm4mini it went from 17 (the defaults) to 34.

Monitor:

```bash
launchctl print gui/$(id -u)/local.backblaze-monitor | grep -E 'last exit code|run interval'   # 0, 3600 seconds
tail -3 ~/Library/Logs/backblaze-monitor.log                                                  # a recent "up:" line
launchctl kickstart -k gui/$(id -u)/local.backblaze-monitor                                   # run it now
```

The Kuma monitor should be green, with the log line as its message.

## Undo

- **Exclusions:** stop `bzserv`, run `sudo cp` to put the backup copy back over `bzinfo.xml`, and start `bzserv` again.
- **Monitor:** run `launchctl bootout gui/$(id -u)/local.backblaze-monitor`, delete the plist, then pause or delete the Kuma monitor. If you don't, it goes red within the hour.

## References

- `references/exclusions.txt`: the excluded folders, and the ones still undecided.
- The user's notes: `~/Documents/Obsidian Vault/00 Inbox/Backblaze exclusions on a new Mac.md` and `.../Backblaze backup monitor - setting it up on a new Mac.md`.
- Related: `macos-backblaze-diagnostics`, for when the monitor is down or uploads have stalled. It holds the same monitor script under `references/`.
- Related: `homelab-uptime-kuma-api`, for creating push monitors from a script instead of the UI.
