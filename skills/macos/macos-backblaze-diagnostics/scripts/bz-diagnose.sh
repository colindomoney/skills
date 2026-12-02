#!/bin/sh
# Read-only triage of the Backblaze Personal Backup client on macOS.
# Answers: is it uploading, and if not, which stage is failing and why.
#   sh bz-diagnose.sh            summary
#   sh bz-diagnose.sh queue      also group the upload queue by folder
set -u
B=/Library/Backblaze.bzpkg/bzdata
REP=$B/bzreports
TX=$B/bzlogs/bztransmit
SV=$B/bzlogs/bzserv
LAST_TX=$B/bzlogs/bzreports_lastfilestransmitted/bzstat_lastfile_transmitted.xml
G=/usr/bin/grep   # bypass any grep wrapper/alias

ms_to_local() { date -r "$(( $1 / 1000 ))" '+%Y-%m-%d %H:%M %Z'; }
attr() { xmllint --xpath "string($2)" "$1" 2>/dev/null; }

echo "== now: $(date '+%Y-%m-%d %H:%M %Z')  (Backblaze log timestamps are UTC)"

echo "== processes"
# Select by exact process name, then read args per PID. pgrep -f matches any
# shell whose command line mentions "threadpush"; ps -ax can be filtered by a
# sandbox and miss root-owned processes. pgrep -x + ps -p avoids both.
bzcmds() { for p in $(pgrep -x "$1"); do printf '%s ' "$p"; ps -p "$p" -o command=; done; }
for n in bzserv bzbmenu bzfilelist bztransmit; do bzcmds $n; done | cut -c1-100
echo "threadpush (upload) processes: $(bzcmds bztransmit | $G -c ' -threadpush')"

echo "== progress"
c=$(attr "$REP/bzstat_lastbackupcompleted.xml" '//lastbackupcompleted/@gmt_millis')
t=$(attr "$LAST_TX" '//lastfile_transmitted/@gmt_millis')
[ -n "$c" ] && echo "last completed pass: $(ms_to_local "$c")"
[ -n "$t" ] && echo "last file uploaded:  $(ms_to_local "$t")"
echo "remaining (stale until stats refresh): $(attr "$REP/bzstat_remainingbackup.xml" '//remaining/@remainingnumfilesforbackup') files, $(attr "$REP/bzstat_remainingbackup.xml" '//remaining/@remainingnumbytesforbackup') bytes"
echo "heartbeat: $(ms_to_local "$(tr -dc 0-9 < "$REP/bzserv_heartbeat.txt")")  client $(head -n1 "$REP/bzserv_version.txt")"

echo "== schedule"
$G -o -E 'backup_schedule_type="[^"]*"|backup_schedule_detail="[^"]*"|backup_on_battery="[^"]*"|net_throttle="[^"]*"' "$B/bzinfo.xml" | tr '\n' ' '; echo

echo "== safety freeze / defcon"
cat "$REP/bzstats_fix_safetyfreezepek.dat" 2>/dev/null | tr -d '\n '; echo
$G -o 'most_critial_volume_defcon="[0-9]*"\|vol_last_file_pushed_in_days="[0-9]*"' "$REP/bzdefcon.xml" | tr '\n' ' '; echo

echo "== bztransmit run types per day (no -threadpush = nothing uploaded that day)"
for f in $(ls -tr "$TX"/bztransmit*.log | tail -4); do
  printf '%s: ' "$(basename "$f")"
  $G -h 'called with args' "$f" | $G -o 'arg1=[^ ]*' | sort | uniq -c | awk '{printf "%s%s ", $2, "x"$1}'; echo
done

echo "== DNS failures per day"
for f in $(ls -tr "$TX"/bztransmit*.log | tail -4); do
  printf '%s: %s\n' "$(basename "$f")" "$($G -c 'Could not resolve host' "$f")"
done

echo "== how recent backup passes ended"
LOGS=$(ls -tr "$TX"/bztransmit*.log)   # day-numbered names; glob order is wrong across month ends
for p in $($G -h 'arg1=-prepare_bzcombs' $LOGS | awk '{print $3}' | tail -5); do
  echo "-- pid $p"
  $G -h " $p - " $LOGS | sed -n '1p' | cut -c1-24
  $G -h " $p - " $LOGS | $G -E 'ERROR|Normal return' | $G -v 'fetch of url' | tail -2 | cut -c1-200
done

echo "== bzserv tail"
tail -5 "$(ls -t "$SV"/bzserv*.log | head -1)" | cut -c1-180

echo "== sleep around now (backups at night fail in DarkWake)"
pmset -g | $G -E ' sleep |powernap'
pmset -g log | $G -E "^$(date +%Y-%m-%d) .*(DarkWake to FullWake| Wake  +Wake from)" | tail -5 | cut -c1-80

if [ "${1:-}" = queue ]; then
  T=$(ls -t "$B"/bzbackup/bzdatacenter/bz_todo_*.dat 2>/dev/null | head -1)
  echo "== queue $T"
  wc -l < "$T"
  cut -f6 "$T" | awk -F/ '{print "/"$2"/"$3"/"$4"/"$5}' | sort | uniq -c | sort -rn | head -20
fi
