#!/usr/bin/env bash
# Fetch the Race2Ride stats feed: GET https://race2ride.app/api/stats with the bearer token.
# Token source, first match wins:
#   1. $R2R_STATS_TOKEN (for hosts without 1Password)
#   2. op read "$R2R_STATS_OP_REF" (default op://AI Agents/Race2Ride stats feed/credential)
# Usage: r2r-stats.sh [jq-filter]     e.g. r2r-stats.sh '.weight.kg'
# Exit: 0 ok, 1 no token, 2 HTTP error (status on stderr).
set -euo pipefail

url="${R2R_STATS_URL:-https://race2ride.app/api/stats}"
ref="${R2R_STATS_OP_REF:-op://AI Agents/Race2Ride stats feed/credential}"

token="${R2R_STATS_TOKEN:-}"
if [[ -z "$token" ]]; then
  if ! command -v op >/dev/null; then echo "no R2R_STATS_TOKEN and no op CLI" >&2; exit 1; fi
  token="$(op read "$ref")" || { echo "op read failed for $ref (signed in? item exists?)" >&2; exit 1; }
fi

body="$(mktemp)"; trap 'rm -f "$body"' EXIT
code="$(curl -sS -o "$body" -w '%{http_code}' -H "Authorization: Bearer $token" -H 'Accept: application/json' "$url")"
if [[ "$code" != 200 ]]; then echo "HTTP $code from $url" >&2; exit 2; fi

if [[ $# -gt 0 ]]; then jq "$1" "$body"; elif command -v jq >/dev/null; then jq . "$body"; else cat "$body"; echo; fi
