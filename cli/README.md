# sidekick CLI

Runs a heavy, rerunnable command on a worker Mac and pulls the results back. If no worker is free, it runs on
this Mac. Plain bash and macOS built-ins (ssh, rsync, plutil, caffeinate; `/usr/bin/jq` from macOS 15 for
`doctor` and `mcp`). No dependencies.

```sh
cd /Volumes/Work/my-video          # must be inside dataRoot
sidekick run npx hyperframes render . -o out.mp4
sidekick run --tag render blender -b scene.blend -a
sidekick run --on studio make
sidekick switch macbook off        # taking the laptop out
sidekick check                     # macbook on cable
sidekick status --json             # what the app reads
sidekick tools                     # tools missing on each worker; `tools sync` installs them
sidekick doctor                    # every prerequisite, with one fix command per failure
sidekick ssh-test macbook-lan      # one alias, BatchMode, JSON with a fix
sidekick config set < new.json     # validate, keep config.json.bak, replace atomically (what the app uses)
sidekick run --label "render teaser" make   # label shown in the app, history and Telegram
id=$(sidekick claim macbook --label "CI app" --quiet); …; sidekick release "$id" --exit $?
sidekick files sync macbook        # copy config files[] to the worker, keeping a backup
sidekick board --json              # agents waiting, working, done, stuck
sidekick usage                     # 9router requests and tokens today
sidekick telegram set < token.txt  # bot token into Keychain; then `telegram link` and `telegram test`
sidekick watch install             # Telegram + parity loop as a LaunchAgent on the host
sidekick mcp                       # MCP server on stdio (see ../README.md)
```

## How a worker is picked
1. `--on <name>`
2. `--tag <tag>`: only workers with that tag
3. otherwise: workers that are on and idle, lowest 1-minute load first

One job per worker at a time. If every candidate is busy or off, the job runs on this Mac and the history line
says why (`all-busy`, `all-off`). Paths are tried cable → LAN → VPN for each worker.

## Setup
An agent can do this for you: see [../INSTALL-AGENT.md](../INSTALL-AGENT.md).
1. Each worker gets passwordless ssh from the host. Put the aliases in `~/.ssh/config`. Sidekick only stores alias
   names and never reads keys.
2. Copy `config.example.json` to `~/Library/Application Support/Sidekick/config.json` and edit it.
3. Keep projects inside `dataRoot`. Runs from anywhere else exit with code 3, so nothing lands outside the drive
   you chose.

## Files
`~/Library/Application Support/Sidekick/` (or `$SIDEKICK_HOME`): `config.json`, `state/jobs.jsonl` (history),
`state/switch/<worker>`, `state/logs/<job>.log`. The schema is in `docs/BSD.md`.

Do not put secrets in command arguments: commands are stored as typed in the history.

## Tests
`tests/cli.sh` runs without a second Mac (fake ssh/rsync map each worker to a local folder).
