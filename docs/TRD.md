# TRD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.0 · 2026-11-29 · Status: **draft 1.0**
- Disusun bersama agen LLM (Claude Opus 5.5). Kebutuhan: lihat PRD.md §4.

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
