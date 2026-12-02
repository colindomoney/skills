---
name: macos-backblaze-diagnostics
description: Diagnose a Backblaze Personal Backup client on macOS that is not uploading, from its own logs and state files under /Library/Backblaze.bzpkg/bzdata, and the Uptime Kuma push monitor (backblaze-endpoint-monitor.sh, local.backblaze-monitor LaunchAgent) that reports it. Use when the Kuma "backup" push monitor is down, when "no backup activity for Nd" appears, for "Backblaze is fine but Kuma says down", "updates aren't being pushed to UK", "is my backup running", "check my Backblaze", "where is the backup queue", "remaining files not going down", or when Backblaze shows "Backup paused until your selected start time".
license: MIT
metadata:
  author: colindomoney
  tags: "macos, backblaze, uptime-kuma, launchd, pmset, dns"
  version: "0.1.0"
  last-verified: "2026-12-02"
  status: live
---

# Backblaze on macOS: why isn't it uploading?

The Backblaze GUI tells you almost nothing ("backed up as of …", a remaining count). The client writes detailed state and per-process logs that answer the real question: are any upload processes (`bztransmit -threadpush`) running, and if not, which stage of the backup pass fails and why. Read those directly. Don't trust the menu bar tick or the remaining count.

## When to use / when not to

- Use when: the Kuma push monitor for a Mac's backup is down; the last backup date is stuck; the remaining count doesn't move; deciding whether Kuma or Backblaze is the broken one.
- Don't use when: setting up Kuma monitors from scratch (`homelab-uptime-kuma-api`); restoring files (use the Backblaze web restore).

## Layout

| What | Where |
|---|---|
| Settings (schedule, throttle) | `/Library/Backblaze.bzpkg/bzdata/bzinfo.xml`, `<do_backup backup_schedule_type=… backup_schedule_detail=…>` |
| Last completed pass | `bzdata/bzreports/bzstat_lastbackupcompleted.xml` `@gmt_millis` |
| Last file uploaded | `bzdata/bzlogs/bzreports_lastfilestransmitted/bzstat_lastfile_transmitted.xml` `@gmt_millis` |
| Remaining count | `bzdata/bzreports/bzstat_remainingbackup.xml` |
| Upload queue (one file per line, path in field 6) | `bzdata/bzbackup/bzdatacenter/bz_todo_YYYYMMDD_0.dat` |
| Next few files | `bzdata/bzreports/bzlist_filesremaining.txt` |
| Service heartbeat (10 min) | `bzdata/bzreports/bzserv_heartbeat.txt` |
| Safety-freeze repair state | `bzdata/bzreports/bzstats_fix_safetyfreezepek.dat` |
| Scheduler log | `bzdata/bzlogs/bzserv/bzservDD.log` |
| Worker log, all bztransmit runs | `bzdata/bzlogs/bztransmit/bztransmitDD.log` (DD = day of month; older days zipped) |

Every bztransmit run logs `called with args: arg1=-<mode>`. Modes seen: `-prepare_bzcombs` (starts a backup pass: index load, scan, todo list), `-threadpush` (the upload workers, hundreds per day when healthy), `-transmit_bzcombs` / `-verify_bzcombs` (end of pass), `-updatebackupstats`, `-fixsafetyfreeze`, `-synchostinfo`, `-testify`, `-fetchclientversionxml`, `-downloadautoupdateifappropriate`, `-silentlistwireless`.

## Canonical form

- `scripts/bz-diagnose.sh`: read-only triage. Prints processes, upload count, last pass/upload, schedule, safety freeze, run types per day, DNS failures per day, how each recent pass ended, bzserv tail, and today's wakes. Pass `queue` to group the todo list by folder.
- `references/backblaze-endpoint-monitor.sh`: the live Kuma push script (copied from `~/Library/Application Support/BackblazeMonitor/`). Exit 0 up, 1 down, 2 config or push failure. Takes `--dry-run` and `--collect`.
- `references/local.backblaze-monitor.plist`: the hourly LaunchAgent (`StartInterval` 3600, logs to `~/Library/Logs/backblaze-monitor.log`).
- Config at `~/.config/backblaze-monitor/config`: `KUMA_PUSH_URL=…/api/push/<token>` (secret), `MAX_HOURS=48`, optional `MAX_COMPLETED_DAYS=7`.

## Steps

1. Is it Kuma or Backblaze? `tail -30 ~/Library/Logs/backblaze-monitor.log`.
   - `down: no backup activity…` means the script ran and Backblaze is stale.
   - `curl: (6)` / `Push to Uptime Kuma failed` means the push itself failed.
   - Exit code: `launchctl print gui/$(id -u)/local.backblaze-monitor | grep 'last exit'`.
2. `sh scripts/bz-diagnose.sh`. Key lines:
   - `threadpush (upload) processes: 0`, and the last file uploaded is days old: not uploading.
   - Run types per day with no `-threadpush` entries: no upload has started on those days.
   - "how recent backup passes ended": the actual failure. See Gotchas.
3. Raw values the monitor uses: `sh references/backblaze-endpoint-monitor.sh --collect`.
4. Fix the cause (usually schedule or sleep, see Gotchas). To change the schedule without the GUI:
   ```sh
   cd /Library/Backblaze.bzpkg/bzdata
   cp -p bzinfo.xml bzinfo.xml.bak-$(date +%Y%m%d)
   sed -i '' 's/backup_schedule_type="once_per_day"/backup_schedule_type="continuously"/' bzinfo.xml
   xmllint --noout bzinfo.xml
   ```
   Valid values (from the bzserv binary): `continuously`, `once_per_day`, `only_when_click_backup_now`. bzserv picks the change up within seconds; its log shows `sched is BzInfo_BackupSchedule_Continuously so spawning bztransmit`.
5. Keep the Mac awake through the pass: `nohup caffeinate -s -i -t 21600 >/dev/null 2>&1 &` (`-s` only holds on mains power).
6. Queue by folder: `sh scripts/bz-diagnose.sh queue`. Caches, package stores and worktrees are candidates for Settings… > Exclusions.

## Gotchas

- **"Backblaze looks fine" is not evidence.** The tick and "You are backed up as of" stay green for days while nothing uploads. `bzserv` running and a fresh heartbeat only prove the service is alive.
- **Kuma's event list shows only status changes.** A monitor that shows "Down" since days ago may still be receiving hourly `status=down` pushes. Check the script log, not Kuma's history.
- **Once-per-day at midnight plus a sleeping Mac means backups never finish.** The pass runs in DarkWake (seconds long). It fails with `Lost four hour lock` / `failed to refresh lock because file mod time changed` (it ran across sleep), or with `Failure while processing -prepare_bzcombs: Could not resolve hostname` (no network in DarkWake). The GUI then says "Backup paused until your selected start time of 12:00 AM". Fix: `continuously` plus awake on power.
- **The monitor's own pushes fail the same way.** `curl: (6) Could not resolve host` happens when launchd runs it during DarkWake. Not a Kuma fault.
- **Nothing uploads for a long time after a pass starts.** `-prepare_bzcombs` first reads `bzfileids.dat` (GBs) with `pausing for 4 seconds to lighten disk I/O`, then scans every selected file (about 25 min for 4.5M files). No `-threadpush` until that finishes.
- **The remaining count is stale.** `bzstat_remainingbackup.xml` is rewritten by `-updatebackupstats`, mostly after a pass. Watch `bzstat_lastfile_transmitted.xml` `@gmt_millis` and the `-threadpush` count instead.
- **Log timestamps are UTC**, not local. File mtimes and `pmset -g log` are local.
- **Counting processes:** `pgrep -f threadpush` matches your own watcher shell, whose command line contains the word. `ps -ax` can be filtered by a sandbox and miss root-owned bz processes. Use `pgrep -x bztransmit`, then `ps -p <pid> -o command=`.
- **Editing `bzinfo.xml`:** Backblaze's files are mode 666 but owned by root, so `sed -i` on `bzinfo.xml` works as the user. Keep a backup copy; the GUI rewrites this file when settings change.
- **Safety freeze is a separate failure.** `-fixsafetyfreeze` runs and `server thinks client is In safety freeze` block uploads too. `Don't need to run self-healing now` in a later run means it has cleared. `C2_bad order in bz_done_ file` errors during prepare are logged in bulk and were not fatal.
- **Don't grep through a wrapper** (rtk, aliases). Call `/usr/bin/grep` explicitly in scripts.
- [not covered] Anything you've hit outside this one incident. Ask the user.

## Verify

```sh
# uploads running and last-upload time advancing
for p in $(pgrep -x bztransmit); do ps -p $p -o command=; done | grep -c ' -threadpush'
grep -o 'gmt_millis="[0-9]*"' /Library/Backblaze.bzpkg/bzdata/bzlogs/bzreports_lastfilestransmitted/bzstat_lastfile_transmitted.xml
# monitor goes green on next run
sh "$HOME/Library/Application Support/BackblazeMonitor/backblaze-endpoint-monitor.sh" --dry-run
```

## References

- `scripts/bz-diagnose.sh`: triage
- `references/backblaze-endpoint-monitor.sh`, `references/local.backblaze-monitor.plist`: live monitor and agent
- Related: `homelab-uptime-kuma-api` (creating the push monitor), `macos-local-network-privacy` (EHOSTUNREACH from launchd/tmux processes)
