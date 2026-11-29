# BSD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.0 · 2026-11-29 · Status: **draft 1.0**
- Disusun bersama agen LLM (Claude Opus 5.5).

## 0. Tanpa backend
Sidekick tidak punya server, database, atau akun. Semua data lokal di Mac pengguna, berupa berkas teks. Kontrak
"backend" = antarmuka CLI `sidekick` dan tiga berkas di bawah.

Lokasi: `~/Library/Application Support/Sidekick/` (bisa diganti env `SIDEKICK_HOME`).

## 1. `config.json` (ditulis app S6/S7, dibaca CLI)
| Field | Tipe | Wajib | Contoh | Catatan |
|---|---|---|---|---|
| `version` | int | ya | 1 | skema |
| `role` | `"host"`\|`"worker"` | ya | `"host"` | |
| `workers[]` | array | ya (host) | | satu objek per worker; urutan = prioritas saat beban sama |
| `workers[].name` | string `[a-z0-9-]` | ya | `"macbook"` | unik; dipakai `--on` |
| `workers[].kind` | string | tidak | `"MacBook Pro"` | ikon & diagram |
| `workers[].tags` | string[] | tidak | `["render"]` | R18 |
| `workers[].cable` / `.lan` / `.vpn` | string | `.lan` ya | `"macbook-lan"` | alias `~/.ssh/config` |
| `workers[].cableHostOverride` | string\|null | tidak | `"<cable-ip>"` | hasil R14 |
| `dataRoot` | path | ya | `"/Volumes/Work"` | R12 |
| `share.url` | string | tidak | `"smb://host.local/Work"` | mount worker |
| `forwardPorts` | int[] | tidak | `[20128]` | R4 |
| `pollSeconds` | int 10–300 | ya | 30 | |
| `tools.exclude` | string[] | tidak | `["docker","nginx"]` | R10 |
| `notify.longJobSeconds` | int | ya | 60 | R9 |
Validasi: CLI menolak config host tanpa minimal satu worker ber-`lan`, nama worker ganda, atau tanpa `dataRoot`; path dinormalisasi `realpath`.
Tidak ada rahasia di berkas ini (TRD §4).

## 2. `state/switch` dan keluaran `sidekick status --json`
- `state/switch/<nama>`: per worker, satu baris `on`|`off`, + baris kedua alasan (`manual`|`unreachable <iso8601>`).
- `status --json`:
```json
{"ts":"2026-11-27T13:45:00+08:00",
 "workers":[{"name":"macbook","kind":"MacBook Pro","switch":"on","reason":null,"path":"cable",
   "ssd":true,"ports":{"20128":200},"load":2.09,"memFreePct":72,"diskFree":"54Gi","busy":true}],
 "jobs":[{"id":"…","cmd":"npx hyperframes render .","dir":"…","startedAt":"…","machine":"macbook"}]}
```

## 3. `state/jobs.jsonl` (riwayat, R8)
Satu objek per baris; dua baris per job (mulai, selesai) dengan `id` sama — app menggabungkan.
| Field | Tipe | Catatan |
|---|---|---|
| `id` | string (uuid v4) | |
| `event` | `"start"`\|`"end"` | |
| `ts` | ISO 8601 dengan zona | |
| `cmd` | string | apa adanya; README memperingatkan rahasia di argumen |
| `dir` | path | folder sumber |
| `machine` | nama worker \| `"host"` | tempat jalan |
| `pick` | string | alasan pilihan: `on`, `tag:<t>`, `idle-load`, `all-busy`, `all-off` |
| `fallback` | bool | `true` bila seharusnya worker tapi jalan di host |
| `exit` | int\|null | hanya di `end` |
| `durationMs` | int\|null | hanya di `end` |
| `status` | `"ok"`\|`"failed"`\|`"interrupted"`\|`"pull-failed"` | hanya di `end` |
Retensi: CLI memangkas ke 1000 job terakhir saat berkas > 1 MB. Ditulis dengan `>>` satu baris (atomik untuk baris
< PIPE_BUF).

## 4. Kontrak CLI
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick run [--on <nama>] [--tag <t>] <cmd…>` | stdout/stderr perintah | kode perintah; 3 = di luar `dataRoot`; 2 = salah pakai |
| `sidekick switch <nama> on\|off` | `macbook: on` | 0; 2 nama tak dikenal |
| `sidekick check [<nama>]` | satu baris per worker, mis. `macbook on cable` | 0 bila ≥1 on, 1 semua off |
| `sidekick status --json` | §2 | 0 |
| `sidekick tools [sync] [--json] [<nama>]` | selisih per worker per kategori; `--json` = `{"workers":[{"name","state","missing":{brew,cask,npm,uv}\|null}]}` (null = off/tak terjangkau) | 0 |
| `sidekick config set < baru.json` | `saved <path>` | 0; 2 config tidak sah (berkas lama tidak disentuh). Tulis `config.json.baru`, validasi = aturan §1, salin lama ke `config.json.bak`, `mv` atomik. Satu-satunya jalan app menulis config (S6/S7) |
| `sidekick ssh-test <alias>` | `{"alias","ok","error","fix"}`, ssh BatchMode, tanpa config | 0 tersambung, 1 gagal (fix `(user) …` dari pesan ssh) |
| `SIDEKICK_CONFIG=<berkas> sidekick doctor --json` | doctor membaca draf, bukan config tersimpan (S7 sebelum simpan) | 0/1 |
| `sidekick find-cable <nama>` | HostName baru | 0 ketemu, 1 tidak |

## 5. Migrasi
- Dari skrip lama pemilik (kirim job, saklar, samakan alat): pembungkus tipis memanggil `sidekick` dengan argumen
  sama; berkas status saklar lama dibaca sekali sebagai nilai awal `state/switch/<nama>`.
- Skema naik versi → CLI menulis `config.json.bak-v<n>` sebelum mengubah.

## 6. Perubahan v1.0
### 6.1 `jobs.jsonl`, baris mulai
Empat field opsional baru: `label` (string atau null), `kind` (`"run"` atau `"external"`), `quiet` (bool), `path`
(`cable`/`lan`/`vpn`, null di host; isi baris "Mesin" di pesan Telegram). Baris lama
tanpa ketiganya tetap sah. `status --json` → `jobs[]` ikut membawa `label` dan `kind`.

### 6.2 `state/running.json` (di worker, ditulis host)
```json
{"ts":"2026-11-29T13:00:00+08:00","jobs":[{"id":"…","label":"bruno: render","cmd":"npx hyperframes render .","since":"…"}]}
```
Ditulis utuh dan atomik setiap job mulai atau selesai. App mode worker membacanya; berkas tidak ada = tidak ada job.

### 6.3 `config.json`, kunci baru (semua opsional, `version` tetap 1)
| Kunci | Tipe | Bawaan | Kebutuhan |
|---|---|---|---|
| `telegram.chatId` | string | tidak ada | R25 |
| `telegram.summaryTime` | `"HH:MM"` | `"21:00"` | R26 |
| `telegram.lang` | `"en"` atau `"id"` | `"en"` | U12 |
| `tools.versions[]` | `{check, fix?}` | kosong | R29 |
| `files[]` | `{path, from?}` | kosong | R30 |
| `parity.auto` | bool | `false` | R31 |
| `board.exclude[]` | string | kosong | U15 |
| `web.port` | int 1024–65535 | tidak ada | R37 |

### 6.4 `state/board.json`
```json
{"ts":"…","host":{"title":"Mac mini","kind":"mini"},
 "sources":[{"name":"hermes-kanban","ok":true,"error":null,"cards":14,"since":null}],
 "cards":[{"id":"hermes-kanban:t_1a2b","source":"hermes-kanban","harness":"Hermes","agent":"design",
   "machine":"host","title":"…","state":"decide","since":"…","reason":"needs_input","exit":null,"open":["hermes","kanban","show","t_1a2b"]}],
 "workers":[{"name":"macbook","title":"MacBook Pro","kind":"laptop","switch":"on","path":"cable","busy":true,"up":"up"}],
 "usage":null}
```
`state` salah satu `decide`, `working`, `done`, `stuck`. `since` = awal keadaan itu; untuk `done` = jam selesai.
`reason` kode tetap (teks dirakit UI, dua bahasa): `needs_input` (decide), `blocked`, `silent` (tanpa kabar:
transkrip 2 jam, heartbeat Kanban 10 menit; `since` = catatan terakhir), `failed` (job Sidekick), atau null. `exit`
= kode keluar job gagal (angka, null kalau tidak tercatat), selain itu null. `host`/`workers[]`: `title` = nama model
(`workers[].kind` di config, host dari system_profiler), `kind` = gambar `mini`|`laptop`|`studio` (ditebak dari
title), `up` = `up` (terjangkau), `off` (dimatikan manual), `down` (tak terjangkau). `sources[].since` = jam pertama
gagal baca (dibawa dari `board.json` sebelumnya selama masih gagal), null kalau `ok`. `source` salah satu
`sidekick`, `hermes-kanban`, `orca`, `hermes-chat`, `claude-code`, `omp`, `codex`, `opencode`, `antigravity`; sumber
yang tidak ada di mesin tidak muncul di `sources[]`. `open` larik argv atau null. `usage` berisi
`{"since","rows":[{provider,model,requests,input,cached,output}]}` kalau 9router ada. `input` = token prompt dikurangi
`cached` (dari `tokens.cached_tokens`), jadi `input + cached` = `promptTokens`. Kolom `cost` tidak dibawa. Kalau
berkas ada tetapi gagal dibaca (mis. kolom berganti nama), `usage` = `{"since":null,"rows":null,"error":"…"}`:
panel menampilkan "tidak tersedia", papan tetap jalan.

### 6.5 `config.json` tambahan yang sudah dipakai kode
`syncExclude[]` (daftar kecuali sinkron job, bawaan `node_modules` dan `.DS_Store`) sudah dibaca CLI tetapi belum
tercatat di §1; dicatat di sini supaya dokumen sama dengan kode.

### 6.6 Kontrak CLI tambahan
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick claim <worker\|host> --label <t> [--cmd <t>] [--quiet] [--pid <n>]` | id job | 0; 1 worker terkunci atau off; 2 salah pakai |
| `sidekick release <id> [--exit <n>]` | (kosong) | 0; 2 id tak dikenal |
| `sidekick watch [install\|uninstall\|--once]` | log ke `~/Library/Logs/Sidekick/watch.log` | 0; 1 sudah ada `watch` lain |
| `sidekick telegram set` | token dibaca dari stdin, tanpa gema | 0; 2 token ditolak |
| `sidekick telegram link` | chat id dari pesan pribadi pertama | 0; 1 belum ada pesan |
| `sidekick telegram test` | (kosong) | 0; 1 gagal |
| `sidekick tools [sync] [--json] [<nama>]` | `missing` (bentuk v0.1: `{brew,cask,npm,uv: [nama]}`) + `older`/`newer` (`[{kind,name,host,worker}]`, `kind` termasuk `agent`) | 0; `sync` 1 bila sesudah sync masih ada selisih selain brew/cask yang lebih baru (dicetak ke stderr) |
| `sidekick files [sync] [--json] [<nama>]` | `{workers:[{name,state,files:[{path,state}]}]}`; `state`: `same`, `differs`, `synced`, `missing`, `no-source` (tidak ada di host) | 0; 2 path tidak sah |
| `sidekick board --json` | §6.4 tanpa `usage` | 0 |
| `sidekick usage --json` | isi `usage` §6.4 | 0; 1 sumber tidak ada |

### 6.7 Status mode worker (melengkapi §2)
`status --json` di mode worker sekarang: `{ts, role, cpuPct, load, memFreeBytes, memFreePct, diskFree, diskFreeBytes,
iface, ssd, ports, jobs[]}`, dengan `jobs[]` = `{cmd, elapsed}`. v1.0 menambah `label` dan `id` di tiap job, sumbernya
`state/running.json` (§6.2). Butir ini juga menutup dua celah dokumen: status `rejected` pada `end` (sudah ditulis
kode untuk folder di luar `dataRoot`) dan status `pull-failed`.

### 6.8 Sumber luar (baca-saja, bukan milik Sidekick)
| Sumber | Lokasi bawaan | Cara buka |
|---|---|---|
| Kanban Hermes | `~/.hermes/kanban.db` | sqlite `mode=ro`, cadangan `immutable=1` |
| Chat Hermes | `~/.hermes/profiles/<nama>/state.db` | sama |
| Claude Code | `~/.claude/projects/**/*.jsonl` | baca 200 baris terakhir |
| omp | `~/.omp/agent/sessions/**/*.jsonl` | sama |
| Codex | `~/.codex/sessions/**/rollout-*.jsonl` | sama |
| OpenCode | `~/.local/share/opencode/opencode.db` | sqlite `mode=ro` |
| Antigravity | `~/.gemini/antigravity-cli/conversations/*.db` | sqlite `immutable=1` (mode `ro` gagal saat `-wal` kosong) |
| 9router | `~/.9router/db/data.sqlite`, tabel `usageHistory` | sqlite `mode=ro` |

Sidekick tidak pernah menulis ke sumber ini. Lokasi bisa diganti di config; adaptor mati sendiri kalau berkasnya tidak ada.

### 6.10 `state/watch/` (milik `watch`, T13)
| Berkas | Isi |
|---|---|
| `pid` | symlink ke pid `watch` yang jalan (satu instans; pid mati = boleh diambil alih) |
| `seen` | satu baris `<id> s` atau `<id> e` per kejadian job yang sudah diproses; berkas tidak ada = jalan pertama, semua job lama dianggap terkirim |
| `outbox/<epoch>-<pid>-<n>.info\|fail` | satu pesan per berkas, dihapus setelah Telegram menjawab `ok`; `.info` dibuang setelah 1 jam, `.fail` setelah 24 jam |
| `problems` | kunci masalah yang sedang terjadi (`<worker>:off`, `:ssd`, `:port<n>`); pesan hanya untuk kunci baru |
| `parity`, `parity-at` | `<worker> <jumlah selisih\|off>` dari cek per jam, dan waktu cek terakhir (epoch) |
| `summary-day` | tanggal ringkasan harian terakhir yang diantre |
`watch install` menulis `~/Library/LaunchAgents/io.github.sidekick.watch.plist` (KeepAlive, log ke
`~/Library/Logs/Sidekick/watch.log`); `watch --once` = satu siklus lalu keluar (tes dan diagnosa). App menyimpan config
dengan mempertahankan kunci yang tidak ia sunting (`telegram`, `files`, `parity`, `tools.versions`, `board`, `web`).

### 6.9 Keychain
Layanan `io.github.sidekick`, akun `telegram-bot-token`. Satu-satunya rahasia yang disimpan Sidekick; tidak pernah
masuk `config.json`, `jobs.jsonl`, atau log.
