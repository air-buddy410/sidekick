# BSD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.2 · 2026-11-30 · Status: draft 1.2; bagian v1.2 (§8) belum ditinjau pemilik
- Disusun bersama agen LLM (Claude Fable 5.2).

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

## 7. Perubahan v1.1 (`clean`)
Semua butir di bagian ini rancangan; belum ada di kode (baseline `cd0f309`). Tanda: PRD §16.

### 7.1 `config.json`, kunci baru (semua opsional, `version` tetap 1)
| Kunci | Tipe | Bawaan | Kebutuhan | Status |
|---|---|---|---|---|
| `clean.auto` | bool | `false` | R42 | `[USUL]` U28: mati untuk pemasangan baru, dinyalakan di mesin pemilik saat integrasi (pola `parity.auto`) |
| `clean.thresholdGB` | angka > 0 | 20 | R42 | TERBUKA PRD Q8; angka dari teks K12 |
| `clean.minHours` | int 1–168 | 6 | R42 | `[USUL]` U20 |
| `clean.notifyGB` | angka ≥ 0 | 1 | R43 | `[USUL]` U20 |
| `clean.whitelist[]` | path mutlak atau `~/…` | kosong | R41 | tambahan pengguna atas isi tetap blok (§7.4) |
| `clean.purge` | bool | `false` | R40 | `[USUL]` U24; tidak dibaca sampai T-12 lulus |
Validasi di `load_conf` seperti `web.port` dan `telegram.*` (`cli/sidekick:81`–`86`): nilai di luar tipe atau rentang
→ `config set` exit 2, berkas lama tidak disentuh. Ambang berlaku untuk disk sistem tiap mesin (PRD Q13 untuk
`dataRoot`). App mempertahankan kunci yang tidak ia sunting (`app/Sources/Model.swift:328`), jadi app v1.0 tidak
menghapus `clean`.

### 7.2 Keluaran `sidekick clean check --json` dan `state/clean/<mesin>.json`
```json
{"ts":"2026-11-30T16:00:00+08:00","thresholdGB":20,
 "machines":[{"name":"host","state":"ok","mole":"1.75.0","diskFreeBytes":49300000000,"below":false,
   "checkedAt":"2026-11-30T16:00:00+08:00","partial":false,
   "auto":{"bytes":1200000000,"items":140},
   "report":{"bytes":3400000000,"items":9,"groups":[{"kind":"deps","bytes":3100000000,"items":6},
     {"kind":"not-ignored","bytes":300000000,"items":3}]},
   "last":{"ts":"2026-11-30T09:10:00+08:00","trigger":"auto","freedBytes":900000000,"exit":0}}]}
```
Angka `auto`, `report`, dan `last` di atas contoh bentuk, bukan hasil ukur.
- `name`: `host` atau nama worker. `state`: `ok`; `busy` (mesin sibuk, isi = pemeriksaan terakhir); `off` (worker
  dimatikan atau tak terjangkau, semua isian lain null); `no-mole`; `failed` (dry-run gagal atau kena batas waktu).
- `mole`: versi dari `mo --version`, null kalau tidak ada. `below`: `diskFreeBytes` < ambang.
- `partial`: true kalau dry-run keluar bukan 0 tetapi daftar tetap terbaca (pindai tidak tuntas, TRD §13.2 butir 9).
- `auto`: yang akan dihapus `clean run`. `report`: yang ditahan daftar lindung; `kind` salah satu `deps`
  (`node_modules`, venv, vendor, dan pola golongan lapor lain), `not-ignored` (di bawah akar `purge_paths` tetapi tidak
  di-ignore git atau bukan di dalam repo), `large` (baris Large files Mole). `deps` dan `large` berasal dari
  keluaran layar `mo purge --dry-run` dan `mo clean --dry-run`, bukan dari berkas berformat tetap: keduanya tidak
  muncul di `groups` sampai TRD T-12 lulus (IPD T29).
- `last`: pembersihan terakhir di mesin itu, null kalau belum pernah. `trigger`: `auto` atau `manual`. `freedBytes` =
  selisih `diskFreeBytes` sesudah dan sebelum, minimal 0.
- `state/clean/<mesin>.json` = satu objek `machines[]`, ditulis utuh lalu `mv`. App membaca berkas ini.
Sumber angka (temuan penyusun): `mo clean --dry-run` menulis `~/.config/mole/clean-list.txt`, satu path per baris
dengan ukuran sesudah `#` dan baris penutup `# Items: N` (`mole:bin/clean.sh:49`); pada dry-run 15:39 jumlah baris
path tanpa yang bertanda `counted under` = 217 = `Items`. `[USUL]` U29: `run` menolak jalan (exit 1) kalau kedua
angka itu tidak sama.

### 7.3 `state/clean/` lainnya
| Berkas | Isi |
|---|---|
| `lock` | symlink ke pid pembersihan yang jalan, pola `state/watch/pid` (`cli/sidekick:1092`); satu pembersihan pada satu waktu |
| `at-<mesin>` | epoch percobaan otomatis terakhir, pola `parity-at` (`cli/sidekick:974`) |
| `request-<mesin>` | permintaan dari app (TRD §13.3 U27), isi `check` atau `run`; dihapus `watch` saat dikerjakan |

### 7.4 Berkas Mole yang disentuh
| Berkas (di mesin yang dibersihkan) | Akses | Catatan |
|---|---|---|
| `~/.config/mole/whitelist` | tulis, hanya blok bertanda | baris `# >>> sidekick` sampai `# <<< sidekick`; Mole melewati baris berawalan `#` (`mole:lib/core/base.sh:495`). Salinan `whitelist.sidekick-bak` dibuat sekali sebelum tulisan pertama |
| `~/.config/mole/clean-list.txt` | baca | ditulis Mole tiap dry-run |
| `~/.config/mole/purge_paths` | baca | akar pindai milik pengguna; Sidekick tidak menulisnya |
| `~/Library/Logs/mole/operations.log` | baca (uji dan diagnosa) | catatan REMOVED dan SKIPPED Mole |

### 7.5 `jobs.jsonl`
Tidak ada field baru. Tiap `clean run` dicatat lewat `claim`/`release` yang ada (§6.6): baris mulai dengan
`label` `sidekick: clean`, `kind` `external`, `quiet` `true`, `machine` nama worker atau `host`, `cmd` `mo clean`
(ditambah `mo purge` kalau tahap itu jalan); baris selesai dengan `exit`, `durationMs`, `status`. Karena `quiet`,
aturan yang ada memberi tahu hanya saat gagal: Telegram di `watch_jobs` (`cli/sidekick:924`), notifikasi macOS di app
(`app/Sources/Model.swift:173`). Pesan untuk ≥ `notifyGB` dan AFD A12 diantre `watch_clean` lewat `queue` (`cli/sidekick:903`).
Ukuran yang dibebaskan disimpan di `last.freedBytes` (§7.2), bukan di `jobs.jsonl`.

### 7.6 Kontrak CLI tambahan
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick clean check [host\|<worker>] [--json]` | satu baris per mesin, atau §7.2. Tanpa nama = semua mesin. Tidak menghapus apa pun | 0; 1 ada mesin `no-mole` atau `failed`; 2 nama tak dikenal atau salah pakai |
| `sidekick clean run [host\|<worker>]` | per mesin: ukuran yang dibebaskan dan sisa disk. Tanpa nama = semua mesin, satu per satu | 0 selesai, termasuk tidak ada yang perlu dibersihkan; 1 gagal; 4 tidak dijalankan karena mesin sibuk atau off; 2 salah pakai |
| `sidekick clean run --all <mesin>` (R47, usulan) | daftar golongan lapor, lalu meminta nama mesin diketik | seperti `run`; 2 kalau stdin bukan terminal atau nama tidak cocok |
- Exit 1 pada `run` berarti salah satu: Mole tidak ketemu, blok daftar lindung tidak tertulis, daftar dry-run tidak
  lolos cek §7.2, `mo` keluar bukan 0, atau batas waktu. Pada tiga sebab pertama `mo` tidak dijalankan tanpa
  `--dry-run`.
- `[USUL]` U30: kode 4 baru, supaya `watch` dan bot bisa membedakan coba lagi nanti dari gagal. `claim` tetap 1 untuk
  worker terkunci (§6.6).
- `doctor` menambah satu baris `mole` per mesin: host dengan perbaikan `brew install mole`, worker dengan perbaikan
  `sidekick tools sync <worker>` (pola baris `tool versions`, `cli/sidekick:1232`).
- Peran: `clean` hanya untuk peran host (`cli/sidekick:1339`). Tidak ada alat MCP baru.
