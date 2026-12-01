# Installing Sidekick with a coding agent

For any terminal agent (Claude Code, Codex, Gemini CLI) running on the **host** Mac, the one that sends jobs out.
Run the steps in order. The goal is for `sidekick doctor` to exit 0.

**Steps marked 🔒 USER need a password, sudo, or a click in System Settings. Stop at each one, show the user
the exact command or click path, and wait until they say it is done. Never ask the user to paste a password
into the chat, and never put one in a file or command argument.**

Requirements: macOS 15 or later on every Mac (for `/usr/bin/jq`), and both Macs on the same LAN or joined by a
Thunderbolt cable.

## 1. Install the CLI (agent)
```sh
git clone <this repo> ~/Sidekick        # skip if already in the repo
mkdir -p ~/.local/bin && ln -sf ~/Sidekick/cli/sidekick ~/.local/bin/sidekick
sidekick version                        # if not found: add ~/.local/bin to PATH in ~/.zshrc
bash ~/Sidekick/cli/tests/cli.sh        # must end with "all tests passed"
```

## 2. Gather facts (agent asks the user)
Ask for: a short name for each worker (`a-z 0-9 -`), each worker's LAN hostname (e.g. `macbook.local`) and user
name, and the folder that holds the projects (`dataRoot`, e.g. `/Volumes/Work`). Ports to forward and the SMB share
are optional; leave them out if the user has no answer.

## 3. Turn on Remote Login on each worker 🔒 USER
On the worker: System Settings → General → Sharing → Remote Login → on. If the config forwards ports, do the same
on the host.

## 4. SSH key and aliases
Agent: create a key if there is none, and add one alias per worker path to `~/.ssh/config`:
```sh
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
cat >> ~/.ssh/config <<'EOF'
Host macbook
  HostName macbook.local
  User <worker user>
  IdentityFile ~/.ssh/id_ed25519
EOF
```
🔒 USER: `ssh-copy-id macbook` (asks for the worker account password once), then `ssh macbook true` to accept the
host key.

Agent checks: `ssh -o BatchMode=yes macbook true` exits 0.

## 5. Config (agent)
```sh
mkdir -p ~/Library/Application\ Support/Sidekick
cp ~/Sidekick/cli/config.example.json ~/Library/Application\ Support/Sidekick/config.json
```
Edit it with the facts from step 2. Delete `cable` and `vpn` from a worker unless a matching ssh alias exists.
Field reference: `docs/BSD.md` §1. Do not put secrets in this file.

## 6. Doctor
```sh
sidekick doctor          # or --json: {"checks":[{"target","check","ok","fix"}],"ok":bool}
```
Each failing row prints one `fix:` command. A fix that starts with `(user)` is a 🔒 USER step: show it and wait.
Run every other fix yourself, then run `doctor` again. Repeat until it exits 0.

Typical 🔒 USER fixes: mounting the SMB share on the worker (asks for the host password once, saved in
Keychain), `sudo systemsetup -setremotelogin on`, updating macOS.

## 7. Optional: Telegram and the watch loop
🔒 USER: create a bot with @BotFather and pipe its token in without echoing it; the agent never sees the token.
```sh
sidekick telegram set            # user pastes the token on stdin; stored in the login Keychain
sidekick telegram link           # after the user sends the bot one private message
sidekick telegram test
sidekick watch install           # LaunchAgent; log at ~/Library/Logs/Sidekick/watch.log
```
For the phone board, set `web.port` in config, then the user may run `tailscale serve --bg --https=<port>
http://127.0.0.1:<port>`.

To answer cards from the phone, set `web.login` to `true` (and optionally `board.bots`, `{"<profile>": "<bot
username>"}`), then the user runs `sidekick watch install` in their own Terminal. The user types the Mac password
into the page; never ask for it in chat. Check with `sidekick doctor` (row `web login`).

## 8. Optional: let the agent use Sidekick (MCP)
```sh
claude mcp add sidekick -- sidekick mcp       # Claude Code
```
Other clients: run `sidekick mcp` as a stdio server (see README). Tools: `status`, `check`, `switch`, `run`,
`tools`. `run` only works for folders inside `dataRoot`.
