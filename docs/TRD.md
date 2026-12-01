# TRD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.2 · 2026-11-30 · Status: draft 1.2; bagian v1.2 (§14) belum ditinjau pemilik
- Disusun bersama agen LLM (Claude Fable 5.2). Kebutuhan: lihat PRD.md §4.

## 1. Arsitektur
```
Host (Mac mini)                                   Worker (MacBook)
┌──────────────────────────────┐   ssh/rsync     ┌──────────────────────────┐
│ Sidekick.app (SwiftUI)       │ ─────────────▶  │ Sidekick.app (mode worker)│
│  MenuBarExtra + Window       │  kabel TB → LAN │  status lokal, job masuk  │
│  StatusPoller (30 dtk)       │  → VPN          │ LaunchAgent: tunnel port  │
│ sidekick CLI (bash, 1 berkas)│ ◀── ssh -L ──── │  (ssh -N -L 20128)        │
│ state/ (jobs.jsonl, status)  │                 │ LaunchAgent: mount SMB    │
│ SMB share: akar data (SSD)   │ ◀── smbfs ───── │  /Volumes/<akar>          │
└──────────────────────────────┘                 └──────────────────────────┘
```
- **CLI dulu, app membaca.** `sidekick` (bash, turunan langsung `kerja-di-macbook` + `macbook-saklar` +
  `samakan-alat-macbook` yang sudah teruji) yang mengerjakan semua aksi. App hanya membaca status dan memanggil CLI.
  Alasan: bot memakai CLI tanpa UI; logika teruji tidak ditulis ulang; app tetap tipis.
- **Tanpa daemon baru di host, sampai v1.0.** Status diambil app lewat satu panggilan ssh per siklus (pola prototipe
  SwiftBar `macbook.30s.sh`, 0,77 dtk per siklus diukur 27-11). v1.0 menambah satu proses: `watch` (LaunchAgent) yang
  membaca log job dan berkas harness, menulis `state/board.json`, dan mengirim Telegram.
- **Banyak worker (R17–R19, Keputusan pemilik 27-11: "untuk case kita memang 1 host tapi ini kan mau aku share free di github, adakan fitur multi workernya".)** Satu host, 1–N worker. Status diambil paralel, satu ssh per worker;
  pemilihan worker dan kunci ada di CLI supaya bot dan app memakai aturan yang sama.

## 2. Stack
| Bagian | Pilihan | Alasan |
|---|---|---|
| App | Swift 6, SwiftUI, `MenuBarExtra` + `Window`, macOS 14+ | Native, tanpa dependensi; MenuBarExtra stabil sejak 13 |
| Notifikasi | `UserNotifications` | Bawaan |
| Mulai saat login | `SMAppService.mainApp` | Bawaan sejak 13, tanpa helper |
| CLI | bash + `/usr/bin/ssh`, `rsync`, `caffeinate`, `launchctl` | Sudah ada di macOS; skrip sekarang terbukti |
| Penyimpanan | JSON (config) + JSON Lines (riwayat) | Ukuran kecil; lihat BSD.md |
| Build/rilis | `app/build.sh` (swiftc + actool + xcstringstool, tanpa proyek Xcode), tanda tangan ad-hoc; CI `.github/workflows/build.yml` di runner GitHub-hosted `xcode-27`, Xcode 27.2 dipatok (SDK macOS 27; sumber: actions/runner-images `xcode-27-arm64-Readme.md`, dibaca 28-11). `macos-26` (Xcode 26.6, Swift 6.3.3) ditolak: compiler crash di IRGen `Screens.swift` (run 46108536446); syarat build = Xcode 27+; rilis zip + DMG (T8) | Q1: tanpa notarisasi (pemilik 27-11). Tanpa runner self-hosted: repo akan publik |
| Bahasa | String Catalog `Localizable.xcstrings`, en (dasar) + id | Q4 (pemilik 27-11) |

Tanpa dependensi pihak ketiga di v0.1. v1.0 memakai yang sudah ada di macOS: `sqlite3`, `curl`, `security`, dan `ruby` untuk server berkas lokal (dokumentasi 11).

## 3. Integrasi
- **SSH:** memakai `~/.ssh/config` pengguna; Sidekick hanya menyimpan nama alias (`worker-cable`, `worker-lan`,
  `worker-vpn`). Kunci tidak pernah dibaca app. `BatchMode=yes`, `ConnectTimeout=3`.
- **Urutan jalur:** kabel → LAN → VPN. Kabel link-local (169.254.x) berubah tiap colok; R14: cari ulang lewat
  `ssh worker-lan 'ifconfig bridge0'` lalu tulis override HostName ke config Sidekick (bukan `~/.ssh/config`).
- **Pilih worker (R18):** `--on <nama>` → tag cocok → worker on, tanpa kunci, beban 1 menit terendah (diambil saat
  `run`, batas 3 dtk per worker) → host. Pilihan + alasan dicatat di riwayat.
- **Kunci (R19):** `mkdir state/lock/<nama>` (atomik) berisi pid; dilepas lewat `trap` saat selesai; kunci dengan pid
  mati dibersihkan saat `run` berikutnya.
- **Sinkron job:** `rsync -a --delete` ke `~/.sidekick/work/<nama>-<hash8>/`, jalankan dengan `caffeinate -i`,
  tarik `rsync -a -u`, bersihkan kecuali `node_modules`. Gagal tarik → salinan dibiarkan (cegah hilang data).
- **Port diteruskan:** LaunchAgent di worker menjalankan `ssh -N -L 127.0.0.1:<port>:127.0.0.1:<port>`; kunci
  terbatas di `authorized_keys` host: `restrict,port-forwarding,permitopen="127.0.0.1:<port>",command="/usr/bin/false"`.
- **SSD:** mount SMB `smb://<host>.local/<share>` dari worker; LaunchAgent cek tiap 60 dtk, diam bila host tak
  terjangkau.
- **Alat:** `brew leaves`, `brew list --cask`, `npm ls -g`, `uv tool list` di kedua sisi; selisih dikurangi daftar
  kecuali.

## 4. Keamanan
- Rahasia tidak disimpan app: tidak ada sandi, token, atau kunci di config/riwayat. Riwayat menyimpan perintah apa
  adanya → peringatan di README: jangan menaruh rahasia di argumen.
- Kunci tunnel dibatasi satu port, tanpa shell (diuji 27-11: "Could not request local forwarding" untuk port lain,
  shell ditolak).
- Share SMB tanpa tamu, enkripsi SMB3 wajib (`sharing -g 000 -E 1`); app menampilkan peringatan bila share
  mengizinkan tamu.
- Penjaga akar data (R12) di CLI, bukan di app, supaya bot tidak bisa melewatinya.
- App tanpa sandbox (perlu menjalankan ssh/rsync); Hardened Runtime tetap aktif.

## 5. Kinerja
- Siklus status ≤ 2 dtk (ssh tunggal, batas 6 dtk); app tidak membekukan UI (async).
- Ukuran bundel < 10 MB.
- Angka acuan (27-11): iperf3 kabel 18,9 Gbit/s; ping kabel 0,4 ms; Tailscale rata-rata 31 ms.

## 6. Operasi
- Log CLI: `~/Library/Logs/Sidekick/cli.log` (rotasi 5 MB).
- Satu job berat per worker (R19). Job saat semua worker sibuk/off jalan di host dan ditandai `fallback`.
- Putus di tengah job → job tidak diulang otomatis (dicatat `interrupted`), pengguna mengulang.

## 7. Batasan
- Worker lewat kabel dibatasi port Thunderbolt host (Mac mini M4: 3 di belakang; sebagian bisa terpakai SSD/layar).
  Worker lain lewat LAN: 1 GbE ≈ 10× lebih lambat untuk sinkron berkas dibanding kabel (18,9 Gbit/s diukur 27-11).
- Rilis tanpa notarisasi: unduhan lewat browser diblok Gatekeeper; pengguna membuka lewat System Settings →
  Privacy & Security → Open Anyway (macOS 15+ tidak lagi menerima Control-klik Open). README EN/ID memuat langkahnya.
- Tutup layar = tidur kecuali `pmset disablesleep 1` (butuh sudo, di luar app; app hanya menampilkan statusnya).
- Login SMB butuh sandi akun host sekali (Keychain); app tidak meminta atau menyimpannya.

## 8. Arsitektur v1.0
```
Host                                                                    Sumber baca-saja
┌───────────────────────────────────────────────────────────────┐
│ sidekick CLI (bash, satu berkas)                              │   ~/.hermes/kanban.db, ~/.hermes/profiles/*/state.db
│  run/claim/release → jobs.jsonl (+ state/running)             │   ~/.claude/projects, ~/.omp/agent/sessions
│  watch (LaunchAgent, tiap 30 dtk)                             │◀── ~/.codex/sessions, opencode.db
│    ├ notifikasi + Telegram                                    │   ~/.gemini/antigravity-cli/conversations
│    ├ board --json → state/board.json                          │   9router usageHistory (mode ro)
│    └ usage --json → state/usage.json                          │
│  ruby httpd 127.0.0.1:web.port → state/web/ (index + json)    │
│ Sidekick.app: Baca state/board.json, atau panggil CLI kalau   │
│  watch tidak jalan                                            │
└───────────────────────────────────────────────────────────────┘
```
- Satu penulis: hanya `watch` yang menulis `state/board.json` dan `state/usage.json`. App tidak menulis apa pun ke sana.
- Sumber dibaca hanya-baca: `mode=ro` untuk sqlite, dengan cadangan `immutable=1` hanya kalau berkas `-wal` kosong.
- Halaman web statis. Tidak ada titik tulis, tidak ada autentikasi di dalam app; jalan masuk satu-satunya
  `tailscale serve` yang dijalankan pemilik.

## 9. Komponen baru v1.0
| Bagian | Pilihan | Alasan |
|---|---|---|
| `watch` | bash + `launchctl`, satu instans (`mkdir` kunci) | tanpa layanan baru; bisa diuji di bash |
| Telegram | `curl` ke Bot API, token dari Keychain lewat `security`, dikirim lewat `curl -K -` (stdin) | token tidak pernah di argumen proses |
| Server web | `/usr/bin/ruby -run -e httpd`, terikat 127.0.0.1, hanya folder `state/web/` | bawaan macOS, tanpa dependensi; `tailscale serve` di macOS Standalone tidak bisa menyajikan berkas |
| Papan | `jq` + `sqlite3` membaca transkrip dan DB | alat bawaan; sumber pihak ketiga berformat JSONL/sqlite |
| App | tab Papan baru, dibaca dari `board.json` | app tetap tipis, logika di CLI |

## 10. Keamanan v1.0
1. Label, judul, dan alasan adalah teks tak tepercaya: di-escape sebagai JSON, di web ditulis sebagai teks, dan
   perintah `open` dijalankan sebagai argv tanpa shell.
2. Token Telegram hanya di Keychain; tidak ada di argumen proses, log, config, atau `jobs.jsonl`.
3. Halaman web statis, 127.0.0.1, tanpa titik tulis. Pembaca dibatasi ACL Tailscale.
4. Sinkron berkas config hanya menulis di bawah folder rumah worker, mode 600, dengan cadangan `.sidekick-bak`.
5. Sinkron otomatis memegang kunci worker dan tidak pernah mengubah host.
6. Sidekick tidak pernah membuka DB atau berkas alat lain dalam mode tulis.

## 11. Kinerja v1.0
- Siklus `watch` ≤10 dtk. Ukur 29-11: transkrip 1,8 dtk, 9router 1,4 dtk, 13 profil Hermes 0,9 dtk, Orca 0,27 dtk,
  Kanban 0,09 dtk.
- Papan digambar ulang tiap 60 dtk; halaman web membaca `board.json` tiap 30 dtk.
- Lima baris log job dibaca dari berkas log yang sudah ada, tanpa menyalin.

## 12. Batasan tambahan v1.0
- Fitur v1.0 butuh macOS 15+ di host karena `/usr/bin/jq`. Syarat app v0.1 (macOS 14) tidak berubah.
- `kind`, `label`, dan `quiet` opsional di `jobs.jsonl`; app versi lama mengabaikannya.
- Harness di luar tujuh yang disebut PRD §13 tidak punya adaptor.
- Diagram arsitektur di §1 tetap berlaku untuk jalur job; §8 menambah jalur papan dan notifikasi.

## 13. v1.1: `clean` (R38–R48)
Tanda dan arti `mole:` di rujukan: PRD §16.

### 13.1 Arsitektur
```
Host                                              Worker
sidekick clean check|run host ── mo (lokal)
sidekick clean check|run <w>  ── ssh ───────────▶ mo (di worker, HOME worker)
watch ── sisa < ambang dan diam ──▶ claim → daftar lindung → dry-run → saring → mo clean → release
state/clean/<mesin>.json (hasil check dan run terakhir) ◀── dibaca app
```
- CLI tetap pusat (§1): `cmd_clean` baru di `cli/sidekick`, didaftarkan di `case` `cli/sidekick:1335`, hanya untuk
  peran host (`cli/sidekick:1339`). App dan `watch` memanggil perintah yang sama.
- Worker lewat jalur ssh yang ada (`reach`, `cli/sidekick:97`) dengan `REMOTE_ENV` (`cli/sidekick:13`).
- Non-interaktif, stdin `/dev/null`. Temuan penyusun: tanpa TTY `mo clean` langsung jalan di tingkat user
  (`mole:bin/clean.sh:1742`), dan `mo purge` menolak tanpa `--yes` (`mole:lib/clean/project.sh:2441`).
- Batas waktu memakai `/usr/bin/timeout` (baru ada sejak macOS 27.2; runner CI 27.0.1 belum punya), lewat fungsi `cap`
  yang jatuh ke `perl` `alarm` kalau berkas itu tidak ada (kode keluar 142, bukan 124). `[USUL]` U21: check 300 dtk, run 900 dtk;
  lewat batas = gagal, dicatat, dicoba lagi paling cepat sesudah `minHours`.
- Kunci worker: `run` memakai `claim`/`release`, pola `watch_parity` (`cli/sidekick:986`–`989`); worker terkunci atau
  off ditolak (`cli/sidekick:317`), jadi tidak bentrok dengan job. Host tidak punya kunci (`cli/sidekick:315`): diam
  = `state/running/` kosong dan beban di bawah batas (PRD Q11). `check` tidak mengunci, dilewati kalau mesin sibuk.
- Pemicu: `watch_clean` baru, dipanggil dari `watch_once` sesudah `watch_parity` (`cli/sidekick:1037`) dengan cap
  waktu seperti `parity-at` (`cli/sidekick:974`). Sisa disk diambil dari status yang sudah dibaca tiap siklus
  (`df -k /`, `cli/sidekick:377`), tanpa ssh tambahan.

### 13.2 Temuan penyusun tentang Mole 1.75.0 (baca kode dan uji `--dry-run` di HOME tiruan, 30-11)
1. Tidak ada opsi memilih target: `mo purge` hanya menerima `--paths`, `--dry-run`, `--include-empty`, `--yes`,
   `--debug` (`mole:bin/purge.sh:341`–`363`). Daftar target tetap, 34 nama (`mole:lib/clean/purge_shared.sh:18`–`53`).
2. Target BISA dibatasi lewat daftar lindung: purge memuat whitelist yang sama dengan clean (`mole:bin/purge.sh:35`)
   dan pola glob cocok lintas folder (`mole:lib/core/app_protection.sh:775`). Uji: proyek karangan dengan 8 artefak,
   whitelist berisi `/*/node_modules`, `/*/venv`, `/*/vendor`, dan satu path persis → calon hapus tinggal 4 (`.next`,
   `.turbo`, `dist`, `__pycache__`).
3. Mole tidak memeriksa git-ignore (nol `check-ignore` di kodenya). Di uji yang sama, folder `build` yang tidak
   di-ignore tetap jadi calon hapus.
4. Berkas whitelist yang ada menggantikan bawaan opsional Mole (`mole:lib/core/base.sh:541`); proteksi wajib tetap
   (`mole:lib/core/base.sh:199`). Uji: tanpa berkas 25 pola aktif; dengan berkas berisi satu baris tinggal 11 + 1, dan
   `~/.gradle/daemon` yang tadinya terlindung jadi calon hapus.
5. `mo clean` juga mengosongkan Trash (`mole:lib/clean/user.sh:403`; dilewati bila `~/.Trash` di whitelist,
   `user.sh:43`), menjalankan `brew cleanup --prune=30` (`mole:lib/clean/brew.sh:376`), dan prune Docker hanya untuk
   engine lokal (`mole:lib/clean/dev.sh:1630`).
6. `mo clean` memindai `.next`, `__pycache__`, `.dart_tool`, dan `build` di samping `.dart_tool`, di bawah
   `purge_paths` (`mole:lib/clean/caches.sh:282`, `453`). Dari daftar dry-run 15:39 (8,05 GB, 217 item), 6,97 GB ada di `dataRoot`: 33 path di-ignore git (6,69 GB,
   termasuk satu folder `build` 2,56 GB) dan 6 path bukan di dalam repo (0,28 GB). Di HOME: 1,08 GB.
7. Penghapusan permanen, bukan ke Trash: 23 sesi `mo clean` di `mo history` host mencatat `trashed` 0. Tidak ada
   jalan mundur selain membuat ulang.
8. Purge non-interaktif memilih semua yang tidak baru (`mole:lib/clean/project.sh:3539`), umur minimum 7 hari
   (`project.sh:17`), dan keluar 1 kalau pemindaian tidak tuntas (`mole:bin/purge.sh:313`).
9. Hasil pindai tidak stabil: dry-run purge 15:40 = 13,2 GB / 31 item dalam 23 dtk. Diulang 16:49 di bawah
   `taskpolicy -b` saat beban 1 menit 17–24 = 2,55 GB / 9 item dalam 287 dtk; dua akar pindai kena batas waktu Mole
   sendiri (status 124), exit 1. Dua hal berubah sekaligus, jadi belum jelas mana penyebabnya (T-14).
10. `sudo -n true` gagal di kedua Mac, jadi tingkat sistem selalu dilewati (`mole:lib/core/sudo.sh:331`).

### 13.3 Rancangan (usulan penyusun) dan butir uji terbuka
- `[USUL]` U22 Blok daftar lindung. Sebelum tiap `run`, Sidekick menulis ulang blok di antara baris `# >>> sidekick`
  dan `# <<< sidekick` di `~/.config/mole/whitelist` mesin itu (berkas sementara lalu `mv`); baris di luar blok tidak
  disentuh. Kalau berkas belum ada, bawaan opsional Mole disalin dulu ke dalamnya (temuan 4). Isi blok:
  `~/Library/Logs`, `~/.Trash`, folder data Sidekick, `clean.whitelist[]`, dan pola golongan lapor (`/*/node_modules`,
  `/*/venv`, `/*/.venv`, `/*/vendor`, `/*/bin`, `/*/obj`, `/*/.gradle`, `/*/Pods`).
- `[USUL]` U23 Saringan git-ignore. Sidekick membaca calon dari dry-run, menjalankan `git check-ignore` per path di
  `dataRoot`, dan menambahkan path yang tidak di-ignore atau bukan di dalam repo ke blok sebagai path persis. Baru
  sesudah itu `mo` dijalankan sungguhan.
- `[USUL]` U24 Dua tahap. `mo clean` (dengan U22 dan U23) hidup begitu fitur dipasang. `mo purge --yes`
  (`clean.purge`, bawaan `false`) menyala hanya sesudah T-12 lulus.
- `[USUL]` U25 Versi dipatok. Purge otomatis hanya jalan pada Mole mayor.minor yang lulus tes (1.75); versi lain =
  purge dilewati dan dilapor, karena nama target baru di Mole tidak masuk pola U22.
- `[USUL]` U27 App tidak menjalankan `clean` untuk host secara langsung: ia menaruh permintaan di `state/clean/` dan
  `watch` mengerjakannya dalam satu siklus. Alasan: proses turunan app yang membaca `dataRoot` memunculkan dialog
  privasi volume lepas-pasang dan macet (`cli/sidekick:442`).
- TERBUKA T-12 (maintainer, uji): format baris dry-run bukan kontrak Mole. Pada uji 16:49 pembaca sederhana menangkap
  8 dari 9 baris; satu baris memakai `~/`, bukan path mutlak. Sampai ada pembaca yang lulus fixture, U23 untuk purge
  belum bisa dipercaya.
- TERBUKA T-13 (maintainer, sesudah PRD Q15): `mo` di worker ada di `/usr/local/bin`, di luar PATH `REMOTE_ENV`.
  Sidekick mencari `mo` di mana, dan apakah dua pasangan Mole boleh berdampingan.
- TERBUKA T-14 (maintainer, ukur): lama `mo clean` di bawah U26, apakah host tetap responsif, dan apakah prioritas
  latar membuat batas waktu pindai Mole terlewat sehingga hasilnya sebagian (temuan 9). Belum diukur; pembersihan
  sungguhan tidak dijalankan saat menyusun dokumen ini.
- TERBUKA T-15 (maintainer, uji): `mo clean --whitelist` (menu Mole) menulis ulang berkas hanya dengan kepala dan
  pola (`mole:lib/manage/whitelist.sh:94`–`96`), jadi baris penanda blok U22 hilang dan entri Sidekick lama tampak
  sebagai milik pengguna. Cara mengenali milik sendiri tanpa penanda belum dirancang.
- TERBUKA T-16 (maintainer, uji): bagian App leftovers `mo clean` membuang data app yang sudah dihapus sesudah 30
  hari (`mole:lib/clean/apps.sh:5`). Belum diperiksa apakah itu memenuhi K11; di HOME tiruan data karangan di
  `~/Library/Application Support` tidak menjadi calon hapus.
- TERBUKA T-17 (maintainer, uji): `watch` jalan sebagai LaunchAgent, dan jalur status yang ia pakai sengaja tidak
  membaca isi `dataRoot` (`cli/sidekick:442`). Belum diuji apakah proses turunannya boleh memindai volume lepas-pasang tanpa dialog privasi. Kalau
  ditolak, cache di `dataRoot` (6,97 dari 8,05 GB pada dry-run 15:39) tidak terjangkau pembersihan otomatis host.

### 13.4 Keamanan
1. Tidak pernah `sudo`, tidak pernah meminta sandi (R48, AC27).
2. `mo` tanpa `--dry-run` hanya dipanggil sesudah blok daftar lindung tertulis dan terbaca ulang (AC22).
3. `dataRoot` hanya tersentuh lewat `purge_paths` yang diatur pengguna di Mole. Sidekick tidak menulis `purge_paths`
   dan tidak menambah akar pindai. Path di `dataRoot` yang lolos hanya yang di-ignore git (U23).
4. Entri `clean.whitelist[]` divalidasi `config set`: path mutlak atau berawalan `~/`, tanpa `..`, tanpa karakter
   kendali (aturan Mole, `mole:lib/core/base.sh:495`–`518`); selain itu exit 2.
5. Folder backup dan milik runner CI tidak pernah menjadi argumen `mo` (K13, R48).
6. Sidekick tidak menghapus berkas sendiri untuk fitur ini. Semua penghapusan dilakukan Mole dan tercatat di
   `~/Library/Logs/mole/operations.log`.
7. Pengecualian atas §10 butir 6: blok bertanda di `~/.config/mole/whitelist` adalah satu-satunya berkas alat lain
   yang ditulis Sidekick. Berkas Mole lainnya hanya dibaca.

### 13.5 Dampak I/O
- Catatan 30-11: Mac mini membeku saat SSD dibebani. Pembersihan memindai dan menghapus ribuan berkas di SSD yang sama.
- `[USUL]` U26: `mo` dijalankan di bawah `/usr/sbin/taskpolicy -b` (prioritas latar dan I/O disk dibatasi, diwarisi
  proses anak; terukur prioritas 20 → 4) dan hanya saat mesin diam (K12). `nice` saja tidak membatasi I/O.
- Satu pembersihan pada satu waktu di seluruh host (kunci `state/clean/lock`), tidak bersamaan dengan `parity`.
- Siklus `watch` tidak menunggu: pembersihan dilepas ke latar, siklus berikut melihat kuncinya dan lewat (AC19 tetap).

### 13.6 Batasan v1.1
- Angka sisa disk memakai GB desimal, sama dengan app (`app/Sources/Theme.swift:152`); `df -g` menampilkan GiB.
- Ukuran dari dry-run adalah perkiraan Mole. Yang dicatat sebagai hasil = selisih sisa disk sebelum dan sesudah.
- Tanpa Mole fitur ini mati sendiri; bagian lain Sidekick tidak bergantung padanya.

## 14. v1.2: aksi papan dan login web (R49–R63)
Tanda dan arti `hermes:` di rujukan: PRD §23.

### 14.1 Arsitektur
```
HP ── HTTPS, tailnet ──▶ tailscale serve ──▶ 127.0.0.1:web.port, server web (Ruby WEBrick, anak watch)
                                              ├ POST /login ── sandi lewat stdin ──▶ /usr/bin/dscl . -authonly
                                              ├ GET /board.json (perlu sesi) ◀── state/board.json
                                              └ POST /action ──┐
Sidekick.app ── tombol di kartu ───────────────────────────────┤ argv tanpa shell, teks lewat stdin
                                                               ▼
       sidekick board answer|resume|close <id-kartu> ── argv ──▶ hermes kanban comment|unblock|archive
         cek ulang ~/.hermes/kanban.db (mode ro) · satu baris state/actions.jsonl
```
- CLI tetap pusat (§1). Aksi hanya ada di `cmd_board` (`cli/sidekick:1014`); app dan server web memanggil perintah
  yang sama, jadi validasi dan catatan aksi tidak ditulis dua kali.
- `[USUL]` U38 Server web = satu berkas Ruby dengan WEBrick di samping `index.html` (`cli/sidekick:1252`), ikut bundel
  app (`app/build.sh:21`), dijalankan `web_serve` hanya saat `web.login` menyala. Tetap terikat 127.0.0.1, tetap anak
  `watch` dan mati bersamanya (`cli/sidekick:1285`). Ia hanya mengenal rute BSD §8.4, membaca `state/board.json`
  langsung, dan tidak menyajikan isi folder. Tanpa `web.login`, server statis yang ada (`cli/sidekick:1262`) dipakai
  apa adanya, dengan salinan `board.json` tanpa field v1.2 (BSD §8.2).
- `[USUL]` U39 Server tidak pernah memanggil `hermes`. Untuk aksi ia menjalankan `sidekick board …`.
- Sidekick tetap tidak membuka DB Kanban dalam mode tulis (§10 butir 6); yang menulis adalah CLI `hermes` sendiri.
  `tailscale serve` tetap dijalankan pemilik (`cli/sidekick:1251`).

### 14.2 Temuan penyusun (30-11; baca kode dan perintah baca-saja, tidak ada perintah tulis yang dijalankan)
1. Argumen (`hermes kanban <sub> --help`): `comment [--author A] [--max-len N] task_id text…`; `unblock [--reason R]
   task_ids…`; `complete [--result R] [--summary S] [--force] task_ids…`; `archive task_ids…`; `block [--kind K] task_id
   reason…`; pilihan global `--board <slug>`. `--` sebelum id diterima (`show --json -- <id>`, exit 0).
2. `hermes` tidak ada di PATH `watch` (`cli/sidekick:1236`); di host ia ada di `~/.local/bin`. Dipanggil dengan jalur
   penuh dari lingkungan sesempit PATH itu, `show --json` tetap jalan. Satu panggilan `show`: 1,6 dtk (3 kali ukur).
3. Tanpa `--board`, `hermes kanban` memakai papan yang sedang aktif; adaptor membaca `~/.hermes/kanban.db`
   (`cli/sidekick:816`), yaitu papan `default`. Kalau papan aktif diganti, aksi tanpa `--board` mengenai papan lain.
4. `unblock` mengembalikan tugas ke `ready`, atau ke `todo` selama masih ada induk terbuka
   (`hermes:kanban_db.py:3551`); 1 dari 15 tugas `blocked` di host punya induk terbuka. Adaptor hanya menampilkan
   `running`, `blocked`, dan `done` hari ini (`cli/sidekick:820`): tugas yang sudah dijawab hilang dari papan.
   Hitungan blokir tidak dihapus oleh `unblock`, dan blokir berikutnya yang sejenis menaikkannya; pada hitungan 2
   tugas dipindah ke `triage`, bukan `blocked` (`hermes:kanban_db.py:115`, `3235`–`3240`). Semua 15 tugas itu
   berhitungan 1, dan DB host sudah mencatat 63 kejadian `block_loop_detected`. Jadi kalau bot bertanya lagi sesudah
   dijawab, pertanyaan keduanya masuk `triage` dan tidak tampil di papan. Urutannya dibaca dari kode, belum diuji
   (T-22).
5. Komentar ikut dibaca bot saat tugas jalan lagi (`hermes:kanban_db.py:3916`). `unblock --reason` menulis komentar
   `UNBLOCK: …` dalam satu panggilan, tetapi penulisnya mengikuti profil aktif (`hermes:kanban.py:1020`). `unblock`
   ditolak kalau env `HERMES_KANBAN_TASK` terpasang (`hermes:kanban.py:1022`).
6. Pertanyaan bot ada di `payload.reason` kejadian `blocked` terakhir, tabel `task_events`: 164–614 karakter pada 15
   tugas itu, tidak ada yang kosong; kueri untuk semuanya di bawah 0,01 dtk. Membuka DB dengan `mode=ro` secara
   langsung tidak selalu berhasil: sedikitnya 4 panggilan di sesi ini gagal dengan `unable to open database file`, di
   waktu lain 20 dari 20 berhasil. `sq` sudah menangani keadaan ini (`cli/sidekick:787`).
7. Untuk Tutup: `block` pada tugas `blocked` ditolak, atau hanya mengisi jenis blokir yang belum ada
   (`hermes:kanban_db.py:3125`). `complete` menolak penutupan tanpa bukti dan meminta `--result` atau `--summary`
   (`hermes:kanban.py:931`). `archive` tidak punya subperintah pembatal di `hermes kanban --help`. Induk `done` atau
   `archived` melepas anaknya (`hermes:kanban_db.py:3829`); 2 dari 15 tugas `blocked` punya anak yang menunggu.
8. Id tugas = `t_` dan 8 digit heksa (`hermes:kanban_db.py:988`), 15 dari 15 cocok. Fixture tes memakai `t_dec`,
   `t_blk`, `t_old` (`cli/tests/cli.sh:389`, `391`).
9. Username bot: tidak ada kunci username di `.env` profil (yang dibaca hanya nama kunci), `config.yaml`, atau
   `profile.yaml` (28 berkas, semua profil). Di sumber Hermes hanya ditemukan pengambilan saat jalan lewat `getMe`,
   yang butuh token; tidak ditemukan yang menulisnya ke berkas. Bentuk tautan menurut dokumen Telegram:
   `https://t.me/<username>?text=<teks>`; teks masuk kolom ketik, tidak terkirim sendiri.
10. Ruby 2.6.10 dan WEBrick 1.9.1 (gem bawaan) ada di `/usr/bin/ruby` macOS 27.2.1 dan termuat dengan lingkungan
    kosong, bersama `open3`, `securerandom`, `json`. Server statis yang sekarang (`ruby -run -e httpd`) sudah memakai
    WEBrick yang sama (`un.rb` bawaan Ruby), jadi tidak ada dependensi baru.
11. `dscl` mengimpor `getpass(3)` (`nm -u /usr/bin/dscl`). Menurut halaman man-nya fungsi itu membaca dari `/dev/tty`
    kalau ada, baru dari stdin; paling panjang 128 karakter, sisanya dibuang. Dari brief penyusunan, tidak diulang di
    sesi ini: sandi salah = exit 10 dalam ±1 dtk.
12. `pwpolicy -getaccountpolicies` di host hanya berisi aturan isi sandi; tidak terlihat aturan yang mengunci akun.
    `accountPolicyData` akun host mencatat `failedLoginCount` 2, terakhir 30-11 20:09, sebelum sesi penyusunan ini.
    Apakah itu berasal dari uji `dscl` di brief tidak dipastikan (T-20).
13. `tailscale serve` menambah header `Tailscale-User-Login` untuk lalu lintas tailnet dan membuang header itu kalau
    dikirim dari luar; Funnel dan perangkat bertanda tidak membawanya (dokumen Tailscale Serve).
14. Halaman web menggambar ulang seluruh isi tiap 30 dtk (`cli/web/index.html:448`, `464`), jadi isi kolom ketik ikut
    hilang. Di app, kartu adalah satu elemen VoiceOver yang menyembunyikan anaknya (`app/Sources/Board.swift:275`), dan
    klik kartu menjalankan `open` dengan keluaran dibuang (`app/Sources/Board.swift:62`): untuk kartu Hermes Kanban
    tidak ada yang tampil. Dibaca dari kode, tidak diuji di app.

### 14.3 Rancangan (usulan penyusun) dan butir uji terbuka
- Urutan Jawab mengikuti K16: `comment`, lalu `unblock`. Argv di BSD §8.5: `--board default` dipatok (temuan 3),
  `--author owner` (`[USUL]` U41), `--` sebelum id supaya teks berawalan `-` tidak terbaca sebagai pilihan, teks sebagai
  satu unsur argv. Teks jawaban terlihat di daftar proses selama `hermes` jalan; itu bukan rahasia.
- Dua panggilan berarti ada keadaan setengah jadi: komentar tertulis, blokir belum terbuka. Itu dilaporkan (R51), dan
  `resume` membukanya tanpa komentar kedua. Satu panggilan `unblock --reason` (temuan 5) menghindari keadaan itu,
  tetapi tidak dipakai: penulisnya tidak bisa diatur, teksnya diberi awalan, dan K16 menyebut dua langkah.
- `[USUL]` U46 Mencari `hermes`: PATH ditambah `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`, bisa diganti env
  `SIDEKICK_HERMES_PATHS` (pola `mo`, `cli/sidekick:574`). Batas waktu 30 dtk per panggilan (`/usr/bin/timeout`,
  seperti §13.1). Lingkungan prosesnya dipatok: `HERMES_KANBAN_HOME` = `$HOME/.hermes`, yaitu folder yang dibaca
  adaptor (`cli/sidekick:816`), dan tanpa `HERMES_KANBAN_TASK`, `HERMES_KANBAN_DB`, `HERMES_KANBAN_BOARD`. Alasan:
  Hermes menentukan letak papan dari env itu lebih dulu, lalu `HERMES_HOME`, baru HOME (`hermes:kanban_db.py:401`–`409`,
  `552`); tanpa patokan, aksi bisa menulis ke papan yang bukan papan yang ditampilkan. Dibaca dari kode, belum diuji
  (T-18).
- Validasi id dua lapis: bentuk `hermes-kanban:t_[a-z0-9]{1,32}`, lalu tugas itu dibaca ulang dari DB (mode ro, lewat
  `sq`) dan harus `blocked` serta cocok dengan aksinya. Tidak terbaca = tidak dijalankan. Isi `board.json` dan kiriman
  browser tidak dipercaya.
- Teks jawaban: 1–2000 karakter sesudah dipangkas, UTF-8 sah, karakter kendali selain baris baru dibuang.
- Alur login (R55–R57), berhenti di cek pertama yang gagal: header `Tailscale-User-Login` ada dan `Origin` sama dengan
  `Host` (403) → belum terkunci (429) → nama akun = `id -un` (401) → `dscl . -authonly` dengan sandi lewat stdin (401)
  → sesi dibuat dan cookie dikirim (204). Dua macam 401 itu sama-sama dihitung sebagai gagal. Tiap permintaan
  sesudahnya: cookie dicocokkan dengan sesi di memori, lalu umur diam dan umur mutlak dicek.
- `[USUL]` U45 Dengan login menyala, `/login` dan `/action` menolak (403) permintaan tanpa header
  `Tailscale-User-Login`. Funnel dan perangkat bertanda jadi tidak bisa mencoba sandi; akibatnya HP yang terdaftar
  sebagai perangkat bertanda juga tertolak. Proses lokal di host bisa memalsukan header itu; ia memang sudah bisa
  menjalankan `dscl` sendiri. Isi header dicatat sebagai pelaku.
- Sesi hanya di memori server (token acak 32 bita); server mulai ulang = masuk lagi. Aksi dijalankan satu per satu.
- TERBUKA T-18 (maintainer, uji): `comment`, `unblock`, `archive` sungguhan di papan uji buatan sendiri: kode keluar,
  teks berawalan `-`, teks berisi baris baru. Belum dijalankan; sesi ini baca-saja.
- TERBUKA T-19 (maintainer, uji): `dscl` membaca `/dev/tty` lebih dulu (temuan 11), jadi server harus melepas terminal
  kendali sebelum memanggilnya. Juga sandi berhuruf non-ASCII dan sandi lebih dari 128 karakter (ditolak, tidak
  dipotong).
- TERBUKA T-20 (maintainer, uji; menyentuh akun, perlu izin pemilik): apakah `dscl . -authonly` yang gagal menaikkan
  hitungan gagal macOS, dan apakah itu bisa mengunci akun di Mac yang punya aturan kunci.
- TERBUKA T-21 (maintainer, uji di HP): tautan `t.me/<username>?text=` membuka chat bot dengan teks terisi di Telegram
  iOS dan macOS.
- TERBUKA T-22 (maintainer, ukur di papan uji): sesudah `unblock`, berapa lama sampai bot mengambil tugas; apa yang
  terjadi kalau gateway Hermes mati; dan apakah pertanyaan kedua bot benar masuk `triage` (temuan 4). Menentukan angka
  10 menit di R63.
- TERBUKA T-23 (maintainer, uji): server WEBrick dengan POST, cookie, dan stdin ke proses anak belum dicoba; yang
  dicek di sesi ini hanya bahwa pustakanya termuat (temuan 10). Juga cookie `Secure` berawalan `__Host-` dan isi
  header `Host` serta `Origin` di balik `tailscale serve`, dua aksi bersamaan, dan siklus `watch` tetap ≤10 dtk (AC19).

### 14.4 Keamanan
1. Sandi Mac membuka seluruh Mac. Jalurnya hanya: badan POST lewat HTTPS → memori server → stdin `dscl`. Tidak pernah
   di argv, env, log, `actions.jsonl`, pesan galat, atau berkas; badan `/login` tidak pernah dicatat. Dari `tailscale
   serve` ke server ia lewat loopback tanpa TLS; menyadapnya butuh hak root atau akses BPF di host.
2. `dscl` dipanggil dengan jalur mutlak. Nama akun harus sama dengan `id -un` (`[USUL]` U43); nama lain dijawab 401
   yang sama tanpa memanggil `dscl`. Sandi kosong ditolak. Env `SIDEKICK_DSCL` dan `SIDEKICK_WEB_USER` hanya untuk tes
   (IPD); keduanya hanya bisa dipasang oleh akun yang sama.
3. Batas percobaan dihitung Sidekick sendiri, untuk semua pengirim sekaligus, dan bertahan saat server mulai ulang
   (`state/watch/login-fails`); selama masa tolak sandi benar pun ditolak. Akibat yang diterima: orang di tailnet bisa
   membuat login web tertolak 15 menit. App dan CLI tidak terpengaruh. Batas 5 per 15 menit masih memberi paling
   banyak 480 tebakan per hari, dan aturan sandi host hanya menuntut 4 karakter (temuan 12): untuk sandi lemah itu
   belum cukup (PRD Q22).
4. Cookie `__Host-sidekick`: `Secure; HttpOnly; SameSite=Strict; Path=/`. Tiap POST wajib membawa token CSRF sesi di
   header `X-Sidekick-CSRF`, `Content-Type: application/json`, dan `Origin` yang sama dengan `Host`. Tiap jawaban
   membawa `Cache-Control: no-store` dan CSP `frame-ancestors 'none'`, supaya tombol tidak bisa ditumpangi bingkai.
5. Semua proses anak dijalankan sebagai argv tanpa shell: `dscl`, `sidekick`, `hermes`. Tidak ada teks dari browser
   yang menjadi bagian baris perintah shell atau SQL.
6. Teks dari bot (`ask`) tak tepercaya seperti judul (§10 butir 1): ditulis sebagai teks, tidak pernah sebagai HTML.
7. Tautan Telegram dirakit dari `board.bots` yang divalidasi `config set` dan dari id tugas; teksnya di-enkode.
8. CLI tidak menambah hak: proses milik akun yang sama sudah bisa memanggil `hermes kanban` langsung. Catatan aksi
   membedakan jalur `web`, `app`, dan `cli`.
9. Pengecualian atas §10 butir 3: dengan `web.login` menyala server web punya titik tulis dan autentikasi sendiri.

### 14.5 Batasan v1.2
- Tanpa CLI `hermes` aksi mati sendiri (R62); login, papan, dan bagian lain Sidekick tidak bergantung padanya.
- Login dan aksi web butuh `/usr/bin/ruby` dengan WEBrick. Tanpa itu dan dengan `web.login` menyala, halaman tidak
  disajikan sama sekali dan `doctor` FAIL: server tidak boleh diam-diam turun ke halaman tanpa login.
- Hanya papan `default` Hermes, hanya di host. Akun Mac bersandi kosong tidak bisa login di web.
- Sidekick tidak tahu apakah bot benar-benar lanjut sesudah blokir terbuka; ia hanya melihat status tugas (R63).
- Tugas yang sudah dijawab dan jatuh ke `todo` karena menunggu induknya tidak tampil di papan sampai induknya selesai.
