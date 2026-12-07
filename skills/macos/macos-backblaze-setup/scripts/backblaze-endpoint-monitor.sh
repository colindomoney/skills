#!/bin/sh
# Report this Mac's Backblaze backup health to an Uptime Kuma push monitor.
# Reads the local client's own status files; needs nothing beyond macOS.
#
#   backblaze-endpoint-monitor.sh            check, then push to Kuma if configured
#   backblaze-endpoint-monitor.sh --dry-run  check and print; never push
#   backblaze-endpoint-monitor.sh --collect  print the raw values used, for diagnosis
#
# Exit: 0 up, 1 down, 2 configuration or push failure.
# Test overrides: BZDATA, NOW_MS, BZSERV_RUNNING (1/0), BBM_CONFIG.
set -u
PATH=/usr/bin:/bin:/usr/sbin:/sbin

BZDATA=${BZDATA:-/Library/Backblaze.bzpkg/bzdata}
CONFIG=${BBM_CONFIG:-$HOME/.config/backblaze-monitor/config}
MODE=${1:-check}

REP=$BZDATA/bzreports
COMPLETED_XML=$REP/bzstat_lastbackupcompleted.xml
TRANSMITTED_XML=$BZDATA/bzlogs/bzreports_lastfilestransmitted/bzstat_lastfile_transmitted.xml
REMAINING_XML=$REP/bzstat_remainingbackup.xml
HEARTBEAT_TXT=$REP/bzserv_heartbeat.txt
VERSION_TXT=$REP/bzserv_version.txt

# Print an XML attribute only if it is all digits; xmllint returns empty with
# exit 0 for a missing attribute, so emptiness must be checked here.
xml_number() {
    v=$(xmllint --xpath "string($2)" "$1" 2>/dev/null) || return 1
    case $v in ''|*[!0-9]*) return 1 ;; esac
    printf '%s' "$v"
}

file_number() {
    [ -r "$1" ] || return 1
    v=$(tr -d '[:space:]' < "$1")
    case $v in ''|*[!0-9]*) return 1 ;; esac
    printf '%s' "$v"
}

config_value() {
    [ -r "$CONFIG" ] || return 0
    grep -E "^$1=" "$CONFIG" | tail -n 1 | cut -d= -f2-
}

# Milliseconds as a short age, e.g. 5.2h or 14.1d.
age() {
    awk -v ms="$1" 'BEGIN { if (ms < 0) ms = 0; h = ms / 3600000; if (h < 48) printf "%.1fh", h; else printf "%.1fd", h / 24 }'
}

utc() {
    date -u -r "$(( $1 / 1000 ))" +%Y-%m-%dT%H:%MZ
}

NOW_MS=${NOW_MS:-$(( $(date +%s) * 1000 ))}

if [ "$MODE" = "--collect" ]; then
    echo "host=$(scutil --get LocalHostName 2>/dev/null || hostname -s)"
    echo "now_ms=$NOW_MS"
    echo "bzserv_running=$(pgrep -x bzserv >/dev/null && echo 1 || echo 0)"
    echo "completed_ms=$(xml_number "$COMPLETED_XML" '//lastbackupcompleted/@gmt_millis' || echo missing)"
    echo "transmitted_ms=$(xml_number "$TRANSMITTED_XML" '//lastfile_transmitted/@gmt_millis' || echo missing)"
    echo "remaining_files=$(xml_number "$REMAINING_XML" '//remaining/@remainingnumfilesforbackup' || echo missing)"
    echo "remaining_bytes=$(xml_number "$REMAINING_XML" '//remaining/@remainingnumbytesforbackup' || echo missing)"
    echo "heartbeat_ms=$(file_number "$HEARTBEAT_TXT" || echo missing)"
    echo "version=$(head -n 1 "$VERSION_TXT" 2>/dev/null || echo missing)"
    echo "bzdata=$BZDATA exists=$([ -d "$BZDATA" ] && echo yes || echo no)"
    echo "Backblaze folders under /Library:"; ls -d /Library/Backblaze* 2>/dev/null || echo "  none"
    echo "processes starting bz:"; pgrep -l '^bz' || echo "  none"
    echo "file mtimes:"
    ls -lT "$REP" "$(dirname "$TRANSMITTED_XML")" 2>&1 | grep -v '\.zip$\|\.log$'
    exit 0
fi

MAX_HOURS=$(config_value MAX_HOURS)
MAX_HOURS=${MAX_HOURS:-48}
case $MAX_HOURS in ''|*[!0-9]*|0) echo "MAX_HOURS must be a positive whole number" >&2; exit 2 ;; esac
MAX_COMPLETED_DAYS=$(config_value MAX_COMPLETED_DAYS)
MAX_COMPLETED_DAYS=${MAX_COMPLETED_DAYS:-7}
case $MAX_COMPLETED_DAYS in ''|*[!0-9]*|0) echo "MAX_COMPLETED_DAYS must be a positive whole number" >&2; exit 2 ;; esac

if [ -n "${BZSERV_RUNNING:-}" ]; then running=$BZSERV_RUNNING
elif pgrep -x bzserv >/dev/null; then running=1
else running=0
fi

read_timestamps() {
    completed=$(xml_number "$COMPLETED_XML" '//lastbackupcompleted/@gmt_millis') || completed=
    transmitted=$(xml_number "$TRANSMITTED_XML" '//lastfile_transmitted/@gmt_millis') || transmitted=
}
read_timestamps
# The client rewrites these files in place; a read can land mid-write. Try once more.
if [ -z "$completed" ] || [ -z "$transmitted" ]; then
    sleep "${BBM_RETRY_SECONDS:-3}"
    read_timestamps
fi
remaining=$(xml_number "$REMAINING_XML" '//remaining/@remainingnumfilesforbackup') || remaining='?'
heartbeat=$(file_number "$HEARTBEAT_TXT") || heartbeat=
version=$(head -n 1 "$VERSION_TXT" 2>/dev/null | tr -cd '0-9.') || version=

# Latest evidence that data reached Backblaze: a completed pass or an uploaded file.
latest=${completed:-0}
if [ -n "$transmitted" ] && [ "$transmitted" -gt "$latest" ]; then latest=$transmitted; fi

status=up
reason=
if [ "$running" != 1 ]; then
    status=down; reason="Backblaze service (bzserv) is not running"
elif [ "$latest" -eq 0 ]; then
    status=down; reason="cannot read backup timestamps in $BZDATA"
elif [ "$latest" -gt $(( NOW_MS + 300000 )) ]; then
    status=down; reason="backup timestamp is in the future; check the clock"
elif [ $(( NOW_MS - latest )) -gt $(( MAX_HOURS * 3600000 )) ]; then
    status=down; reason="no backup activity for $(age $(( NOW_MS - latest ))) (limit ${MAX_HOURS}h)"
elif [ -n "$completed" ] && [ $(( NOW_MS - completed )) -gt $(( MAX_COMPLETED_DAYS * 86400000 )) ]; then
    # Uploading, but never finishing a pass: a backlog that is not clearing.
    status=down; reason="no completed backup for $(age $(( NOW_MS - completed ))) (limit ${MAX_COMPLETED_DAYS}d) despite recent uploads"
fi

ago() {
    if [ -n "$1" ]; then printf '%s ago' "$(age $(( NOW_MS - $1 )))"; else printf '%s' "$2"; fi
}
if [ -n "$completed" ]; then done_at="$(utc "$completed") ($(ago "$completed"))"; else done_at=never; fi
detail="completed $done_at; last upload $(ago "$transmitted" unknown); remaining $remaining files"
detail="$detail; heartbeat $(ago "$heartbeat" unknown); client ${version:-unknown}"
msg="${reason:+$reason. }$detail"

echo "$status: $msg"

[ "$status" = up ] && code=0 || code=1
[ "$MODE" = "--dry-run" ] && exit $code

url=$(config_value KUMA_PUSH_URL)
if [ -z "$url" ]; then
    echo "No KUMA_PUSH_URL in $CONFIG; nothing pushed" >&2
    exit 2
fi
case $url in https://*|http://*) ;; *) echo "KUMA_PUSH_URL must be an http(s) URL" >&2; exit 2 ;; esac
if ! curl -fsS -o /dev/null -m 20 --retry 3 --retry-delay 10 --retry-connrefused \
        -G "${url%%\?*}" --data-urlencode "status=$status" --data-urlencode "msg=$msg" --data-urlencode "ping="; then
    echo "Push to Uptime Kuma failed" >&2
    exit 2
fi
exit $code
