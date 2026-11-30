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

## 8. Perubahan v1.2 (aksi papan dan login web)
Semua butir di bagian ini rancangan; belum ada di kode (baseline `697628b`). Tanda: PRD §23. §0 tetap berlaku untuk
data: tidak ada database dan tidak ada akun buatan Sidekick. Yang baru: saat `web.login` menyala, server web punya
titik tulis (§8.4).

### 8.1 `config.json`, kunci baru (semua opsional, `version` tetap 1)
| Kunci | Tipe | Bawaan | Kebutuhan | Status |
|---|---|---|---|---|
| `web.login` | bool | `false` | R55 | `[USUL]` U35; butuh `web.port` |
| `web.sessionMinutes` | int 5–720 | 30 | R56 | `[USUL]` U36; batas mutlak 12 jam tidak bisa diatur |
| `board.staleDays` | int 1–365 | 7 | R53 | `[USUL]` U34; TERBUKA PRD Q17 |
| `board.bots` | objek `{"<profil>": "<username>"}` | kosong | R52 | `[USUL]` U40; username `[A-Za-z0-9_]{5,32}`, tanpa `@` |
Validasi di `load_conf` seperti `web.port` (`cli/sidekick:82`–`83`): nilai di luar tipe atau rentang → `config set`
exit 2, berkas lama tidak disentuh. App mempertahankan subkunci `web` dan `board` yang tidak ia sunting
(`app/Sources/Model.swift:326`–`331`), jadi app v1.1 tidak menghapusnya.

### 8.2 `state/board.json`, field baru (semua opsional; app dan halaman lama mengabaikannya)
```json
{"id":"hermes-kanban:t_1a2b","source":"hermes-kanban","state":"decide","reason":"needs_input","since":"…",
 "ask":"Pilih palet A atau B?","actions":["answer","close"],"answered":false,"stale":true,
 "chat":"https://t.me/example_bot?text=t_1a2b%20","open":["hermes","kanban","show","t_1a2b"]}
```
Isi di atas contoh bentuk. Field lain kartu tetap seperti §6.4.
- `ask`: hanya kartu `hermes-kanban` berstatus `blocked`. Isinya `payload.reason` kejadian `blocked` terakhir, karakter
  kendali jadi spasi, paling panjang 1000 karakter; null kalau tidak tercatat.
- `answered`: true kalau ada komentar berpenulis `owner` yang lebih baru dari blokir terakhir (R51).
- `actions`: larik dari `answer`, `resume`, `close`. `needs_input` yang belum dijawab → `["answer","close"]`; yang sudah
  dijawab → `["resume","close"]`; `stuck` dengan alasan `blocked` → `["resume","close"]`. Kartu lain, dan semua kartu
  kalau CLI `hermes` tidak ketemu → `[]`.
- `stale`: true kalau kartu punya `actions` dan `since` lebih tua dari `board.staleDays`.
- `chat`: tautan Telegram kalau `agent` kartu ada di `board.bots`, selain itu null. Teks = id tugas dan satu spasi.
- `reason` baru untuk `state` `stuck` (R63): `triage` (status tugas `triage`) dan `waiting-bot` (status `ready` dan
  kejadian `unblocked` terakhirnya lebih tua dari 10 menit). Field atas baru `hermes` (bool): CLI ketemu.
- Tanpa `web.login`, salinan di `state/web/board.json` ditulis tanpa `ask`, `actions`, dan `chat` (AC41). Dengan
  `web.login`, salinan itu dihapus; server membaca `state/board.json` dan hanya memberikannya kepada sesi yang sah.
- Kalau kueri tambahan ke DB Kanban gagal (skema Hermes bukan kontrak), kartu tetap tampil tanpa `ask` dan dengan
  `actions: []`.

### 8.3 Berkas state baru
| Berkas | Isi |
|---|---|
| `state/actions.jsonl` | catatan aksi (R58), satu baris per kejadian, mode 600, ditulis `>>` (pola `jobs.jsonl`, §3); dipangkas ke 2000 baris terakhir saat > 1 MB (pola `prune`, `cli/sidekick:219`) |
| `state/watch/login-fails` | satu epoch per login gagal dalam 15 menit terakhir; 5 baris atau lebih = terkunci sampai baris tertua berumur 15 menit. Percobaan yang ditolak selama terkunci tidak ditambahkan |
| `state/watch/denied-last` | epoch `login-denied` terakhir yang dicatat; POST tanpa tailnet/Origin asing hanya menambah satu baris per menit |
| `state/watch/web.log` | log server (sudah ada, `cli/sidekick:1262`); tidak pernah memuat badan permintaan atau cookie |
| (tidak ada berkas sesi) | sesi hanya di memori server; server mulai ulang = semua sesi hilang |

Baris `actions.jsonl`:
```json
{"ts":"2026-11-30T21:00:00+08:00","via":"web","actor":"user@example.com","action":"answer","id":"hermes-kanban:t_1a2b","result":"ready","chars":42}
```
- `via`: `web`, `app`, atau `cli` (env `SIDEKICK_VIA`, bawaan `cli`). `actor`: isi header `Tailscale-User-Login` untuk
  `web`, selain itu `local`. Keduanya keterangan, bukan bukti: proses lokal bisa mengisinya sendiri.
- `action`: `login`, `login-failed` (401), `login-locked` (429), `login-denied` (403), `logout`, `answer`, `resume`,
  `close`. `login-locked` dan `login-denied` dicatat paling banyak sekali per menit, supaya catatan tidak bisa
  dibanjiri sampai baris lama terpangkas.
- `result`: lihat §8.5; null untuk kejadian login. `chars`: panjang teks, bukan isinya.
- Tidak pernah ada: sandi, isi jawaban, dan nama akun yang diketik pada login yang gagal (orang kadang mengetik sandi
  di kolom nama).
Saat terkunci, `watch` mengantre satu pesan Telegram dengan kunci `web:login` di `state/watch/problems` (§6.10), jadi
pesan tidak berulang selama masih terkunci.

### 8.4 Endpoint HTTP (hanya saat `web.login` menyala)
Server di 127.0.0.1:`web.port`, dibuka lewat `tailscale serve`. Badan dan jawaban JSON. Sesi = cookie
`__Host-sidekick`. CSRF = header `X-Sidekick-CSRF` berisi token dari `GET /session`, ditambah `Origin` yang sama
dengan `Host` dan `Content-Type: application/json`. Badan paling besar 8 kB.
| Metode dan jalur | Syarat | Badan | Jawaban |
|---|---|---|---|
| `GET /` | tidak ada | tidak ada | 200 `index.html`, tanpa data papan |
| `GET /session` | tidak ada | tidak ada | 200 `{"user":null}` atau `{"user":"<akun>","csrf":"<token>"}` |
| `POST /login` | header `Tailscale-User-Login`; belum terkunci | `{"user":"…","password":"…"}` | 204 dan `Set-Cookie`; 401 akun atau sandi salah; 429 dan `Retry-After` saat terkunci; 403 bukan lewat `tailscale serve` atau `Origin` asing; 400 badan salah bentuk |
| `POST /logout` | sesi, CSRF | tidak ada | 204, cookie dihapus |
| `GET /board.json` | sesi | tidak ada | 200 isi `state/board.json`; 401 |
| `POST /action` | sesi, CSRF, header `Tailscale-User-Login` | `{"action":"answer"\|"resume"\|"close","id":"hermes-kanban:t_…","text":"…"}` | 200 `{"result":"ready"\|"todo"\|"closed"}`; 409 `{"result":"changed"\|"children","children":n}`; 502 `{"result":"partial"\|"failed"}`; 503 `{"result":"no-hermes"}`; 400 id atau teks tidak sah; 401; 403 |
| jalur lain | tidak ada | tidak ada | 404; metode lain pada jalur di atas 405 |
- Semua jawaban membawa `Cache-Control: no-store`. 401 pada `/login` sama persis untuk akun salah dan sandi salah.
- `text` wajib untuk `answer` (1–2000 karakter), opsional untuk `close`, ditolak untuk `resume`.
- Satu aksi pada satu waktu; aksi kedua menunggu. Kode jawaban `/action` diturunkan dari kode keluar CLI (§8.5).

### 8.5 Kontrak CLI tambahan
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick board answer <id-kartu> [--json]` | teks jawaban dari stdin. Satu baris hasil, atau `{"id","action","result"}` | 0 `ready` atau `todo`; 1 `failed`, `partial`, atau `no-hermes`; 2 id atau teks tidak sah; 4 `changed` |
| `sidekick board resume <id-kartu> [--json]` | sama, tanpa stdin | sama |
| `sidekick board close <id-kartu> [--json]` | alasan dari stdin, boleh kosong | 0 `closed`; 1; 2; 4 `changed` atau `children` |
| `sidekick board [--json]` | §6.4 ditambah field §8.2 | 0 |
- `<id-kartu>` = `id` kartu di `board.json`, harus cocok `hermes-kanban:t_[a-z0-9]{1,32}`.
- Sebelum memanggil `hermes`, CLI membaca ulang tugas itu dari `~/.hermes/kanban.db` (mode ro). `changed` = tugas tidak
  lagi `blocked`, atau aksinya tidak berlaku untuk kartu itu (`resume` pada `needs_input` yang belum dijawab, PRD Q26).
  `children` = `close` pada tugas yang masih punya anak belum selesai (`[USUL]` U33). `partial` = komentar tertulis,
  `unblock` atau `archive` gagal. DB tidak terbaca = `failed`, `hermes` tidak dipanggil.
- Argv yang dijalankan, tanpa shell, satu per satu, masing-masing dengan batas waktu 30 dtk:
  - `answer`: `hermes kanban --board default comment --author owner -- <t_id> <teks>`, lalu
    `hermes kanban --board default unblock -- <t_id>`.
  - `resume`: `hermes kanban --board default unblock -- <t_id>`.
  - `close`: `comment` seperti di atas kalau alasan diisi, lalu `hermes kanban --board default archive -- <t_id>`.
  `--` di depan id baru dicek pada `show` (TRD §14.2 butir 1); untuk `comment`, `unblock`, `archive` = TRD T-18.
  Lingkungan proses `hermes` dipatok supaya ia menulis ke DB yang sama dengan yang dibaca: TRD §14.3 U46.
- `result` `ready` atau `todo` dibaca dari status tugas sesudah `unblock`, bukan dari teks keluaran `hermes`.
- Kode 4 memakai arti yang sama dengan §7.6 (`[USUL]` U30): tidak dijalankan, bukan gagal.
- Peran: tiga subperintah aksi hanya untuk peran host. `board --json` tetap untuk semua peran
  (`cli/sidekick:1532`). Tidak ada alat MCP baru.
- `doctor` menambah dua baris di host: `hermes` (FAIL kalau `~/.hermes/kanban.db` ada tetapi CLI tidak ketemu) dan
  `web login` (hanya saat `web.login` menyala: Ruby dengan WEBrick ada dan `GET /session` menjawab 200; perbaikan
  `sidekick watch install`). Baris `tailscale serve` yang ada tidak berubah (`cli/sidekick:1399`–`1400`).

### 8.6 Sumber luar (melengkapi §6.8)
| Sumber | Akses | Dipakai untuk |
|---|---|---|
| `~/.hermes/kanban.db`, tabel `task_events` kolom `kind`, `payload`, `created_at` | sqlite `mode=ro` | `ask` (kejadian `blocked`), `waiting-bot` (kejadian `unblocked`) |
| tabel `task_comments` kolom `author`, `created_at` | sama | `answered` |
| tabel `task_links` kolom `parent_id`, `child_id` | sama | cek anak sebelum `close` |
| CLI `hermes kanban` | proses anak | satu-satunya jalan tulis ke Kanban; Sidekick tetap tidak pernah membuka DB itu dalam mode tulis |
| `/usr/bin/dscl . -authonly <akun>` | proses anak, sandi lewat stdin | cek sandi; tidak menulis apa pun |

Keychain (§6.9) tidak berubah: sandi Mac tidak pernah disimpan, jadi tidak ada entri baru.
