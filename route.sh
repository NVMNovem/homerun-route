#!/bin/bash
# Decides where a job runs from the Homerun heartbeat. Inputs come from the environment, never from
# the command line; the decision matches RoutePolicy in NVMNovem/homerun. Needs bash, date and jq.
set -euo pipefail

os=$(tr '[:upper:]' '[:lower:]' <<<"${ROUTE_OS:-linux}")
case "$os" in
  linux) os_label=Linux; product=homerun; default_fallback=ubuntu-24.04 ;;
  macos) os_label=macOS; product=homerun-macos; default_fallback=macos-15 ;;
  *) echo "::error::os must be linux or macos, not $os"; exit 1 ;;
esac
max_age=${ROUTE_MAX_AGE:-180}
[[ "$max_age" =~ ^[0-9]+$ ]] || { echo "::error::max-age must be a number of seconds"; exit 1; }
now=${ROUTE_NOW:-$(date +%s)}   # ROUTE_NOW: tests only
skew=60

labels=${ROUTE_LABELS:-}
if [[ -z "$labels" ]]; then
  labels=$(jq -cn --arg os "$os_label" --arg p "$product" '["self-hosted",$p,$os]')
else
  labels=$(jq -c 'if type == "array" then . else error("labels must be a JSON list") end' <<<"$labels") \
    || { echo "::error::labels must be a JSON list"; exit 1; }
fi
fallback=${ROUTE_FALLBACK:-$default_fallback}
if [[ "$fallback" == \[* ]]; then
  fallback=$(jq -c . <<<"$fallback") || { echo "::error::fallback is not valid JSON"; exit 1; }
else
  fallback=$(jq -cn --arg f "$fallback" '$f')
fi

heartbeat=${HEARTBEAT:-}
reason=fresh
if [[ -z "${heartbeat//[[:space:]]/}" ]]; then
  reason=missing
elif ! parsed=$(jq -ec 'select(type == "object" and .v == 1 and (.at | type) == "number" and (.at | floor) == .at
                         and (.os | type) == "array" and all(.os[]; type == "string")) | [.at, (.os | join(" "))]' \
                 <<<"$heartbeat" 2>/dev/null); then
  reason=malformed
else
  at=$(jq -r '.[0]' <<<"$parsed")
  served=" $(jq -r '.[1]' <<<"$parsed") "
  age=$((now - at))
  if (( age < -skew )); then reason=malformed
  elif (( age > max_age )); then reason=stale
  elif [[ "$served" == "  " ]]; then reason=stopped
  elif [[ "$served" != *" $os "* ]]; then reason=other-os
  fi
fi

if [[ "$reason" == fresh ]]; then runs_on=$labels; on_homerun=true; else runs_on=$fallback; on_homerun=false; fi

out=${GITHUB_OUTPUT:-/dev/stdout}
{
  echo "runs-on=$runs_on"
  echo "on-homerun=$on_homerun"
  echo "reason=$reason"
} >>"$out"
if [[ "$on_homerun" == true ]]; then
  echo "Homerun is serving ($reason heartbeat): runs-on $runs_on"
else
  echo "Homerun is away ($reason heartbeat): runs-on $runs_on"
fi
