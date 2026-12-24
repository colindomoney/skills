---
name: website-race2ride-stats
description: Read Colin's live Race2Ride health and fitness numbers (weight, 7-day trend, fitness/fatigue/form, sleep, steps, recovery, ketones and GKI, meditation) from the race2ride.app /api/stats JSON feed, with the bearer token pulled from 1Password by the op CLI. Use when asked "what's my weight", "how did I sleep", "how many steps", "what's my recovery", "what's my form", "pull my Race2Ride stats", "call the stats endpoint", or when building a widget, TRMNL screen, report or script on top of race2ride.app data.
license: MIT
metadata:
  author: colindomoney
  tags: "website, race2ride, 1password, curl, json"
  version: "0.3.0"
  last-verified: "2026-12-24"
  status: live
---

# Race2Ride stats feed

Two read-only GETs: `/api/stats` returns the board's headline numbers and `/api/stats/history` returns them day by day. They are the only part of race2ride.app's API that take a token instead of a login session, and that is deliberate: nothing else on `/api` is reachable without the owner's browser session, and this skill must not be used to look for a way round that.

## When to use / when not to

- Use when: you need the current headline numbers (latest weight, fitness/form, last night's sleep, latest ketone reading, recent meditation) from anywhere with `op` or the token.
- Use the history route (below) for trends over 1 to 365 days, with the same token.
- Don't use when: you need an arbitrary metric series or intraday detail. Those live behind the logged-in site (`/timeline`, `/charts`); there is no token route to them, by policy.

## The canonical form

```bash
curl -s -H "Authorization: Bearer $(op read 'op://AI Agents/Race2Ride stats feed/credential')" \
  https://race2ride.app/api/stats | jq .
```

Or the bundled script, which picks the token up from `$R2R_STATS_TOKEN` or 1Password and takes an optional jq filter:

```bash
scripts/r2r-stats.sh                 # whole document
scripts/r2r-stats.sh '.sleep'        # one block
scripts/r2r-stats.sh '.weight.kg'    # one value
```

Overrides: `R2R_STATS_TOKEN` (skip 1Password), `R2R_STATS_OP_REF` (different item), `R2R_STATS_URL`.

A real reply (2026-11-27):

```json
{"schemaVersion":1,"generated_at":"2026-11-27T11:40:35Z",
 "weight":{"as_of":"2026-07-13","kg":93.6,"mean_7d_kg":94.8,"delta_7d_kg":null,"target_kg":96.0,
           "trend_14d":[null,null,null,null,null,null,null,null,null,93.8,null,null,95.4,94.8]},
 "fitness":{"as_of":"2026-11-27","fitness":15.0,"fatigue":21.0,"form":-9.1},
 "sleep":{"as_of":"2026-11-27","score":67,"duration_min":339},
 "ketosis":{"as_of":"2025-04-21","ketones_mmol":0.2,"glucose_mmol":5.1,"gki":25.5},
 "meditation":{"as_of":"2026-11-20","last_session_min":10.0,"sessions_7d":0,"minutes_7d":0.0}}
```

## History

```bash
R2R_STATS_URL='https://race2ride.app/api/stats/history?days=90' scripts/r2r-stats.sh '.days[-7:]'
```

- `days` is the only parameter: a whole number from 1 to 365, default 90, anything else is a 400. There is no `since`; it is ignored.
- `days[]` has one row per Europe/London day, oldest first, today last: weight, sleep, fitness/fatigue/form, training load, steps and movement, recovery, sleep stages, resting HR, nutrition, ketosis, meditation, activity count. Null means nothing was recorded that day.
- `activities[]`, `meditation_sessions[]` and `ketone_readings[]` hold the individual events in the range.
- No replay: 503 when the aggregator is down.

## Fields

| Block | Field | Meaning |
| --- | --- | --- |
| top | `schemaVersion` | always `1`; check it before parsing |
| top | `generated_at` | UTC, when the aggregator answered (or when the cached reply was made, see Gotchas) |
| every block | `as_of` | date of that block's latest reading; blocks are dated independently |
| `weight` | `kg` | latest reading |
| | `mean_7d_kg` | 7-day rolling mean ending at `as_of` |
| | `delta_7d_kg` | that mean minus the same mean 7 days earlier; null without enough data |
| | `target_kg` | from the site's targets; null if unset |
| | `trend_14d` | 14 values, 7-day rolling mean per day, oldest first, ending at `as_of`; null on days with no mean |
| `fitness` | `fitness`, `fatigue`, `form` | performance management chart from daily training load: CTL, ATL, TSB (form = fitness minus fatigue). The model runs to today, so `as_of` is today even with no recent training |
| `sleep` | `score`, `duration_min` | the latest sleep window; `as_of` is the local day it ended; either value can be null |
| | `deep_min`, `rem_min`, `light_min`, `awake_min`, `efficiency_pct` | that night's stages |
| `ketosis` | `ketones_mmol`, `glucose_mmol`, `gki` | latest ketone reading, with the glucose and GKI readings stored nearest to it (null if none); all rounded to 1 dp |
| `meditation` | `last_session_min`, `sessions_7d`, `minutes_7d` | latest session; the 7-day counts cover today and the six days before (Europe/London), not the week ending at `as_of` |
| `activity` | `steps`, `active_minutes`, `inactive_minutes`, `movement_index` | the latest day the Ultrahuman ring counted steps on |
| | `day_complete` | false while that day is today and the totals are still growing |
| | `steps_mean_7d` | mean of the seven days before today that have a count |
| `recovery` | `recovery_index`, `recovery_mean_7d` | Ultrahuman's recovery score, 0 to 100, and its 7-day mean |
| | `night_hrv_ms`, `skin_temp_dev_c`, `morning_alertness_min`, `vo2max` | overnight HRV; skin temperature against the ring's own baseline; minutes to full alertness after waking (lower is better); the ring's VO2 max estimate, not Garmin's |
| `last_session` | `type`, `name`, `duration_min`, `distance_km`, `load` | the latest Garmin activity only |
| `recent_sessions` | as `last_session`, plus `id`, `source` | every Garmin activity from today and the six days before, oldest first. Live since v1.0.7 |

A whole block is `null` when that source has never had a reading.

## Behaviour (probed 2026-11-27)

| Request | Result |
| --- | --- |
| GET with `Authorization: Bearer <token>` (scheme case-insensitive) | 200 JSON, `Cache-Control: no-store` |
| missing or wrong token, or token in the query string | 401, empty body |
| any query string | ignored |
| trailing slash `/api/stats/` | 200, same reply |
| HEAD, PUT, etc. | 405 |
| POST | 403 (Astro's origin check answers first) |
| aggregator down | 200 with the last good reply; 503 only if there has never been one since the web container started |

## Gotchas

- Steps come from the Ultrahuman ring since v1.0.8 (2026-12-24). Before that they were Garmin's, which only counted while the watch was on, so any step figure or verdict saved from the feed before then is far too low. The history was reloaded from the ring back to 2026-01-01.
- Never judge today's steps: when `activity.day_complete` is false, use `steps_mean_7d` or yesterday's row in the history.
- There is no stress score. Ultrahuman's API does not send one.
- `load` is Garmin's own training load, worked out from heart rate. It is not a cycling TSS, so a short hard run can outscore a longer easy ride. Don't rescale it.
- `sources[].last_sync_ok` means the connector ran without error, not that new data arrived. Judge freshness by each block's `at` and `days_since_reading`: Muse sessions and Ultrahuman nights can reach their vendors hours or days late.
- Blocks go stale independently. Always read `as_of` before quoting a number as "today": in the sample above weight was four months old and ketosis over a year old. Say how old it is. `fitness.as_of` is the exception: it is always today because the model decays forward, so it tells you nothing about freshness.
- The 401 body is empty. Don't try to parse it; check the status (the script exits 2 and prints it).
- A 200 can be a replay. When the aggregator is unreachable the site serves the last good reply, so an old `generated_at` means the backend is down, not that the data is fresh.
- Never print the token, write it to a file, put it in a URL or pass it on a command line other than inside `$(op read …)`. If it leaks, rotate it: `openssl rand -hex 32`, update the 1Password item, the `R2R_STATS_TOKEN` line in the Forgejo `ENV_FILE` secret and the TRMNL `feeds` container, then redeploy the site.
- `op read` needs a signed-in session: the 1Password desktop app integration on a Mac, or `OP_SERVICE_ACCOUNT_TOKEN` for a service account that can read the AI Agents vault on a headless host. Otherwise set `R2R_STATS_TOKEN` in that host's environment.
- The token is 64 hex characters. A 65-character paste got a 401 on 2026-11-27.

## Verify

```bash
scripts/r2r-stats.sh '.schemaVersion'                      # prints 1
curl -s -o /dev/null -w '%{http_code}\n' https://race2ride.app/api/stats   # 401 without the token
```

## References

- Route: `web/src/pages/api/stats.ts`; aggregator `GET /stats` in `aggregator/app/main.py`; schema `StatsOut` in `aggregator/app/schemas.py`; contract in `docs/api-contract.md`, all in the Race2Ride repo on Forgejo.
