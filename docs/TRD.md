# TRD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.1 · 2026-11-30 · Status: draft 1.1; bagian v1.1 belum ditinjau pemilik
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
- Batas waktu memakai `/usr/bin/timeout` (ada di kedua Mac, macOS 27.2.1). `[USUL]` U21: check 300 dtk, run 900 dtk;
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
