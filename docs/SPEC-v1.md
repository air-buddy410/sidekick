# Spec v1.0: Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 0.1 · 2026-11-29
- Status: **disetujui pemilik 29-11** ("ikut saran semua" atas lima pertanyaan ringkasan; lihat §14a)
- Disusun bersama agen LLM (Claude Fable 5.2). Titik awal: v0.1.2, commit `99865db`.
- Berkas sementara. Setelah disetujui, isinya dipindahkan ke enam dokumen (`PRD`, `TRD`, `AFD`, `DBD`, `BSD`, `IPD`) dan
  berkas ini dihapus supaya tidak ada versi kembar.
- Tanda `[UKUR]` = diukur di mesin pemilik pada 29-11. Pilihan penyusun bertanda `[USUL]` ikut disetujui pemilik
  pada 29-11 lewat ringkasan; perubahannya ditulis di §14a, bukan disunting di dalam usulnya.
- Catatan nama: "v1" di enam dokumen lama berarti rilis pertama, yang terbit sebagai v0.1.x. Revisi dokumen mengganti
  sebutan itu menjadi v0.1.

## 1. Tujuan
Kata pemilik (29-11): "aku ingin ada visualisasi jika ada pekerjaan di worker, sekarang aku ga tau macbook itu sedang
kerja atau apa, dan ada juga dia sedang mengerjakan apa, artinya harus lengkap report dan notifikasinya".

Kata pemilik tentang papan (29-11): "semua harnes seperti codex, claude code, omp, orca, harmes agent kelihatan
reportnya semua, seperti kanban, perlu keputusan, seperti papan di game employee tapi berbentuk gui"; "biar gampang aku
track apa yang kelewat dan apa saja yang butuh keputusan dan mereka sedang apa"; "jadi report saja, untuk eksekusi
tetap di harnes masing".

v1.0 selesai kalau pemilik, tanpa bertanya ke bot, bisa menjawab empat hal dari menu bar, HP, atau satu halaman:
worker sedang mengerjakan apa dan untuk siapa, job mana yang gagal, agen mana yang menunggu keputusannya, dan apa
yang macet.

## 2. Keputusan pemilik (29-11)
Q1 sampai Q7 = teks pilihan yang dipilih pemilik. Q8 = satu kata pemilik atas usulan penyusun.
- Q1 kanal: "Di Mac (menu bar + notifikasi macOS) dan di HP (Telegram)".
- Q2 notifikasi: "Notifikasi tiap job yang mulai dan selesai/gagal, plus ringkasan harian".
- Q3 kesetaraan: "Sidekick menyamakan otomatis: versi alat dan config agen ikut disamakan".
- Q4 CI: "Tampil sebagai job biasa (repo + PR), notifikasi Telegram hanya kalau CI gagal".
- Q5 papan: "Tab di app Mac dan halaman web yang bisa dibuka di HP".
- Q6 lingkup papan: "Masuk v1.0 lengkap semua harness sekaligus (tambah ±25-30 jam)".
- Susulan pemilik: "aku juga ingin integrasi dengan 9router juga".
- Daftar harness (pemilik, sesudah membaca draf ini): "aku prefer yang terkenal dan sering dipakai saja", "seperti
  kasus kita contohnya, codex, antigravity, claude code, hermes agent, orca, OMP, opencode dll". Daftar di §7
  mengikuti tujuh nama itu; "dll" belum diisi (T-10).
- Q7 9router: "Pemakaian per model dan provider hari ini (token dan jumlah request)".
- Q8: "gas". Yang disetujui dengan kata itu (ringkasan penyusun, bukan kata pemilik):
  CLI jadi pusat; `sidekick watch` di latar host; label pengirim per job; worker selalu
  ikut host; bot Telegram baru khusus Sidekick dengan token di Keychain; ringkasan harian 21:00; papan empat kolom
  yang hanya membaca; halaman web hanya lewat Tailscale; harness yang tidak bisa melaporkan "menunggu keputusan"
  dengan andal hanya tampil sedang kerja atau selesai; panel 9router membaca `usageHistory` langsung.
- Q8 membatasi izin pada penyusunan spec, enam dokumen, dan brief desain. Pembangunan menunggu tinjauan spec ini.
- K9 (29-11): "ikut saran semua" atas lima pertanyaan ringkasan. Rinciannya di §14a.

## 3. Asumsi
1. Host dan worker memakai macOS 15 atau lebih baru untuk fitur v1.0 (`watch`, `board`, `usage`, Telegram), karena
   semuanya butuh `/usr/bin/jq`. Syarat fitur v0.1 tidak berubah (macOS 14).
2. Satu host. `watch` hanya jalan di host.
3. Papan membaca berkas milik alat lain di akun pengguna yang sama. Tidak ada akses lintas akun.
4. Pengguna yang tidak memakai Telegram, Tailscale, 9router, atau salah satu harness tidak perlu menyetel apa pun:
   bagian itu tidak tampil.

## 4. Peta kemampuan
| Modul | Tanggung jawab | Bergantung pada |
|---|---|---|
| `job-report` | Label pengirim, job luar (`claim`/`release`), log langsung, tampilan job di worker | (dasar) |
| `notify` | `sidekick watch`, Telegram, aturan notifikasi, ringkasan harian | `job-report` |
| `parity` | Banding dan samakan versi alat, versi CLI agen, berkas config agen | `job-report` (kunci, job luar) |
| `board` | `sidekick board --json`, sembilan adaptor sumber, tab Papan di app | `job-report` |
| `usage` | `sidekick usage --json`, panel pemakaian 9router | (lepas) |
| `web` | Halaman papan untuk HP | `board`, `usage`, `notify` (proses `watch`) |

Urutan bangun: `job-report` → `notify`, `parity`, `board`, `usage` (bisa paralel) → `web` → integrasi di mesin
pemilik → rilis. Satu rilis v1.0; tiap modul meninggalkan `main` dalam keadaan bisa dirilis.

## 5. Kebutuhan (melanjutkan PRD R1 sampai R19)
### 5.1 `job-report`
- R20 Label pengirim. `sidekick run --label "<teks>"` atau env `SIDEKICK_LABEL`. Label tampil di menu, Ringkasan,
  Riwayat, notifikasi, dan papan. Paling panjang 80 karakter; karakter kendali dan baris baru dibuang.
- R21 Job luar. `sidekick claim <worker|host> --label <teks> [--cmd <teks>] [--quiet] [--pid <n>]` mengambil kunci
  worker (kunci yang sama dengan `run`), mencatat baris mulai, dan mencetak id job. `sidekick release <id> [--exit <n>]`
  mencatat baris selesai dan melepas kunci. `claim host` hanya mencatat. Kunci milik pid yang sudah mati dibersihkan
  pada `run` atau `claim` berikutnya. `--quiet` = job hanya memicu notifikasi kalau gagal (Q4).
- R22 Log langsung. Ringkasan menampilkan 5 baris terakhir log tiap job berjalan dan memperbaruinya paling lambat
  2 detik selama bagian itu terlihat. Job luar tidak punya log.
- R23 Tampilan di worker. Setiap mulai dan selesai, host menulis daftar job yang sedang dijalankan worker itu ke satu
  berkas di worker (`~/.sidekick/running.json`, ditulis utuh, atomik). App mode worker menampilkan label, perintah,
  dan sejak kapan. Untuk `run`, penulisan ini menumpang perintah ssh yang sudah ada.

### 5.2 `notify`
- R24 `sidekick watch` jalan sebagai LaunchAgent di host dan bekerja tanpa app terbuka. `sidekick watch install` dan
  `uninstall` memasang dan mencabutnya. Hanya satu instans. `watch` melacak job per id, bukan per posisi berkas,
  karena CLI memangkas `jobs.jsonl`. Saat pertama jalan, job lama ditandai sudah terkirim.
- R25 Telegram. Pesan untuk job mulai, selesai, dan gagal; untuk worker tak terjangkau, SSD putus, dan tunnel mati
  (sekali per kejadian, sama seperti R9). Isi: label, mesin, jalur, lama, kode keluar, dan 80 karakter pertama
  perintah. Job `--quiet` hanya dikirim kalau gagal. Bot hanya mengirim: tidak ada perintah yang diterima dari
  Telegram.
  - `[USUL]` U1: job yang mulai dan selesai dalam satu siklus (30 detik) dikirim sebagai satu pesan "selesai".
    `[UKUR]` 11 dari 26 job di riwayat selesai di bawah 10 detik.
  - `[USUL]` U2: aturannya memakai `notify.longJobSeconds` yang sudah ada. Nilai 0 = tiap job mulai dan selesai
    (Q2, dipasang di mesin pemilik). Nilai N = tanpa pesan mulai, pesan selesai hanya untuk job N detik atau lebih.
    Gagal selalu dikirim. Bawaan pemasangan baru tetap 60.
  - Gagal kirim: dicoba lagi tiap siklus tanpa pesan ganda. Pesan mulai dan selesai yang berumur lebih dari 1 jam
    dibuang; pesan gagal disimpan sampai 24 jam.
- R26 Ringkasan harian pukul `telegram.summaryTime` (bawaan 21:00, waktu lokal), sekali per hari: jumlah job per
  mesin, job gagal beserta labelnya, job terlama, jumlah job luar dan yang gagal, keadaan kesetaraan alat, jumlah
  kartu "Perlu keputusanmu" dan umur yang tertua.
  - `[USUL]` U13: tanpa laporan mingguan dan tanpa angka "waktu dihemat". Angka itu butuh waktu pembanding di host
    yang tidak pernah diukur.
- R27 Notifikasi macOS memakai aturan R25 dan tetap dikirim app di host.
  - `[USUL]` U11: worker hanya menampilkan job di menunya (R23), tanpa notifikasi sendiri.
- `[USUL]` U12: teks pesan Telegram tersedia dalam Inggris dan Indonesia (`telegram.lang`, bawaan `en`).

### 5.3 `parity`
- R28 Versi alat. `sidekick tools` membandingkan versi paket yang ada di kedua sisi (brew leaves, cask, npm -g,
  uv tool) dan melaporkan empat keadaan: tidak ada, lebih tua, lebih baru, sama.
  - `[USUL]` U3: `tools sync` memasang yang tidak ada (seperti sekarang), menaikkan brew dan cask yang lebih tua,
    dan mematok npm serta uv ke versi host persis, naik atau turun. Brew dan cask yang lebih baru di worker hanya
    diberi peringatan, karena Homebrew umumnya tidak menyediakan versi lama. Host tidak pernah diubah.
- R29 Versi CLI agen. `[USUL]` U4: `tools.versions` berisi daftar `{"check": "<perintah>", "fix": "<perintah>"}`.
  Sidekick menjalankan `check` di kedua sisi dan membandingkan angka versi pertama di keluarannya. `fix` opsional,
  dijalankan di worker dengan `{version}` diganti versi host. Tanpa `fix`: peringatan saja.
- `[UKUR]` Keadaan mesin pemilik 29-11: paket yang ada di kedua sisi, di luar daftar kecuali. Worker lebih baru
  dari host: 9 paket brew, 2 cask, 8 alat uv, 2 paket npm. Worker lebih tua: 3 paket brew, 4 paket npm, dan tiga
  CLI agen (omp, claude, codex). Sama: 20 paket. Dengan U3, 11 paket brew dan cask yang lebih baru itu tetap
  jadi peringatan sampai host di-upgrade dengan tangan.
- R30 Berkas config agen. `[USUL]` U5: `files` berisi daftar `{"path": "~/…", "from": "~/…"}`. Sidekick
  membandingkan sha256 dan menyalin berkas utuh dari host ke worker dengan mode 600, menyimpan versi lama worker
  sebagai `<berkas>.sidekick-bak`. `from` opsional: sumber di host yang berbeda dari `path`, untuk berkas yang
  sengaja berbeda per mesin. Sidekick tidak menggabungkan isi dan tidak pernah menulis isi berkas ke log atau layar.
  `path` di luar folder rumah atau memuat `..` ditolak (exit 2).
- R31 Otomatis. `watch` memeriksa tiap jam. Kalau ada selisih, worker hidup, terjangkau, dan tidak terkunci, `watch`
  menjalankan `tools sync` lalu `files sync`.
  - `[USUL]` U7: sinkron itu memegang kunci worker dan tercatat sebagai job luar berlabel `sidekick: parity`
    (quiet), supaya terlihat di menu dan tidak bertabrakan dengan job lain.
  - `[USUL]` U6: `parity.auto` bawaan mati untuk pemasangan baru dan hidup di mesin pemilik (Q3).
- `sidekick doctor` menambah tiga cek: versi alat, versi CLI agen, berkas config.

### 5.4 `board`
- R32 `sidekick board --json` mengumpulkan kartu dari semua sumber yang ada di mesin ke satu bentuk (§6.3) dengan
  empat keadaan: `decide` (Perlu keputusanmu), `working` (Sedang kerja), `done` (Selesai hari ini), `stuck` (Macet
  atau terlewat). `watch` menulis hasilnya ke `state/board.json` tiap 60 detik.
  - `[USUL]` U9: kolom keempat berisi hal yang macet tanpa menunggu pemilik (blokir bukan permintaan masukan, agen
    tanpa kabar, job gagal, sumber yang tidak terbaca). Kartu "Perlu keputusanmu" diurutkan dari yang tertua dan
    menampilkan umurnya, supaya yang terlewat ada di atas.
- R33 Sembilan adaptor sumber untuk tujuh harness dan job Sidekick sendiri (§7). Tiap adaptor aktif hanya kalau sumbernya ada, punya batas waktu 5 detik, dan gagal
  dengan lunak: sumber lain tetap tampil dan sumber yang gagal muncul di `sources[]` beserta galatnya.
- `[USUL]` U15: `board.exclude` berisi daftar `"<sumber>"` atau `"<sumber>:<agen>"` yang dibuang sebelum
  `board.json` ditulis. Alasan: judul sesi dan tugas ikut tampil di halaman web, dan sebagian agen memegang hal
  pribadi (T-9).
- R34 Tab Papan di app Mac: empat kolom, kartu berisi agen, harness, mesin, sedang apa, sejak kapan. Tanpa `watch`,
  app memanggil `sidekick board --json` sendiri selama tab terlihat.
- R37 Papan hanya membaca. Tidak ada tombol yang menjawab, menyetujui, menghentikan, atau menjalankan sesuatu.
  Klik kartu menjalankan perintah `open` milik kartu (membuka harness asalnya). Kartu tanpa `open` tidak bisa
  diklik dan hanya menampilkan rinciannya.

### 5.5 `usage`
- R36 `sidekick usage --json` membaca tabel `usageHistory` 9router (hanya-baca) sejak 00:00 waktu lokal dan
  mengelompokkannya per provider dan model: jumlah request, token input, token cache, token output. Panelnya tampil
  di tab Papan dan halaman web, hanya kalau berkas 9router ada.
  - `[USUL]` U10: cache ditampilkan terpisah dari input. `[UKUR]` kolom `tokens` menyimpan `cached_tokens` sendiri,
    dan pada data pemilik hampir setengah token prompt satu provider tercatat sebagai cache. Kolom `cost` tidak
    ditampilkan: satuannya belum diketahui.
  - Di luar pilihan pemilik (Q7): pemakaian per bot, peringatan kuota, dan menyalurkan job worker lewat 9router.

### 5.6 `web`
- R35 Satu halaman statis (`index.html`, tanpa dependensi) yang membaca `board.json` tiap 30 detik: empat kolom
  yang menumpuk di layar HP, panel pemakaian, keadaan worker. Dua bahasa mengikuti bahasa browser, terang dan gelap
  mengikuti sistem. Kalau data lebih tua dari 3 menit, halaman menampilkan jam data terakhir.
  - `[USUL]` U8: `watch` menjalankan server berkas bawaan macOS (`/usr/bin/ruby -run -e httpd`; `python3 -m
    http.server` kalau ruby tidak ada) yang terikat ke 127.0.0.1 di `web.port` dan hanya menyajikan folder
    `state/web/` (dua berkas). `[UKUR]` keduanya menjawab 200 untuk berkasnya, menolak `../`, dan tidak terjangkau
    dari alamat LAN. Server sendiri diperlukan karena `tailscale serve` di macOS varian App Store dan Standalone
    tidak bisa menyajikan berkas, hanya meneruskan port (dokumen Tailscale, dibaca 29-11). Pengguna sendiri yang menjalankan
    `tailscale serve --bg --https=<port> http://127.0.0.1:<web.port>`; `doctor` mencetak perintahnya. Sidekick tidak
    mengubah pengaturan Tailscale.
  - Tanpa `web.port`, tidak ada server yang jalan.

## 6. Data (perubahan BSD)
### 6.1 `jobs.jsonl`, `state/running/<id>`, `status --json`
Baris mulai mendapat tiga field baru: `label` (string atau null), `kind` (`"run"` atau `"external"`), `quiet` (bool).
`jobs[]` di `status --json` ikut membawa `label` dan `kind`. Baris lama tanpa field itu tetap sah.
Dua celah dokumen lama yang ikut dibetulkan: status `rejected` (sudah ditulis kode, belum ada di BSD §3) dan bentuk
`status --json` di mode worker.

### 6.2 `config.json` (tetap `version` 1, semua kunci baru opsional)
| Kunci | Tipe | Bawaan | Kebutuhan |
|---|---|---|---|
| `telegram.chatId` | string | tidak ada | R25, diisi `sidekick telegram link` |
| `telegram.summaryTime` | `"HH:MM"` | `"21:00"` | R26 |
| `telegram.lang` | `"en"` atau `"id"` | `"en"` | U12 |
| `tools.versions[]` | `{check, fix?}` | kosong | R29 |
| `files[]` | `{path, from?}` | kosong | R30 |
| `parity.auto` | bool | `false` | R31 |
| `board.exclude[]` | string | kosong | U15 |
| `web.port` | int 1024 sampai 65535 | tidak ada | R35 |
Token bot tidak ada di berkas ini. Tempatnya Keychain login (layanan `io.github.sidekick`, akun `telegram-bot-token`).

### 6.3 `state/board.json`
```json
{"ts": "2026-11-29T13:00:00+08:00",
 "sources": [{"name": "hermes-kanban", "ok": true, "error": null, "cards": 14}],
 "cards": [{"id": "hermes-kanban:t_1a2b", "source": "hermes-kanban", "harness": "Hermes", "agent": "design",
            "machine": "host", "title": "Review menu bar glyph", "state": "decide",
            "since": "2026-11-29T09:12:00+08:00", "reason": "needs_input",
            "open": ["hermes", "kanban", "show", "t_1a2b"]}],
 "workers": [{"name": "macbook", "switch": "on", "path": "cable", "busy": true}],
 "usage": {"since": "2026-11-29T00:00:00+08:00",
           "rows": [{"provider": "p", "model": "m", "requests": 0, "input": 0, "cached": 0, "output": 0}]}}
```
`open` adalah larik argv atau null. `usage` null kalau 9router tidak ada. Nilai di contoh ini karangan.

### 6.4 Kontrak CLI baru
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick claim <worker\|host> --label <t> [--cmd <t>] [--quiet] [--pid <n>]` | id job | 0; 1 worker terkunci atau off; 2 salah pakai |
| `sidekick release <id> [--exit <n>]` | tidak ada | 0; 2 id tak dikenal |
| `sidekick watch [install\|uninstall]` | log ke `~/Library/Logs/Sidekick/watch.log` | 0 |
| `sidekick telegram set` | membaca token dari stdin, tanpa gema | 0; 2 token ditolak Telegram |
| `sidekick telegram link` | chat id dari pesan pribadi pertama ke bot | 0; 1 belum ada pesan |
| `sidekick telegram test` | mengirim satu pesan uji | 0; 1 gagal |
| `sidekick tools [sync] [--json] [<nama>]` | `missing` seperti sekarang, ditambah `older` dan `newer` | 0 |
| `sidekick files [sync] [--json] [<nama>]` | per berkas: `same`, `differs`, `synced`, `missing` | 0; 2 path tidak sah |
| `sidekick board --json` | §6.3 tanpa `usage` | 0 |
| `sidekick usage --json` | isi `usage` di §6.3 | 0; 1 sumber tidak ada |

## 7. Sumber papan: apa yang bisa dibaca `[UKUR]`
| Sumber | Dibaca dari | Sedang kerja | Perlu keputusanmu | Catatan ukur |
|---|---|---|---|---|
| Job Sidekick | `state/running`, `jobs.jsonl` | job berjalan | tidak ada | job gagal hari ini masuk Macet |
| Kanban Hermes | `~/.hermes/kanban.db` (sqlite) | `running`, heartbeat 10 menit terakhir | `blocked` + `block_kind` `needs_input` | andal. `kanban list --json` tidak membawa `block_kind`, jadi dibaca dari sqlite (0,09 detik) |
| Orca | `orca agent list --json` | `working` | `waiting`, `blocked` | CLI menyediakan keempat keadaan (0,27 detik). Saat diukur tidak ada agen yang menunggu, jadi pemetaan ini belum teramati langsung |
| Chat Hermes | `~/.hermes/profiles/*/state.db` | sesi dengan pesan baru | panggilan `clarify` yang belum dijawab | 13 profil terbaca 0,89 detik kalau kueri dibatasi rentang id; 12,8 detik kalau memindai waktu |
| Claude Code | `~/.claude/projects/*/*.jsonl` | catatan terakhir `tool_use` | `AskUserQuestion` tanpa `tool_result` | catatan dialog izin tidak ditemukan di sampel transkrip, jadi tidak terlihat |
| omp | `~/.omp/agent/sessions/*/*.jsonl` | catatan terakhir `toolUse` | **tidak bisa** | di sampel 24 jam, transkrip hanya memuat `stop`, `toolUse`, `aborted`, dan tidak ada alat bertanya |
| Codex | `~/.codex/sessions/**/rollout-*.jsonl` | `task_started` tanpa `task_complete` | **tidak bisa** | tidak ada peristiwa bertanya di sampel; sesi terakhir di folder itu berumur lebih dari dua bulan. Proses agen yang diluncurkan Orca membawa variabel `CODEX_HOME`; nilainya belum diperiksa, jadi sesi Codex bisa berada di folder lain |
| OpenCode | `~/.local/share/opencode/opencode.db` (sqlite) | pesan terakhir asisten berakhir `tool-calls` | alat `question` berstatus `running` | 27 sesi induk dalam 30 hari, kueri 0,01 detik. 11 `question` sudah dijawab dan 1 menggantung sejak Agustus, jadi perlu batas umur (U14) |
| Antigravity | `~/.gemini/antigravity-cli/conversations/*.db` (sqlite per percakapan) | berkas percakapan baru berubah | **tidak bisa** | status langkah berupa kode angka tanpa dokumen (3, 6, 7 di sampel) dan isinya protobuf. 49 percakapan, yang terakhir 23-09. Hanya terbuka dengan `immutable=1` |

- Sesuai Q8, omp, Codex, dan Antigravity yang jalan di luar Orca hanya tampil sebagai sedang kerja atau selesai. Di
  dalam Orca, keadaannya dibaca dari Orca. `[UKUR]` hook status Orca terpasang untuk Claude Code dan Antigravity,
  belum untuk Codex; agen omp membawa variabel hook Orca. `[UKUR]` 30 dari 37 sesi induk omp dalam 24 jam jalan di folder kerja Orca.
- Sesi transkrip yang foldernya sama dengan agen yang sedang terdaftar di Orca dibuang supaya tidak ganda.
- `[USUL]` U14: keadaan diambil dari catatan terstruktur terakhir, bukan dari jam ubah berkas. Sesi "sedang kerja"
  tanpa catatan baru lebih dari 2 jam, atau tugas Kanban `running` dengan heartbeat lebih tua dari 10 menit, pindah
  ke Macet.
- Membaca sqlite milik alat lain: `mode=ro`. `[UKUR]` cara itu gagal 8 dari 20 percobaan pada Kanban ("unable to
  open database file"); sebabnya belum dipastikan. Dengan cadangan `immutable=1` yang hanya dipakai kalau berkas `-wal` kosong: 20 dari
  20. Sidekick tidak pernah membuka DB alat lain dalam mode tulis.
- Untuk Orca, chat Hermes, dan Claude Code, keadaan menunggu disimpulkan dari bentuk catatan. Saat diukur tidak ada
  agen yang sedang menunggu; yang teramati hanya pasangan tanya dan jawab yang sudah selesai (T-2).
- Perintah `open`: untuk Orca `orca worktree activate` (perintahnya ada, perilakunya belum diuji). Untuk sumber lain
  belum ada cara buka yang teruji (lihat §12).

## 8. Keamanan
1. Label, judul, perintah, dan alasan adalah teks tak tepercaya. Di berkas: di-escape sebagai JSON. Di web: ditulis
   sebagai teks (`textContent`), tidak pernah sebagai HTML. Perintah `open` dijalankan sebagai argv tanpa shell.
2. Token Telegram masuk lewat stdin, disimpan di Keychain, dan diberikan ke `curl` lewat `-K -` (stdin), jadi tidak
   pernah ada di argumen proses, log, config, atau riwayat job. Proses lain milik pengguna yang sama bisa membacanya
   lewat `security`; itu setara berkas bermode 600.
3. Pesan Telegram memuat potongan perintah. README memperingatkan lagi: jangan menaruh rahasia di argumen.
4. Halaman web statis, terikat ke 127.0.0.1, tanpa titik tulis. Jalan keluarnya hanya `tailscale serve` yang
   dijalankan pengguna. Semua perangkat di tailnet itu bisa membaca judul tugas; pembatasnya ACL Tailscale.
5. `files sync` hanya menulis di bawah folder rumah worker, mode 600, dengan cadangan.
6. Sinkron otomatis hanya jalan saat worker tidak terkunci dan tidak pernah mengubah host.
7. `tools/check-private.sh` exit 0 sebelum setiap push (AC6). Fixture tes dibuat dari data karangan.

## 9. Perintah, struktur, gaya
- Bangun: `app/build.sh` (menjalankan selftest). Tes: `bash cli/tests/cli.sh`. `[UKUR]` di `99865db`: 52 cek lulus
  dalam 21,6 detik. Data rumah: `tools/check-private.sh`. Rilis: `tools/release.sh`.
- Struktur tetap: `cli/sidekick` satu berkas bash 3.2 (sekarang 593 baris), `app/Sources/*.swift` (2.333 baris),
  `cli/tests/`. Tambahan: `cli/board.html`, `cli/tests/fixtures/<sumber>/`. Tanpa dependensi pihak ketiga: `jq`,
  `sqlite3`, `curl`, `security`, `ruby` ada di macOS 27 pemilik tanpa pemasangan; `doctor` memeriksanya.
- Gaya mengikuti kode yang ada. Komentar bahasa Inggris, hanya untuk alasan yang tidak terbaca dari kode. Jalan
  pintas yang punya batas ditulis seperti ini:
```bash
# shortcut: ssh reports a dropped connection as 255, so a command that itself exits 255 is logged as interrupted.
st=ok; [ $rc = 0 ] || st=failed; [ $rc = 255 ] && st=interrupted
```
- Di mesin pemilik, CLI yang terpasang adalah symlink ke berkas kerja di checkout utama repo. Mengubah
  `cli/sidekick` di sana langsung mengubah CLI yang dipakai bot dan CI. Pengembangan v1.0 dilakukan di worktree
  terpisah (branch `v1`), dan symlink dipindah ke CLI di dalam app terpasang sebelum kode pertama digabung.

## 10. Batas kerja
- Selalu: tes CLI dan `check-private.sh` sebelum push; satu modul per PR; enam dokumen diperbarui bersama kodenya.
- Tanya pemilik dulu: push, merge, rilis; mengubah pengawas CI di mesin pemilik; `tailscale serve`; menyalakan
  `parity.auto` dan sinkron berkas pertama di worker asli; membuat bot Telegram (token diketik pemilik sendiri).
- Tidak pernah: menulis ke DB atau berkas alat lain; menaruh token di argumen, log, config, atau chat; mengubah
  paket di host secara otomatis; menjalankan apa pun dari Telegram atau web; membuka papan di luar Tailscale.

## 11. Kriteria penerimaan (melanjutkan AC1 sampai AC7)
- AC8 (R20, R21): `run --label` menulis `label` di baris mulai. Selama `claim` aktif, `run` berikutnya jalan di host
  dengan `pick` `all-busy`. `release` melepas kunci. Kunci milik pid mati hilang pada `run` berikutnya.
- AC9 (R22, R23): job 30 detik yang mencetak satu baris per detik tampil di Ringkasan dengan baris terbaru tidak
  lebih tua dari 2 detik; app di worker menampilkan labelnya dalam 30 detik.
- AC10 (R24, R25): dengan Telegram tiruan lokal dan `longJobSeconds` 0: job 3 detik = 1 pesan, job 90 detik = 2
  pesan, job quiet yang gagal = 1 pesan, job quiet yang sukses = 0 pesan. Token tidak ditemukan di `ps`, log,
  config, maupun `jobs.jsonl`.
- AC11 (R25): Telegram tiruan mati 2 menit lalu hidup: semua pesan tiba, tidak ada yang ganda.
- AC12 (R26): dengan jam uji 21:00, satu ringkasan per hari, dan angkanya sama dengan hitungan `jq` atas `jobs.jsonl`.
- AC13 (R28 sampai R31): di worker tiruan, paket npm yang lebih tua disamakan; paket brew yang lebih baru hanya
  memunculkan peringatan dan exit 0; `files sync` menghasilkan sha sama, mode 600, dan cadangan; `path` di luar
  folder rumah = exit 2; sinkron otomatis tidak jalan selama worker terkunci.
- AC14 (R32, R33): fixture tiap sumber menghasilkan kartu dengan keadaan yang diharapkan di §7; satu sumber yang
  rusak tidak menghilangkan sumber lain; berkas DB fixture tidak berubah (sha256 sebelum dan sesudah sama).
- AC15 (keamanan): judul berisi `<script>` dan `"; rm -rf ~` tampil sebagai teks di web dan tidak dijalankan saat
  kartunya diklik di app.
- AC16 (R35): halaman terbuka dari HP lewat Tailscale (200), tidak terjangkau dari LAN tanpa Tailscale, dan layanan
  lain yang sudah disajikan Tailscale di host tetap 200 sebelum dan sesudah.
- AC17 (R36): angka panel sama dengan kueri sqlite manual untuk hari yang sama; tanpa berkas 9router panel tidak
  tampil; kolom yang berganti nama membuat panel "tidak tersedia" sementara papan tetap jalan.
- AC18 (R34, R35): tab Papan dan halaman web bisa dipakai dengan keyboard saja, berlabel VoiceOver, kontras teks
  minimal 4,5:1, lulus di Inggris dan Indonesia, terang dan gelap, serta punya keadaan kosong, memuat, dan galat.
- AC19: satu siklus `watch` di host pemilik selesai dalam 10 detik (`[UKUR]` bagian terberat sekarang: transkrip
  1,8 detik, 9router 1,4 detik, chat Hermes 0,9 detik); semua tes CLI lulus; `check-private.sh` exit 0.

## 12. Terbuka
| ID | Hal | Pemutus |
|---|---|---|
| T-2 | Keadaan menunggu di Orca, chat Hermes, dan Claude Code diamati dengan agen yang sengaja dibuat bertanya | maintainer (uji, T14) |
| T-3 | Membaca Keychain dari LaunchAgent tanpa dialog. Sudah lulus dari proses latar biasa, belum dari LaunchAgent | maintainer (uji) |
| T-4 | `prompt_tokens` 9router sudah termasuk `cached_tokens` atau belum | maintainer (uji) |
| T-5 | Perintah "buka kartu" untuk Kanban Hermes, Claude Code, omp, Codex, OpenCode, dan Antigravity | maintainer (uji) |
| T-6 | Daftar berkas config agen untuk worker pemilik. `[UKUR]` dari empat berkas calon, tiga berbeda isi dan satu tidak ada di worker; sebagian sengaja | pemilik, saat integrasi |
| T-7 | Tata letak tab Papan, halaman web, dan format pesan Telegram | desainer (DBD) |
| T-11 | Adaptor Codex dan Antigravity hanya bisa diuji terhadap sesi lama: `[UKUR]` tidak ada sesi Codex CLI baru dalam 30 hari di dua folder yang ditemukan, dan percakapan Antigravity terakhir 23-09. Perlu satu sesi baru dari masing-masing untuk memastikan bentuknya belum berubah | maintainer (uji, T14), pemilik menjalankan sesinya |

## 13. Tugas dan perkiraan (penyusun, belum dikunci)
| ID | Tugas | Modul | Bergantung | Jam |
|---|---|---|---|---|
| T10 | Revisi enam dokumen ke v1.0 dan brief desain | semua | spec disetujui | 3 |
| T11 | Label, `claim`/`release`, `running.json` di worker, tes | `job-report` | T10 | 5 |
| T12 | Versi alat, versi CLI agen, `files`, cek `doctor`, tes worker tiruan | `parity` | T11 | 7 |
| T13 | `watch`, Telegram (`set`, `link`, `test`), aturan notifikasi, ringkasan harian, tes Telegram tiruan | `notify` | T11 | 9 |
| T14 | `board --json`, sembilan adaptor, fixture | `board` | T11 | 13 |
| T15 | `usage --json` dan tes | `usage` | T10 | 2 |
| T16 | Halaman web, server di `watch`, cek `doctor` | `web` | T13, T14, T15 | 5 |
| T17 | App: label, log langsung, aturan notifikasi, mode worker | `job-report`, `notify` | T11 | 6 |
| T18 | App: tab Papan, panel pemakaian, Pengaturan baru, dua bahasa | `board`, `usage` | T14, T15, desain | 12 |
| T19 | Perbaikan setelah review desainer | semua | T16 sampai T18 | 4 |
| T20 | Integrasi di mesin pemilik: pengawas CI, label di pembungkus, bot Telegram, `tailscale serve`, config, runbook dan jalan mundur | semua | T11 sampai T19 | 4 |
| T21 | Rilis v1.0: README, INSTALL-AGENT, tag, dmg, pasang di kedua Mac | semua | T20 | 4 |

Jumlah ±74 jam kerja maintainer, di luar waktu desainer. Pembanding: v0.1 diperkirakan ±35 jam dan selesai dalam
3 hari kalender.

## 14a. Keputusan 29-11 (lima pertanyaan ringkasan)
Pemilik menjawab "ikut saran semua" untuk lima butir di bawah. Perubahan yang timbul dari jawaban itu ditulis di sini,
bukan diselipkan ke usul yang sudah disetujui.
- K9a Lingkup: penuh. Tiap modul dipasang di kedua Mac begitu lulus tesnya; rilis publik v1.0 di akhir. Urutan
  bangun §4 berlaku.
- K9b Pola privat repo: "Kanban" dan path bawaan Hermes Agent boleh masuk repo (`~/.hermes/kanban.db`,
  `~/.hermes/profiles/<nama>/state.db`). Folder kerja tim di luar Hermes Agent tetap
  diblok. Berkas daftar pola diubah pada T14. T-8 dan T-9 **selesai**.
- K9c Profil tersembunyi: `board.exclude` diisi profil pribadi pemilik. Nama profilnya tidak ditulis di repo publik;
  nilainya dipasang saat integrasi (T20). T-9 **selesai**.
- K9d Pertanyaan chat tanpa tombol: tidak masuk v1.0 (T-1 **selesai**). Kanban dan pertanyaan bertombol tetap sumber
  "Perlu keputusanmu".
- K9e 15 usulan penyusun diterima (`[USUL]` U1 sampai U15). Kalau salah satu terasa mengganggu saat dipakai, ubah
  lewat tugas perbaikan, bukan diam-diam.
- T-10 **selesai**: Kilocode, CodeBuddy, Command Code, dan harness yang tidak terpasang tidak masuk v1.0.
- Masih terbuka: T-2, T-3, T-4, T-5, T-6, T-7, T-11 (semuanya pekerjaan uji atau isian saat integrasi, bukan
  keputusan pemilik kecuali T-6).

## 14. Tidak masuk v1.0
Menjawab atau menjalankan sesuatu dari papan maupun Telegram; laporan mingguan; angka "waktu dihemat"; notifikasi
macOS di worker; log job di web atau Telegram; alat MCP untuk papan dan pemakaian; login di halaman web selain
Tailscale; antrean job; memecah satu job ke beberapa mesin; sesi agen interaktif di worker; upgrade host otomatis; adaptor papan untuk harness di luar §7 (Kilocode,
Command Code, CodeBuddy, dan harness yang tidak terpasang di mesin pemilik seperti Cursor, Gemini CLI, Copilot CLI).
