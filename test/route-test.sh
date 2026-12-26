#!/bin/bash
# Runs route.sh against the same cases as RoutePolicyTests in NVMNovem/homerun.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
now=1766005200
failures=0

beat() { jq -cn --argjson at "$((now - $1))" --argjson os "${2:-[\"linux\"]}" '{at: $at, os: $os, v: 1}'; }

check() { # name, expected runs-on, expected reason, then VAR=value pairs
  local name=$1 want_runs_on=$2 want_reason=$3; shift 3
  local out; out=$(mktemp)
  if ! env -i PATH="$PATH" ROUTE_NOW=$now GITHUB_OUTPUT="$out" "$@" bash "$here/route.sh" >/dev/null; then
    echo "FAIL $name: route.sh failed"; failures=$((failures + 1)); return
  fi
  local runs_on reason
  runs_on=$(sed -n 's/^runs-on=//p' "$out"); reason=$(sed -n 's/^reason=//p' "$out")
  if [[ "$runs_on" == "$want_runs_on" && "$reason" == "$want_reason" ]]; then echo "ok   $name"
  else echo "FAIL $name: got $runs_on ($reason), want $want_runs_on ($want_reason)"; failures=$((failures + 1)); fi
  rm -f "$out"
}

home='["self-hosted","homerun","Linux"]'
check "fresh"            "$home"            fresh     HEARTBEAT="$(beat 30)"
check "180 s is fresh"   "$home"            fresh     HEARTBEAT="$(beat 180)"
check "stale"            '"ubuntu-24.04"'   stale     HEARTBEAT="$(beat 181)"
check "missing"          '"ubuntu-24.04"'   missing
check "blank"            '"ubuntu-24.04"'   missing   HEARTBEAT="  "
check "not JSON"         '"ubuntu-24.04"'   malformed HEARTBEAT="homerun"
check "other version"    '"ubuntu-24.04"'   malformed HEARTBEAT='{"at":1766005200,"os":["linux"],"v":2}'
check "text time"        '"ubuntu-24.04"'   malformed HEARTBEAT='{"at":"soon","os":["linux"],"v":1}'
check "future"           '"ubuntu-24.04"'   malformed HEARTBEAT="$(beat -120)"
check "small skew"       "$home"            fresh     HEARTBEAT="$(beat -30)"
check "stopped"          '"ubuntu-24.04"'   stopped   HEARTBEAT="$(beat 0 '[]')"
check "macOS fallback"   '"macos-15"'       missing   ROUTE_OS=macos
check "other OS"         '"macos-15"'       other-os  ROUTE_OS=macos HEARTBEAT="$(beat 10)"
check "macOS served"     '["self-hosted","homerun-macos","macOS"]' fresh ROUTE_OS=macos HEARTBEAT="$(beat 10 '["linux","macos"]')"
check "custom labels"    '["self-hosted","homerun-swift"]'   fresh HEARTBEAT="$(beat 5)" ROUTE_LABELS='["self-hosted", "homerun-swift"]'
check "custom fallback"  '"ubuntu-24.04-arm"' missing ROUTE_FALLBACK=ubuntu-24.04-arm
check "list fallback"    '["self-hosted","big"]' missing ROUTE_FALLBACK='["self-hosted", "big"]'
check "max age"          '"ubuntu-24.04"'   stale     HEARTBEAT="$(beat 100)" ROUTE_MAX_AGE=60

if env -i PATH="$PATH" ROUTE_OS=windows GITHUB_OUTPUT=/dev/null bash "$here/route.sh" >/dev/null 2>&1; then
  echo "FAIL an unknown os is refused"; failures=$((failures + 1))
else echo "ok   an unknown os is refused"; fi

(( failures == 0 )) || { echo "$failures failed"; exit 1; }
echo "all passed"
