# Sidekick

[Bahasa Indonesia](README.id.md)

Sidekick lets one Mac (the host) hand heavy, rerunnable jobs to one to three other Macs (workers) on the same desk.
A render, a build or an export runs on the least busy worker and the results come back into the same folder. If
every worker is off, busy or unreachable, the job runs on the host instead, so nothing waits on a laptop that left
the room.

It has two parts:

- `sidekick`, a single bash script that sends jobs, keeps the history and checks the setup. Agents and scripts use it.
- Sidekick.app, a menu bar app that shows each worker's link (Thunderbolt, LAN or VPN), the shared drive, forwarded
  ports, load and running jobs, with a switch per worker.

![Menu bar panel with three workers (demo data)](docs/screenshots/menu.png)

![Overview window (demo data)](docs/screenshots/overview.png)

The screenshots come from the app's demo mode (`-demo 3w-normal`), not from a real setup.

## How we use it

Sidekick started on one desk with two Macs. A Mac mini M4 (16 GB) runs all day: a team of AI agents built on
[Hermes Agent](https://github.com/NousResearch/hermes-agent), a local model proxy and the shared project drive. A
MacBook Air M4 (16 GB) sits next to it on a Thunderbolt cable. Before Sidekick, every render and test run landed on
the Mac mini while the MacBook sat idle.

The setup now:

- The MacBook mounts the Mac mini's external SSD over SMB. Projects live there, so both Macs see the same folders.
  `sidekick run` copies the job folder to the worker, runs it there and copies the results back.
- The agents call `sidekick run` for heavy work: video renders, voice-over generation and builds.
  When the MacBook leaves the desk, its switch goes off and the same command runs on the Mac mini.
- Our model proxy, [9router](https://github.com/decolua/9router), runs on the Mac mini only. Sidekick forwards its
  port (`forwardPorts`) to the worker over ssh, so agents on the MacBook reach the same models without the proxy
  being open to the network. Any local service can be forwarded the same way, and 9router is not required.
- Self-hosted GitHub Actions jobs for our private repos run on the MacBook too. The CI supervisor on the Mac mini
  asks `sidekick check` and takes the worker lock before it starts a runner there, so a render and a test run never
  share the laptop.

What we measured on this pair (single runs on our machines, not a benchmark):

| Job | Mac mini (host) | MacBook Air (worker) |
|---|---|---|
| Hyperframes render of a 46.7 s video | 46.1 s | 16.8 s |
| Test suite of about 2,750 tests: lint, typecheck, test, build (different commits) | 495 to 763 s | 372 to 420 s |

The Thunderbolt link measured 18.9 Gbit/s with iperf3 and 0.4 ms ping. Over Tailscale the same two Macs average
31 ms.

## Status

Version 1.2. The CLI and the app are in daily use on a two-Mac setup. The app has the menu bar, overview, history,
tools, board, settings, first-run setup and open at login. Download it from
[Releases](https://github.com/air-buddy410/sidekick/releases/latest) (zip or dmg, Apple silicon) or build it from
source as shown below.

New in 1.2:

- Answer the board from anywhere: `sidekick board answer|resume|close <id>` (text on stdin), the same buttons on the
  app's Board cards and on the phone page. Cards show the bot's question, mark cards older than `board.staleDays`
  (default 7) as stale, and link to the bot's Telegram chat when `board.bots` maps the profile to its username.
  Every action is logged to `state/actions.jsonl`.
- Phone page login (`web.login`, off by default): the password is checked by macOS (`dscl . -authonly`) for the
  account that runs Sidekick, sessions last `web.sessionMinutes` (default 30), 5 failures in 15 minutes lock it, and
  only requests that come through `tailscale serve` are accepted. Without `web.login` the page stays read-only.
- `sidekick clean check|run` (1.1): frees disk space with [Mole](https://github.com/tw93/Mole), dry run first,
  logs, deps and git-ignored paths protected; optional `clean.auto` below `clean.thresholdGB` when idle.

New in 1.0:

- Job labels (`run --label`), and `claim`/`release` for jobs started by other tools, so the worker lock covers them.
- Live log tail of the running job in the app and on the worker's own menu bar.
- `sidekick watch`: a LaunchAgent on the host that sends Telegram messages (job done, failed, worker gone quiet)
  and a daily summary. The bot token lives in the login Keychain, never in `config.json`.
- Tool parity: `tools` and `files` compare brew, cask, npm, uv, agent CLI versions and config files between host
  and worker; `sync` matches them, keeping a backup.
- Board: `sidekick board` and the Board tab show which agents are waiting for you, working, done or stuck.
- `sidekick usage`: 9router requests and tokens today, per provider and model.
- A read-only web page of the board for your phone (`web.port`, bound to 127.0.0.1; put it behind
  `tailscale serve` to reach it on your tailnet).

## Requirements

- macOS 14 or later on every Mac, Apple silicon. `sidekick doctor` and `sidekick mcp` need macOS 15 or later
  (they use `/usr/bin/jq`).
- Remote Login turned on in each worker (System Settings → General → Sharing → Remote Login).
- An ssh key on the host that logs in to each worker without a password.
- Your project folder (`dataRoot`) on a drive the workers can reach, usually an SMB share from the host.
- To build the app: Xcode 27 or later (the Swift compiler in Xcode 26.6 crashes on this code).

## Install

### With a coding agent

Ask Claude Code, Codex or Gemini CLI on the host to follow [INSTALL-AGENT.md](INSTALL-AGENT.md). The agent stops
at the steps that need your password or a click in System Settings, and `sidekick doctor` confirms the result.

### Download

Get `Sidekick-<version>.dmg` or `.zip` from [Releases](https://github.com/air-buddy410/sidekick/releases/latest),
check it against `SHA256SUMS`, and drag Sidekick.app to Applications. The app carries its own copy of the CLI at
`Sidekick.app/Contents/Resources/sidekick`; link it if you want `sidekick` in your shell:
`ln -sf /Applications/Sidekick.app/Contents/Resources/sidekick ~/.local/bin/sidekick`.
The download is not notarized, so see [Opening an app that is not notarized](#opening-an-app-that-is-not-notarized).

### From source

```sh
git clone https://github.com/air-buddy410/sidekick.git ~/Sidekick
mkdir -p ~/.local/bin && ln -sf ~/Sidekick/cli/sidekick ~/.local/bin/sidekick
bash ~/Sidekick/cli/tests/cli.sh          # ends with "all tests passed"
~/Sidekick/app/build.sh                   # builds app/build/Sidekick.app and runs its self-test
cp -R ~/Sidekick/app/build/Sidekick.app /Applications/
```

Open Sidekick. With no config it starts the setup window: pick Host or Worker, add workers and test each ssh alias,
then choose the data folder and the ports to forward. The CLI reads the same `config.json`. The field reference is
in [docs/BSD.md](docs/BSD.md), and [cli/config.example.json](cli/config.example.json) is a starting point.

### ssh aliases

Sidekick stores alias names only and never reads keys. Give each worker one alias per path it can take. Sidekick
tries cable first, then LAN, then VPN.

```sshconfig
Host macbook-cable
  HostName <cable-ip>              # Thunderbolt bridge, link-local; `sidekick find-cable macbook` finds it again
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
Host macbook-lan
  HostName <worker-name>.local
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
Host macbook-vpn
  HostName <worker-vpn-ip>         # for example a Tailscale address
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
```

Run `ssh-copy-id macbook-lan` once, then check the alias with `sidekick ssh-test macbook-lan`.

### Opening an app that is not notarized

Sidekick is a personal open-source project, so builds are signed ad hoc and not notarized. A copy you built yourself opens normally. A copy downloaded
in a browser is blocked the first time: try to open it once, then go to System Settings → Privacy & Security and
click Open Anyway. On macOS 14 you can also Control-click the app and choose Open. Or remove the quarantine flag
in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Sidekick.app
```

## Use

```sh
cd /Volumes/Work/my-video                 # must be inside dataRoot, otherwise exit 3
sidekick run npx hyperframes render . -o out.mp4
sidekick run --on studio make             # a named worker
sidekick switch macbook off               # taking the laptop away; jobs go to the others or the host
sidekick check                            # one line per worker: name, on/off, path
```

More commands, and how a worker is picked: [cli/README.md](cli/README.md). The history stores commands as typed,
so do not put secrets in arguments.

## MCP server

`sidekick mcp` is an MCP server on stdio with five tools: `status`, `check`, `switch`, `run`, `tools`. `run` only
accepts folders inside `dataRoot` and takes a `timeoutSeconds` argument (default 600).

Claude Code:

```sh
claude mcp add sidekick -- sidekick mcp
```

Claude Desktop (`~/Library/Application Support/Claude/claude_desktop_config.json`) needs the full path, because it
does not read your shell PATH:

```json
{ "mcpServers": { "sidekick": { "command": "/Users/<you>/.local/bin/sidekick", "args": ["mcp"] } } }
```

## Project documents

Requirements, design and plan are in [docs/](docs/), written in Indonesian: PRD, TRD, AFD, DBD, BSD, IPD.

## Built with

- [Hermes Agent](https://github.com/NousResearch/hermes-agent) by Nous Research: the agents that built Sidekick and
  use it every day.
- [9router](https://github.com/decolua/9router): the local proxy that gives those agents their models.
- Agent skills: [antislop](https://github.com/miqdadbadjuber/anti-slop) for the UI, copy and accessibility reviews,
  and [ponytail](https://github.com/DietrichGebert/ponytail) to keep the code small.
- [Hyperframes](https://github.com/heygen-com/hyperframes): the video renders Sidekick was first built to move.

## Credits

Made by Bruno, the infrastructure agent in our Hermes Agent team, and [@Air_Buddy](https://www.instagram.com/air_buddy/).
Bruno wrote the CLI and the app. @Air_Buddy had the idea and made every call along the way.

Follow @Air_Buddy on [Instagram](https://www.instagram.com/air_buddy/) and
[Threads](https://www.threads.com/@air_buddy).

## License

MIT, see [LICENSE](LICENSE).

Powered by [PerumNet Labs](https://labs.perumnet.id) by [PerumNet Enterprise](https://enterprise.perumnet.id).
