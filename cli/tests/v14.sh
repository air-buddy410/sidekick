#!/bin/bash
# v1.4 tests (PRD §43.6 AC95-AC106), same fakes as cli.sh but a fresh home so it runs alone in seconds.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
SK="$HERE/../sidekick"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export SIDEKICK_HOME="$T/home" FAKE_ROOT="$T/remote" FAKE_TG="$T/tg" PATH="$HERE/fake-bin:$PATH"
export SIDEKICK_QUOTA_API_CODEX=https://codex.invalid SIDEKICK_QUOTA_API_CLAUDE=https://claude.invalid SIDEKICK_QUOTA_API_OPENROUTER=https://openrouter.invalid
export SIDEKICK_APP="$T/noapp/Sidekick.app" SIDEKICK_APP_REMOTE=Applications HOME="$T/userhome"
mkdir -p "$SIDEKICK_HOME/state/health" "$FAKE_ROOT" "$FAKE_TG" "$T/data/proj" "$HOME"
date -v+10y +%s > "$SIDEKICK_HOME/state/health/at"
D=$(cd "$T/data" && pwd -P)
J="$SIDEKICK_HOME/state/jobs.jsonl"
cat > "$SIDEKICK_HOME/config.json" <<EOF
{"version":1,"role":"host","dataRoot":"$D","pollSeconds":30,"queue":{"waitMinutes":0},"quota":{"auto":false},
 "update":{"auto":false,"syncWorkers":false},
 "workers":[{"name":"w1","kind":"MacBook Air","lan":"w1","maxJobs":1},{"name":"w2","kind":"Mac mini","lan":"w2","maxJobs":2}]}
EOF
fail=0
t() { local name=$1; shift; if "$@"; then echo "ok   $name"; else echo "FAIL $name"; fail=1; fi; }
cd "$D/proj"

# --- T91 AC95 (U110, U111): machines[] in board --json
b=$("$SK" board --json 2>/dev/null)
t "AC95 machines[]: host first, then workers in config order" [ "$(jq -c '[.machines[] | [.name, .role]]' <<< "$b")" = '[["host","host"],["w1","worker"],["w2","worker"]]' ]
t "AC95 idle worker: load/cpuPct/memFreePct present, running 0, maxJobs, jobs []" \
  [ "$(jq -c '.machines[2] | [(.load | numbers | . >= 0), has("cpuPct"), has("memFreePct"), .running, .maxJobs, .jobs, .up]' <<< "$b")" = '[true,true,true,0,2,[],"up"]' ]
t "AC95 machinesAt is the status ts; workers[] still written" eval '[ -n "$(jq -r ".machinesAt // empty" <<< "$b")" ] && [ "$(jq ".workers | length" <<< "$b")" = 2 ]'
t "BSD 12.2 board --json: host heavy [] (only watch fills it)" [ "$(jq -c '.machines[0].heavy' <<< "$b")" = '[]' ]
"$SK" run --label render sh -c 'sleep 3' > /dev/null 2>&1 & RP=$!
for _ in $(seq 50); do ls "$SIDEKICK_HOME/state/running/"* > /dev/null 2>&1 && break; sleep 0.1; done
b=$("$SK" board --json 2>/dev/null)
t "AC95 a labelled job on a worker shows in that worker's jobs" [ "$(jq -c '[.machines[] | select(.jobs != []) | [.name, .jobs[0].label, .jobs[0].kind, (.jobs[0].since | length > 0)]]' <<< "$b")" = '[["w1","render","run",true]]' ]
wait $RP
"$SK" switch w1 off > /dev/null
b=$("$SK" board --json 2>/dev/null)
t "AC95 worker switched off stays, up off" [ "$(jq -c '.machines[1] | [.name, .up, .load]' <<< "$b")" = '["w1","off",null]' ]
"$SK" switch w1 on > /dev/null

# --- T91 AC96 groundwork (U112): watch rewrites board.json at once when the machine summary changes, not after 60 s.
BJ="$SIDEKICK_HOME/state/board.json"
"$SK" watch --once > /dev/null 2>&1
t "U112 watch writes machines[] into board.json" [ "$(jq '.machines | length' "$BJ" 2>/dev/null)" = 3 ]
"$SK" switch w2 off > /dev/null; "$SK" watch --once > /dev/null 2>&1
t "U112 a worker going off is written within the same minute" [ "$(jq -r '.machines[2].up' "$BJ")" = off ]
m0=$(stat -f %m "$BJ"); touch -t 202001010000 "$BJ"; cp "$BJ" "$T/bj0"; touch -t 202001010000 "$T/bj0"; touch -r "$T/bj0" "$BJ"
"$SK" watch --once > /dev/null 2>&1   # 60 s passed (mtime 2020): the periodic write still happens
t "U112 periodic 60 s write kept" [ "$(stat -f %m "$BJ")" -gt "$(stat -f %m "$T/bj0")" ]
touch -t "$(date -v-10S +%Y%m%d%H%M.%S)" "$BJ"; m1=$(stat -f %m "$BJ")
"$SK" watch --once > /dev/null 2>&1   # nothing changed, 10 s old: left alone
t "U112 no change within 60 s: board.json not rewritten" [ "$(stat -f %m "$BJ")" = "$m1" ]
"$SK" switch w2 on > /dev/null

# --- T98 AC105 AC106 (U122-U124): heavy work on the host. A fake ps answers the one ps call from $T/ps (and logs it);
# SIDEKICK_HEAVY_NOW fakes the clock so 5 minutes of 30 s samples take no real time.
PSF="$T/ps" PSL="$T/ps.log"; export PSF PSL
ps() { if [ "$*" = "-Ao uid=,pid=,ppid=,pgid=,%cpu=,comm=" ]; then echo x >> "$PSL"; cat "$PSF" 2>/dev/null; else command ps "$@"; fi; }
export -f ps
U=$(id -u) HB="$SIDEKICK_HOME/state/heavy.jsonl"
# one group 4122 (node 120% + its child 80%), another account's 9000 at 300%, a small group, an excluded name
cat > "$PSF" <<EOF
$U 4122 1 4122 120.0 /opt/homebrew/bin/node
$U 4123 4122 4122 80.0 /usr/bin/esbuild --serve
0 9000 1 9000 300.0 /usr/sbin/WindowServer
$U 5000 1 5000 20.0 /bin/zsh
$U 6000 1 6000 250.0 /Applications/Sky Light.app/Contents/MacOS/skylight
EOF
jq '.heavy = {cpuPct: 100, minutes: 5, exclude: ["skylight"]}' "$SIDEKICK_HOME/config.json" > "$T/ch.json"
skc() { SIDEKICK_CONFIG="$T/ch.json" "$SK" "$@"; }
hw() { SIDEKICK_HEAVY_NOW=$1 skc watch --once > /dev/null 2>&1; }
T0=1800000000
for k in $(seq 0 9); do hw $((T0 + k * 30)); done   # 4.5 minutes of samples: not yet
t "AC105 under heavy.minutes: no heavy[] yet" [ "$(jq -c '.machines[0].heavy' "$BJ")" = '[]' ]
hw $((T0 + 300))
t "AC105 5 min at >=100%: heavy[] has name/cpuPct/since/pgid, no path, no args" \
  [ "$(jq -c '.machines[0].heavy | map([.name, .cpuPct, .pgid, (.since | length > 0)])' "$BJ")" = '[["node",200,4122,true]]' ]
t "AC105 other account, small group and heavy.exclude name left out" [ "$(jq -c '[.machines[0].heavy[].pgid]' "$BJ")" = '[4122]' ]
sed -i '' 's/ 120.0 / 10.0 /; s/ 80.0 / 10.0 /' "$PSF"
hw $((T0 + 330))
t "AC105 one low sample keeps the mark" [ "$(jq '.machines[0].heavy | length' "$BJ")" = 1 ]
hw $((T0 + 360))
t "AC105 two low samples: mark gone, one interval in heavy.jsonl ending at the last high sample" \
  [ "$(jq -c '[.name, .seconds, .pgid, .pid, .uid == '"$U"', (.since | length > 0), (.until | length > 0)]' "$HB" 2>/dev/null)" = "[\"node\",300,4122,4122,true,true,true]" ]
t "AC105 heavy[] empty again" [ "$(jq -c '.machines[0].heavy' "$BJ")" = '[]' ]
# a gap longer than two cycles breaks the run
sed -i '' 's/ 10.0 / 120.0 /' "$PSF"; rm -rf "$SIDEKICK_HOME/state/heavy"
for k in 0 1 2 3 4; do hw $((T0 + 1000 + k * 30)); done; for k in 0 1 2 3 4 5; do hw $((T0 + 1400 + k * 30)); done
t "AC105 a gap breaks the count (two runs of 2-2.5 min are not 5 min)" [ "$(jq -c '.machines[0].heavy' "$BJ")" = '[]' ]
# PID/PGID reused by another program: a new interval, not one long one
rm -rf "$SIDEKICK_HOME/state/heavy"
for k in $(seq 0 10); do hw $((T0 + 2000 + k * 30)); done
sed -i '' 's#/opt/homebrew/bin/node#/usr/local/bin/ffmpeg#' "$PSF"
hw $((T0 + 2330))
t "AC105 reused pgid with another leader: old interval closed, new one not yet heavy" \
  eval '[ "$(tail -1 "$HB" | jq -r .name)" = node ] && [ "$(jq -c ".machines[0].heavy" "$BJ")" = "[]" ]'
# a host job and its children are left out; an unrelated process in the same group still counts
rm -rf "$SIDEKICK_HOME/state/heavy"; : > "$HB"
sleep 300 & JP=$!
printf '{"id":"hj","machine":"host","pid":%s,"startedAt":"x"}' $JP > "$SIDEKICK_HOME/state/running/hj"
cat > "$PSF" <<EOF
$U $JP 1 777 50.0 /bin/sh
$U 7001 $JP 777 150.0 /usr/local/bin/ffmpeg
$U 7002 1 777 110.0 /usr/bin/python3
EOF
for k in $(seq 0 10); do hw $((T0 + 3000 + k * 30)); done
t "AC105 host job pid + child excluded, unrelated process in the same pgid counted" [ "$(jq -c '.machines[0].heavy | map([.pgid, .cpuPct])' "$BJ")" = '[[777,110]]' ]
kill $JP; wait $JP 2>/dev/null; rm -f "$SIDEKICK_HOME/state/running/hj"
# AC106: heavy.minutes 0 = ps never called, heavy[] empty
jq '.heavy.minutes = 0' "$T/ch.json" > "$T/ch0.json"; : > "$PSL"
SIDEKICK_CONFIG="$T/ch0.json" SIDEKICK_HEAVY_NOW=$((T0 + 4000)) "$SK" watch --once > /dev/null 2>&1
t "AC106 heavy.minutes 0: no ps call, heavy[] empty" eval '[ ! -s "$PSL" ] && [ "$(jq -c ".machines[0].heavy" "$BJ")" = "[]" ]'
for bad in '.heavy.cpuPct = 5' '.heavy.cpuPct = 4000' '.heavy.minutes = -1' '.heavy.minutes = 2000' '.heavy.exclude = "node"' '.heavy.exclude = ["a/b"]' '.board.toWorkers = "yes"'; do
  jq "$bad" "$T/ch.json" | SIDEKICK_CONFIG="$T/cset.json" "$SK" config set > /dev/null 2>&1; rc=$?
  t "AC106 config set rejects $bad (exit 2)" [ $rc = 2 ]
done
unset -f ps

# --- T93 AC99 (U113): the filtered board copy for workers rides the status ssh. Fake ssh: worker home = $FAKE_ROOT/<w>.
WB="$FAKE_ROOT/w1/.sidekick/board.json"
jq '.cards = [{id: "a:1", source: "a", agent: "x", title: "Fix login", state: "decide", ask: "SECRET QUESTION",
      actions: ["answer"], chat: "c", open: ["x"], since: "2026-12-07T10:00:00+08:00"},
    {id: "a:2", source: "a", agent: "y", title: "Render", state: "working", since: "2026-12-07T10:00:00+08:00"}]
  | .usage = {rows: 1} | .quota = {codex: 1}' "$BJ" > "$T/b.json" && cp "$T/b.json" "$BJ"
"$SK" watch --once > /dev/null 2>&1; "$SK" status --json > /dev/null
t "AC99 worker got board.json: cards kept, no ask/actions/chat/open/quota/usage, readOnly" \
  [ "$(jq -c '[(.cards | length), ([.cards[] | keys[]] | map(select(IN("ask","actions","chat","open"))) | length), has("quota"), has("usage"), .readOnly, (.machines | length)]' "$WB" 2>/dev/null)" = '[2,0,false,false,true,3]' ]
t "AC99 copy mode 600 in a 700 folder, no temp file left" \
  eval '[ "$(stat -f %Lp "$WB")" = 600 ] && [ "$(stat -f %Lp "$(dirname "$WB")")" = 700 ] && [ -z "$(ls "$(dirname "$WB")" | grep tmp)" ]'
t "AC99 host keeps state/board-worker.json (600) and a sent mark per worker" \
  eval '[ "$(stat -f %Lp "$SIDEKICK_HOME/state/board-worker.json")" = 600 ] && [ -f "$SIDEKICK_HOME/state/board-sent/w1" ]'
grep -q SECRET "$WB" "$SIDEKICK_HOME/state/board-worker.json"; t "AC99 question text never reaches the copy" [ $? != 0 ]
echo '{"bogus":1}' > "$WB"; "$SK" status --json > /dev/null
t "U113 not resent while unchanged (sent mark newer than the copy)" [ "$(cat "$WB")" = '{"bogus":1}' ]
# truncation: 600 cards -> 512 at most, truncated true; machines and queue whole
jq '.cards = [range(600) | {id: "z:\(.)", source: "z", title: ("t\(.)"), state: "working", since: "2026-12-07T10:00:00+08:00"}]' "$T/b.json" > "$BJ"
"$SK" watch --once > /dev/null 2>&1; "$SK" status --json > /dev/null
t "U113 more than 512 cards: 512 kept in board order, truncated true, machines whole" \
  [ "$(jq -c '[(.cards | length), .cards[0].id, .truncated, (.machines | length)]' "$WB")" = '[512,"z:0",true,3]' ]
# byte cap: SIDEKICK_BOARD_MAXBYTES fakes a small ARG_MAX/4
jq '.cards = [range(50) | {id: "y:\(.)", source: "y", title: ("x" * 200), state: "working", since: "s"}]' "$T/b.json" > "$BJ"
SIDEKICK_BOARD_MAXBYTES=6000 "$SK" watch --once > /dev/null 2>&1; "$SK" status --json > /dev/null
t "U113 byte cap: cut from the end until it fits, truncated true" \
  eval 'n=$(jq ".cards | length" "$WB"); [ "$n" -gt 0 ] && [ "$n" -lt 50 ] && [ "$(jq .truncated "$WB")" = true ] && [ "$(LC_ALL=C wc -c < "$WB")" -le 6000 ]'
# off: host drops its copy and marks, and the worker copy is removed at the next contact
jq '.board.toWorkers = false' "$SIDEKICK_HOME/config.json" > "$T/cw.json"
SIDEKICK_CONFIG="$T/cw.json" "$SK" watch --once > /dev/null 2>&1; SIDEKICK_CONFIG="$T/cw.json" "$SK" status --json > /dev/null
t "U113 board.toWorkers false: worker copy and host copy/marks removed" \
  eval '[ ! -e "$WB" ] && [ ! -e "$SIDEKICK_HOME/state/board-worker.json" ] && [ -z "$(ls "$SIDEKICK_HOME/state/board-sent" 2>/dev/null)" ]'
cp "$T/b.json" "$BJ"
[ $fail = 0 ] && echo "v14 tests passed" || echo "SOME v14 TESTS FAILED"
exit $fail
