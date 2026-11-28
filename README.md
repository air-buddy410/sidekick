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

## Status

Version 0.1. The CLI is in daily use on a two-Mac setup. The app has the menu bar, overview, history, tools,
settings, first-run setup and open at login. Download it from
[Releases](https://github.com/air-buddy410/sidekick/releases/latest) (zip or dmg, Apple silicon) or build it from
source as shown below.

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

Sidekick builds are signed ad hoc and not notarized. A copy you built yourself opens normally. A copy downloaded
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

## License

MIT, see [LICENSE](LICENSE).
