# AGENTS.md — homerun-route

The route action for Homerun's token path. Keep it small: bash, `date` and `jq` only (what
GitHub-hosted Linux and macOS runners have, macOS's bash 3.2 included), no JavaScript.

- The decision must match `RoutePolicy` in NVMNovem/homerun. Change both, and both tests, together.
- Inputs reach the script through the environment, never interpolated into `run:`.
- Releases are plain versions (`1.0.0`), no `v` prefix; the major tag `1` follows the newest.
- Branches `<type>/<short-description>`, PR titles `<type>: <summary>` as in NVMNovem/homerun.
- `action.yml` descriptions are parsed as expressions: never write `${{ … }}` in them.
