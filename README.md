# homerun-route

Runs a job on your [Homerun](https://github.com/NVMNovem/homerun) Mac while it is there, and on a
GitHub-hosted runner while it is not (asleep, off, or without network).

Homerun, set up with `homerun setup --heartbeat` (or the GitHub screen in the app), writes the
`HOMERUN_HEARTBEAT` Actions variable every minute while it serves. This action reads it in a small
job on a GitHub-hosted runner and answers where the real job runs. It needs no Homerun service, so it
is the fallback for Macs set up with a fine-grained token. The route job costs about one
GitHub-hosted minute per run.

```yaml
jobs:
  route:
    runs-on: ubuntu-latest
    outputs:
      runs-on: ${{ steps.route.outputs.runs-on }}
    steps:
      - id: route
        uses: NVMNovem/homerun-route@1
        with:
          heartbeat: ${{ vars.HOMERUN_HEARTBEAT }}
  build:
    needs: route
    runs-on: ${{ fromJSON(needs.route.outputs.runs-on) }}
    steps:
      - uses: actions/checkout@v4
```

## Inputs

| Input | Default | |
|---|---|---|
| `heartbeat` | empty | Pass `${{ vars.HOMERUN_HEARTBEAT }}`. |
| `os` | `linux` | `linux` or `macos`: which of the Mac's runners the job needs. |
| `labels` | `["self-hosted","homerun","Linux"]` (`["self-hosted","homerun-macos","macOS"]` for macos) | `runs-on` on Homerun, as a JSON list, e.g. `["self-hosted","homerun-swift"]`. |
| `fallback` | `ubuntu-24.04` (`macos-15` for macos) | `runs-on` while the Mac is away: a runner name or a JSON list. |
| `max-age` | `180` | Seconds after which a heartbeat counts as gone (three missed writes). |

## Outputs

| Output | |
|---|---|
| `runs-on` | JSON for `fromJSON(...)` in `runs-on`. |
| `on-homerun` | `true` when the job goes to Homerun. |
| `reason` | `fresh`, `missing`, `malformed`, `stale`, `stopped` (Homerun stopped on purpose) or `other-os` (the Mac does not serve this OS). |

## The heartbeat

`{"at":1766005200,"os":["linux"],"v":1}`: when it was written (seconds since 1970, UTC) and which
operating systems the Mac serves. Homerun writes `"os":[]` when it stops, so jobs fall back at once.
A heartbeat more than 60 seconds in the future counts as malformed. The decision is the same as
`RoutePolicy` in NVMNovem/homerun; `test/route-test.sh` runs the same cases.

## Versions

Releases are plain versions (`1.0.0`, `1.0.1`); publishing one moves the major tag (`1`), which
workflows use.

## Licence

Apache-2.0. Published by Novem.
