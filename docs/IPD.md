# IPD — Sidekick

- Pemilik: pemilik proyek · Penyusun & pelaksana: maintainer · Desain: desainer · Versi 1.2 · 2026-11-30 · Status: draft 1.2; lingkup v1.0 disetujui pemilik (K9); v1.1: T22–T24 dan T26 selesai, T25 sebagian, T27–T30 belum; v1.2: dirilis 01-12 (v1.2.0)
- Disusun bersama agen LLM (Claude Fable 5.2).
- Gerbang: T2–T9 selesai dan terkirim di v0.1.x. v1.0: T10 (revisi dokumen dan brief desain) jalan lebih dulu; T14
  mendapat cek pola privat yang sudah disetujui K9b; T16 dan T18 menunggu arah desainer untuk Papan dan halaman web.
- Hash commit di tabel (mis. `e7c04cc`) menunjuk riwayat internal sebelum T7a; repo ini mulai dari satu commit akar.

## Tahap & tugas
| ID | Tugas | Kebutuhan | Bergantung | Pemilik | Status | Uji / bukti |
|---|---|---|---|---|---|---|
| T0 | Prototipe status menu bar (SwiftBar) host + worker | R1–R7, R16 | — | maintainer | **selesai 27-11** | prototipe SwiftBar jalan; temuan nyata: tunnel mati terdeteksi & diperbaiki |
| T1 | Enam dokumen draft | semua | — | maintainer | **selesai 27-11** (draft) | berkas ini |
| T2 | CLI `sidekick` generik dari 3 skrip lama pemilik, config.json, jobs.jsonl, multi-worker (pilih, kunci, saklar per worker) | R11–R14, R17–R19, BSD | T1 disetujui ("Gas T2", pemilik 27-11) | maintainer | **selesai 27-11** | `cli/tests/cli.sh` 27/27 lulus (AC2, AC3, AC4, AC7, worker palsu); nyata ke MacBook: render Hyperframes 46,7 dtk video 16,8 dtk, saklar off→host, find-cable, tools |
| T3 | Pembungkus kompatibel (skrip lama → `sidekick run`) | BSD §5 | T2 | maintainer | **selesai 27-11** ("gas", pemilik) | 3 skrip lama jadi pembungkus; saklar off→host, on→MacBook, proxy model lewat job "ok", /tmp ditolak rc 3; cadangan skrip lama disimpan di luar repo |
| T4 | Brief & desain UI | DBD §3–6 | T1 | **desainer** | dikirim 27-11 | DBD terisi + mockup S1–S7 |
| T5 | App SwiftUI: menu bar + jendela 4 bagian, poller, notifikasi | R1–R10, R15–R17 | T2, T4 | maintainer | **selesai 27-11** (e7c04cc, lulus review desainer v3d; tes CLI 40/40 ×3 di bawah beban, bf29e88) | AC1, AC5; contrast-check |
| T6 | S5 Alat, S6 Pengaturan, S7 Penyiapan pertama + SMAppService | R10, R13, R14, R17 | T5 | maintainer | **selesai 28-11** (review desainer: catatan kecil radio Peran S7, diperbaiki di T7a) | S7 dari SIDEKICK_HOME kosong sampai `doctor` exit 0 (MacBook nyata); tes CLI 47/47; 32 tangkapan (di luar repo) |
| T7a | Repo `air-buddy410/sidekick` PRIVAT siap publik: docs tanpa data rumah, riwayat baru (satu commit akar, author noreply), README EN/ID, LICENSE MIT, contoh `~/.ssh/config`, CI build GitHub-hosted, radio Peran S7 ≥3:1 | G4 | T5 | maintainer | **selesai 28-11** (privat) | AC6 `tools/check-private.sh` exit 0 (33 pola, pohon + riwayat main); tes CLI 47/47; `app/build.sh` + selftest lulus lokal; CI hijau https://github.com/air-buddy410/sidekick/actions/runs/46108703061 (run pertama di `macos-26` gagal: compiler Xcode 26.6 crash, pindah ke `xcode-27`); radio Peran S7 1,24:1 → segmented 5,31:1 / 3,36:1 |
| T7b | Buka repo ke publik + branch protection yang menuntut CI | G4 | T7a | maintainer | **selesai 28-11** (pemilik: "Begitu T7 lulus audit bersih; rilis v0.1 tetap tunggu logo") | `gh repo view` visibility=PUBLIC; check-private.sh ulang exit 0 |
| T8 | Logo final v4 dari desainer dipasang, lalu rilis v0.1: zip/DMG ad-hoc signed, tanpa notarisasi (Q1) | — | T7a, logo v4 | maintainer | **selesai 29-11**: logo final + glyph v4 terpasang (PR #1); `tools/release.sh` → zip + dmg + SHA256SUMS; zip dan dmg diekstrak/dipasang ulang: codesign valid, selftest ok, tanpa data rumah; Gatekeeper menolak salinan berkarantina (sesuai Q1, cara buka di README) | unduh di Mac lain, buka, penyiapan selesai |
| T6b | (**selesai 27-11**, 49b3c9b: doctor 10/10, MCP 5 tool dipanggil `claude -p`) Pasang & pakai lewat agen LLM: `INSTALL-AGENT.md` (langkah untuk Claude Code/Codex/Gemini CLI; sandi & sudo tetap diketik pengguna), `sidekick doctor [--json]` (cek semua prasyarat + perintah perbaikan), `sidekick mcp` (server MCP stdio: status, check, switch, run, tools; `run` wajib folder di dataRoot) | PRD Q6 | T2 | maintainer | selesai 27-11 (tes 40/40; `claude -p` memanggil status) | agen bersih memasang dari README sampai `doctor` lulus; MCP Inspector/Claude Code memanggil 5 tool; tes MCP di `cli/tests/` |
| T9 | Ganti SwiftBar di Mac mini & MacBook dengan Sidekick | — | T7a (build lokal; pasang ulang sesudah T8) | maintainer | **selesai 29-11**: app v0.1.0 dari rilis terpasang di kedua Mac, buka saat login ON di keduanya; SwiftBar dihentikan dan dikeluarkan dari Login Items (app + plugin tidak dihapus = jalan mundur); saklar off→`off manual`, on→`on cable`; job uji dari CLI bundel jalan di worker dan masuk riwayat | SwiftBar dilepas; status sama |

## Pengujian
- CLI: skrip bash `tests/cli.sh` dengan worker palsu (`SIDEKICK_FAKE_WORKER=localhost`) + satu uji nyata ke MacBook.
- Multi-worker (AC7): MacBook nyata + Mac mini sebagai worker uji lewat `ssh localhost` = 2 worker; worker ketiga
  hanya diuji palsu sampai ada Mac ketiga.
- App: `app/build.sh` + selftest (`Sidekick.app/Contents/MacOS/Sidekick --selftest`); uji manual per AC di PRD §6 dengan
  tangkapan layar mode demo (data palsu). CI: `.github/workflows/build.yml` (runner GitHub-hosted macOS).
- Data rumah (AC6): `tools/check-private.sh` sebelum setiap push.
- Bukti acuan yang sudah ada (27-11): render Hyperframes reels 46,7 dtk → worker 20,7 dtk vs host 46,1 dtk,
  hasil 1080×1920 30 fps 1400 frame (log uji di luar repo).

## Rilis & jalan mundur
- Rilis = tag git + artefak GitHub Release. Jalan mundur: pasang ulang rilis sebelumnya; config skema lama
  dipulihkan dari `config.json.bak-v<n>`.
- Di mesin pemilik: SwiftBar + skrip lama tetap ada sampai T9 lulus; T9 dibatalkan dengan menyalakan SwiftBar lagi.

## Perkiraan (penyusun, belum dikunci)
T2 ±9 jam (multi-worker +5) · T3 ±1 · T5 ±15 (multi-worker +5) · T6 ±4 · T7 ±3 · T8 ±2 · T9 ±1 →
±35 jam kerja maintainer, di luar waktu desainer.

## Pertanyaan terbuka
Q1–Q4 terjawab (PRD §8). Sisa gerbang: persetujuan enam dokumen oleh pemilik sebagai paket.

## v1.0 (29-11): tugas T10–T21
Spesifikasi, kriteria penerimaan, dan keputusan: `docs/SPEC-v1.md` (disetujui pemilik 29-11, dihapus setelah enam
dokumen ini menggantikannya).

| ID | Tugas | Kebutuhan | Bergantung | Pemilik | Status | Uji / bukti |
|---|---|---|---|---|---|---|
| T10 | Revisi enam dokumen ke v1.0 dan brief desain | semua v1.0 | spec disetujui | maintainer | **selesai 29-11** (dokumen ini) | enam dokumen memuat R20–R37 dan AC8–AC19 |
| T11 | Label pengirim, `claim`/`release`, `running.json` di worker, tes | R20, R21, R23 | T10 | maintainer | **selesai 29-11** (CLI): 25 cek baru di `cli/tests/cli.sh`, semua lulus; tampilan app = T17 | AC8, AC9 (bagian worker) |
| T12 | Versi alat, versi CLI agen, `files`, cek `doctor`, worker tiruan | R28–R31 | T11 | maintainer | **selesai 29-11** (R28–R30): 21 cek baru, semua lulus; `tools --json` ke MacBook nyata = angka §5.3 spec; sinkron otomatis R31 ikut `watch` (T13) | AC13 (kecuali "tidak jalan saat terkunci", di T13) |
| T13 | `watch`, Telegram (`set`, `link`, `test`), aturan notifikasi, ringkasan harian | R24–R27 | T11 | maintainer | **selesai 29-11** (CLI, R24–R26, R31): 28 cek baru dengan Telegram, Keychain, dan launchd tiruan; satu siklus di config pemilik 8,0 dtk (pertama, termasuk cek kesetaraan per jam) lalu 0,5 dtk; R27 notifikasi macOS ikut T17 | AC10, AC11, AC12, AC13 sisa |
| T14 | `board --json`, sembilan adaptor, fixture; ubah daftar pola privat (K9b) | R32, R33 | T11 | maintainer | **selesai 29-11** (CLI): 16 cek baru dengan fixture karangan per sumber, semua lulus; di host pemilik 9 sumber terbaca 2,3 dtk, 5 dari 5 putaran tanpa galat; `watch` menulis `board.json` tiap 60 dtk. T-2 dan T-11 tetap terbuka (belum ada agen yang sedang bertanya, belum ada sesi Codex/Antigravity baru) | AC14, AC15 (bagian berkas; bagian web = T16, klik di app = T18); `check-private.sh` exit 0 |
| T15 | `usage --json` dan tes | R36 | T10 | maintainer | **selesai 29-11** (CLI): 5 cek baru dengan fixture karangan, semua lulus (141 total); di host pemilik 9 baris provider/model sama persis dengan kueri sqlite manual, 0,10 dtk; `watch` mengisi `usage` di `board.json`; panel = T16/T18 | AC17 |
| T16 | Halaman web, server di `watch`, cek `doctor` | R37 | T13, T14, T15, desain | maintainer | **selesai 29-11** (CLI + halaman): `cli/web/index.html` opsi B dari DBD §8, tanpa data contoh dan tanpa `?tab=`/`?layout=`; `watch` menyajikan `state/web/` di 127.0.0.1:`web.port` (ruby httpd), `doctor` mengecek halaman + `tailscale serve`; 5 cek CLI baru (200, `../` ditolak, LAN 000, berhenti bersama `watch`); uji browser 22/22 (tab pertama Keputusan, angka Macet `fail`, 2 kolom ≥ 960, overflow 0 di 320–1280 dari 224 tampilan, kontras min 4,70:1 dari 5.664 simpul, keadaan memuat/galat/tidak tersedia, AC15). Bagian Tailscale AC16 = T20 | AC16, AC18 |
| T17 | App: label, log langsung, aturan notifikasi, mode worker | R20, R22, R23, R27 | T11 | maintainer | **selesai 29-11** (app): label di S2, tabel S3, Riwayat (kolom + cari), notifikasi; log langsung 5 baris (ekor 16 kB, tiap 2 dtk hanya saat Ringkasan tampil, job luar tanpa log); notifikasi macOS = aturan `watch` (U1, U2, quiet, worker diam U11); S10 dari `running.json`; 8 assert baru di selftest, `cli.sh` 141 ok; tangkapan demo 64 PNG; AC9 dengan worker asli belum diuji | AC9, AC10 |
| T18 | App: tab Papan, panel pemakaian, Pengaturan baru, dua bahasa | R34, R35, R36 | T14, T15, T17, desain | maintainer | **selesai 29-11** (app): S8 sesudah Ringkasan dengan hitungan decide, 4 kolom (2×2 < 900, 1 < 560), Sedang kerja per mesin, Selesai 5 + tampilkan lainnya, baris sumber gagal, panel Pemakaian + baris Sumber, laporan latar mati + tombol pasang; `board.json` dari `watch`, tanpa `watch` `board --json` hanya selama tab terlihat; `open` dijalankan tanpa shell; keyboard Tab/↑/↓/Return; selftest + `tools/capture-board.sh`. Pengaturan: bagian Telegram (token lewat stdin ke `telegram set`, tidak pernah dibaca balik; Sambungkan chat; Kirim uji; jam ringkasan; bahasa pesan) dan Papan dan halaman web (`web.port` + perintah `tailscale serve`, `board.exclude`); CLI menolak `summaryTime`/`lang` yang salah | AC18 |
| T19 | Perbaikan setelah review desainer | semua | T16–T18 | maintainer | belum | review desainer lulus |
| T20 | Integrasi di mesin pemilik: pengawas CI, label di pembungkus, bot Telegram, `tailscale serve`, config, `board.exclude`, runbook dan jalan mundur | semua | T11–T19 | maintainer | belum | satu job CI dan satu `run` nyata tampil di papan, web, dan Telegram |
| T21 | Rilis v1.0: README, INSTALL-AGENT, tag, dmg, pasang di kedua Mac | semua | T20 | maintainer | **selesai 30-11**: tag v1.0.0, rilis GitHub (dmg, zip, SHA256SUMS), app 1.0.0 di host dan worker | AC19 |

### Pengujian v1.0
- Fixture baru di `cli/tests/fixtures/`: `kanban.db` kecil, transkrip JSONL karangan untuk Claude Code, omp, Codex,
  `opencode.db` kecil, dan DB percakapan Antigravity. Tidak ada data sungguhan di repo.
- Telegram diuji ke endpoint tiruan lokal (`serve` bawaan), bukan bot sungguhan.
- Worker tiruan = `SIDEKICK_FAKE_WORKER` yang sudah ada, ditambah paket versi berbeda untuk R28.
- `tools/check-private.sh` wajib exit 0 sebelum setiap push.
- Target waktu: satu siklus `watch` ≤10 detik (AC19).

### Rilis dan jalan mundur v1.0
- Tiap modul: commit lokal, pasang di kedua Mac begitus tesnya lulus (K9a); rilis publik v1.0 sekali di akhir.
- Jalan mundur per modul: pasang ulang app rilis sebelumnya (CLI ikut di dalam bundle), `launchctl bootout` untuk
  `watch`, dan `config.json.bak-v1` kalau schema config berubah.
- Urutan pasang: T14 sebelum T16 (papan butuh adaptor), T17 setelah T13 (app butuh `board.json`).
- CLI yang terpasang di mesin pemilik adalah symlink ke berkas kerja di checkout utama; sebelum modul pertama digabung,
  symlink dipindah ke CLI di dalam app terpasang (butir ini masuk T11).

### Perkiraan v1.0
T10 3 · T11 5 · T12 7 · T13 9 · T14 13 · T15 2 · T16 5 · T17 6 · T18 12 · T19 4 · T20 4 · T21 4 = **±74 jam**
kerja maintainer, di luar waktu desainer.

## v1.1 (30-11): tugas T22–T30 (`clean`)
Kebutuhan R38–R48 dan AC20–AC27: PRD §17, §19. Gerbang: T23 ke atas menunggu tinjauan pemilik atas T22. Butir terbuka
PRD Q7–Q13 punya bawaan aman, jadi tidak menahan T23–T26 kalau pemilik mengizinkan mulai dengan bawaan itu; Q15
menahan T25 dan T30; D-1 sampai D-8 (DBD §10) menahan T28.

| ID | Tugas | Kebutuhan | Bergantung | Pemilik | Status | Uji / bukti |
|---|---|---|---|---|---|---|
| T22 | Revisi enam dokumen ke v1.1 | semua v1.1 | K10–K14 | maintainer | **selesai 30-11**: disetujui lewat ringkasan (K15 "aku ikut saran") | enam dokumen memuat R38–R48 dan AC20–AC27 |
| T23 | Tiruan `mo` di tes; `clean check` dan `--json`; `state/clean/`; kunci `clean.*` dan validasinya | R38, R40 | T22 ditinjau | maintainer | **selesai 30-11** (581334f): tiruan `mo`, `clean check [--json]`, `state/clean/`, validasi `clean.*` | AC20 |
| T24 | Blok daftar lindung, cek daftar dry-run, saringan git-ignore, `clean run` (claim/release, batas waktu, prioritas latar), kode keluar | R39–R41, R43, R48 | T23; Q9, Q10 | maintainer | **selesai 30-11** (581334f): blok daftar lindung + salin bawaan Mole, saringan git-ignore, cek daftar & Items, claim/release, timeout + `taskpolicy -b`, kode 0/1/4 | AC21, AC22, AC27 |
| T25 | Mole di `doctor` dan `tools`: cara mencari `mo`, baris `doctor` | R45, R46 | T23; Q15, T-13 | maintainer | **selesai sebagian 30-11**: baris `doctor` mole host & worker (`mo` dicari juga di /usr/local/bin, T-13). Mole TETAP di `tools.exclude`: K15 memakai Mole skrip di worker, jadi `tools sync` tidak boleh memasang versi Homebrew | AC25 |
| T26 | `watch_clean`: ambang, `minHours`, arti diam, Telegram, permintaan dari app | R42, R43 | T24; Q8, Q11, Q12, T-17 | maintainer | **selesai 30-11** (581334f): `watch_clean` (ambang, `minHours`, host diam = tanpa job + beban < inti, dilepas ke latar), Telegram ≥ `notifyGB`; permintaan dari app belum (ikut T28) | AC23, AC24; AC19 tetap ≤10 dtk |
| T27 | Brief ke desainer dan arah tampilan clean | R44 | T22 | **desainer** | belum | DBD §10 terisi |
| T28 | App: tampilan clean, dua bahasa, mode demo, selftest | R44 | T23, T24, T27 | maintainer | belum | AC26; review desainer |
| T29 | Purge: pembaca dry-run dengan fixture (T-12), `clean.purge`, patok versi Mole, `run --all` | R40, R47 | T24; Q7 | maintainer | belum | T-12 lulus; AC21 untuk artefak build |
| T30 | Integrasi di mesin pemilik dan rilis v1.1: Mole di worker (Q15), `mole` keluar dari `tools.exclude`, ukur T-14, satu `clean run` tangan per Mac, `clean.auto`, README dan INSTALL-AGENT, tag, dmg | semua | T23–T29; izin pemilik per langkah | maintainer | belum | G8–G10 di kedua Mac; nol REMOVED di daftar lindung menurut catatan Mole |

### Pengujian v1.1
- Tiruan `mo` = fungsi bash yang diekspor di `cli/tests/cli.sh`, pola `brew`/`npm`/`uv` (`cli/tests/cli.sh:19`–`23`).
  Isinya: `--version` membaca `~/.fi/mo-version` (tidak ada berkas = Mole tidak terpasang); `clean --dry-run` menulis
  `~/.config/mole/clean-list.txt` dari `~/.fi/mo-clean`; `clean` tanpa `--dry-run` menghapus path di daftar itu kecuali
  yang cocok dengan baris whitelist; tiap panggilan dicatat ke `~/.fi/log`.
- Temuan penyusun (terukur 30-11): fungsi yang diekspor menang di `bash -c` dan di ssh tiruan
  (`cli/tests/fake-bin/ssh:11`), tetapi TIDAK kalau `mo` dijalankan langsung oleh `timeout` atau `taskpolicy`; di
  situ Mole asli yang jalan. Jadi kode memanggil `timeout … bash -c '… mo …'` dan menurunkan prioritas dengan
  `taskpolicy -b -p $$` di dalamnya. Folder `fake-bin` saja tidak cukup: `REMOTE_ENV` menaruh `/opt/homebrew/bin` di
  depan PATH (`cli/sidekick:13`).
- Sabuk kedua: semua tes `clean` jalan dengan `HOME` tiruan (pola `sk2`, `cli/tests/cli.sh:204`), dan satu cek
  memastikan `~/.config/mole` dan `~/Library/Logs/mole` asli tidak berubah selama tes.
- Fixture dibuat di dalam skrip tes seperti T14 (`cli/tests/cli.sh:335`): satu repo git karangan berisi `.next` dan
  `node_modules` yang di-ignore serta `build` yang tidak di-ignore; cache, Trash, dan log di HOME tiruan. Folder
  `cli/tests/fixtures/` yang disebut di Pengujian v1.0 tidak ada di repo.
- Uji kontrak Mole, dijalankan tangan sebelum rilis dan tiap Mole naik versi, tidak di CI: `mo clean --dry-run` dan
  `mo purge --dry-run` di HOME tiruan dengan proyek karangan, untuk memastikan bentuk `clean-list.txt` dan arti
  whitelist (TRD §13.2 butir 2, 4, 5) belum berubah. Hanya `--dry-run`.
- Tes yang ada: 152 baris cek `t` di `cli/tests/cli.sh`. Tidak dijalankan untuk T22, karena tidak ada kode yang berubah.
- `tools/check-private.sh` wajib exit 0 sebelum setiap push.

### Rilis dan jalan mundur v1.1
- Penghapusan Mole permanen (TRD §13.2 butir 7): jalan mundur hanya mencegah pembersihan berikutnya, tidak
  mengembalikan berkas. `[USUL]` U31, urutan pasang di tiap Mac: `clean check` dulu (baca-saja) dan pemilik melihat
  daftarnya; lalu satu `clean run` tangan; baru `clean.auto` dinyalakan.
- Urutan bangun: T23–T26 (CLI) sudah memenuhi G8 dan G9 tanpa app; T28 dan T29 menyusul. Tiap modul dipasang di kedua
  Mac begitu tesnya lulus (K9a), rilis publik v1.1 sekali di akhir.
- Mematikan fitur: `clean.auto` `false` atau hapus kunci `clean`. Semua kunci opsional, schema tetap `version` 1, jadi
  tidak ada `config.json.bak-v<n>`.
- Daftar lindung: hapus blok bertanda dari `~/.config/mole/whitelist`, atau kembalikan `whitelist.sidekick-bak`.
  Kalau berkas itu tadinya tidak ada, hapus berkasnya supaya bawaan Mole berlaku lagi.
- App dan CLI: pasang ulang rilis v1.0.1. Tag v1.1.0, dmg, zip, dan SHA256SUMS seperti T21.
- Perubahan di mesin pemilik (memasang Mole lewat Homebrew di worker, mengeluarkan `mole` dari `tools.exclude`,
  menyalakan `clean.auto`) masing-masing menunggu izin pemilik di T30.

### Perkiraan v1.1 (penyusun, belum dikunci)
T22 3 · T23 4 · T24 6 · T25 2 · T26 4 · T28 7 · T29 5 · T30 4 = **±35 jam** kerja maintainer, di luar waktu desainer
(T27). Bagian CLI saja (T23–T26): ±16 jam.

## v1.2 (30-11): tugas T31–T39 (aksi papan dan login web)
Kebutuhan R49–R63 dan AC28–AC42: PRD §24, §26. Gerbang: v1.2 dibangun sesudah v1.1 selesai (T30). T32 ke atas
menunggu tinjauan pemilik atas T31. Butir terbuka PRD Q16–Q24 dan Q26 punya bawaan aman, jadi tidak menahan T33–T35
kalau pemilik mengizinkan mulai dengan bawaan itu; D-9 sampai D-19 (DBD §12) menahan T37 dan T38; TRD T-20 butuh izin
pemilik karena menyentuh akun Mac.

| ID | Tugas | Kebutuhan | Bergantung | Pemilik | Status | Uji / bukti |
|---|---|---|---|---|---|---|
| T31 | Revisi enam dokumen ke v1.2 | semua v1.2 | K16, K17 | maintainer | draft 30-11 (dokumen ini), belum ditinjau pemilik | enam dokumen memuat R49–R63 dan AC28–AC42 |
| T32 | Uji kontrak dengan tangan: `comment`, `unblock`, `archive` di papan uji Hermes (T-18, T-22); `dscl` tanpa terminal (T-19); server WEBrick dan cookie lewat `tailscale serve` (T-23); hitungan gagal macOS (T-20) | R50, R55, R60 | T31 ditinjau; izin pemilik untuk papan uji dan T-20 | maintainer | sebagian 01-12: T-18, T-19 lulus di papan uji `sk-uji`; T-20 butuh izin pemilik; T-22, T-23 lewat pakai nyata di T39 | catatan per butir di `03-Infra/Arsip/2026-11-30-sidekick-v1.2-docs/HASIL-T32.md`; papan uji dihapus |
| T33 | Tiruan `hermes` di tes; `board --json` dengan `ask`, `answered`, `actions`, `stale`, `chat`, `hermes`; alasan `triage` dan `waiting-bot`; kunci `board.staleDays` dan `board.bots` serta validasinya | R49, R52, R53, R62, R63 | T30; T31 ditinjau; Q17, Q20 | maintainer | selesai 01-12 | AC28, AC32, AC33 (`stale`), AC39, AC42; AC19 ≤10 dtk; 18 tes |
| T34 | `board answer\|resume\|close`: cek bentuk id, baca ulang DB, argv, batas waktu, kode keluar, `actions.jsonl`; baris `hermes` di `doctor` | R50, R51, R54, R58, R59, R61, R62 | T33; T-18; Q16, Q24, Q26 | maintainer | selesai 01-12 | AC29, AC30, AC31, AC33, AC38; 12 tes + T-18 (T32) |
| T35 | Server web: berkas Ruby, tiruan `dscl`, login, sesi, CSRF, batas percobaan dan pesan Telegram, `/action`, `web_serve` memilih server, kunci `web.login` dan `web.sessionMinutes`, baris `web login` di `doctor` | R55–R58, R60 | T34; T-19, T-23; Q19, Q21, Q22 | maintainer | selesai 01-12 | AC34–AC37, AC41; 18 tes web; T16 tetap lulus; T-23 (tailscale serve di HP) menyusul di T39 |
| T36 | Brief ke desainer dan arah tampilan v1.2 | R49–R57 | T31 | **desainer** | selesai 01-12 | DBD §12 terisi: D-9..D-19 dari desainer |
| T37 | Halaman web: login, Keluar, tombol di kartu, form Jawab, daftar kartu basi, dua bahasa, draf tidak hilang saat segar | R49–R57 | T33, T35, T36 | maintainer | selesai 01-12 (web), belum review desainer | AC40 (web): uji browser 390 px manual — login/salah/kunci 6×/403 tanpa kolom/sesi; Jawab → `ready` + komentar; Tutup + alasan → `archived`; Kartu basi; tanpa `web.login` = papan v1.0 tanpa tombol. Belum: uji otomatis browser, mockup desainer |
| T38 | App: tombol di kartu, form Jawab, daftar kartu basi, Buka di Telegram, Pengaturan (`board.bots`, `board.staleDays`, `web.login`), VoiceOver dan keyboard, mode demo, selftest | R49–R54 | T33, T34, T36; Q18 | maintainer | selesai 01-12 (app), belum review desainer | AC40 (app) di demo lewat AX: aksi VoiceOver per kartu (Jawab/Lanjut, Buka di Telegram, Tutup…), sheet Jawab (kosong ditolak, 0/2000, ⌘Return, kirim → pesan D-15), strip + Kartu basi, konfirmasi Tutup + alasan → kosong; Pengaturan `board.bots`/`board.staleDays`/`web.login`; tombol A/T/Delete; selftest. Belum: tangkapan layar (TCC rekam layar ditolak di host), Jawab nyata dari app (T39), mockup desainer |
| T39 | Integrasi di mesin pemilik dan rilis v1.2: isi `board.bots`, satu Jawab nyata, `web.login` dan uji dari HP, T-21, README dan INSTALL-AGENT, tag, dmg | semua | T32–T38; izin pemilik per langkah | maintainer | **selesai 01-12**: rilis v1.2.0, app dari rilis terpasang di host | `board.bots` 11 bot, 15/15 kartu ber-`ask` punya `chat`; Jawab dari terminal diambil bot ±1 mnt (T-22); login web dari HP + Jawab diambil bot di menit yang sama (T-23); CI hijau sesudah `cap` (tanpa `/usr/bin/timeout` di macOS <27.2) dan tiruan `sudo`; T-21 dan T-20 belum dicatat |

### Pengujian v1.2
- Tiruan `hermes` = `cli/tests/fake-bin/hermes`, pola `orca`. Tiap panggilan dicatat satu baris per unsur argv ke
  `$FAKE_ROOT/hermes.argv`, supaya AC29 bisa memastikan teks jawaban tiba sebagai satu unsur. `comment`, `unblock`,
  dan `archive` mengubah `kanban.db` fixture di HOME tiruan (`cli/tests/cli.sh:339`); `$FAKE_ROOT/hermes.rc` = kode
  keluar paksa untuk satu subperintah (AC30). Fixture ditambah kolom `payload` di `task_events` dan tabel
  `task_comments`, `task_links`.
- Temuan penyusun: `fake-bin` ada di depan PATH tes (`cli/tests/cli.sh:7`), jadi tiruan menang selama U46 hanya
  menambah folder di belakang PATH. Tes tanpa `hermes` memakai pola `mo`: `SIDEKICK_HERMES_PATHS=""` dan PATH tanpa
  `fake-bin` (`cli/tests/cli.sh:498`).
- Temuan penyusun (dibaca dari kode, belum diuji): CLI `hermes` asli menentukan letak papan dari env
  `HERMES_KANBAN_HOME`, lalu `HERMES_HOME`, baru HOME (`hermes:kanban_db.py:401`–`409`), dan sesi agen di host memasang
  `HERMES_HOME`. HOME tiruan saja tidak melindungi papan asli kalau `hermes` asli sampai terpanggil dari sesi seperti
  itu. Sabuk kedua = patokan TRD §14.3 U46: Sidekick sendiri memasang `HERMES_KANBAN_HOME` = `$HOME/.hermes`, jadi
  dengan HOME tiruan `hermes` asli pun hanya menyentuh papan fixture. Hash DB asli tidak dipakai sebagai cek, karena
  bot di host mengubahnya terus.
- Tiruan `dscl` = `cli/tests/fake-bin/dscl`: membaca sandi dari stdin, membandingkan dengan `$FAKE_ROOT/dscl-pass`,
  keluar 0 atau 10, dan mencatat argv ke `$FAKE_ROOT/dscl.argv` (AC34: sandi tidak ada di argv). Server memanggil
  `dscl` dengan jalur mutlak, jadi `fake-bin` di PATH tidak cukup: tes memasang `SIDEKICK_DSCL`.
- Sabuk kedua untuk akun: tes memakai nama akun karangan lewat `SIDEKICK_WEB_USER`. Kalau `dscl` asli sampai
  terpanggil karena salah pasang, ia mengenai akun yang tidak ada, bukan akun Mac sungguhan. Sandi uji = teks karangan.
- Server diuji dengan `/usr/bin/curl` seperti cek T16 (`cli/tests/cli.sh:455`). Header `Tailscale-User-Login`, cookie,
  dan token CSRF dikirim tangan, karena tes tidak lewat `tailscale serve`. Jam untuk sesi habis dan masa tolak
  dipalsukan dengan env, pola `SIDEKICK_CLOCK` (`cli/sidekick:1172`).
- Uji kontrak Hermes (T32), dijalankan tangan sebelum rilis dan tiap Hermes naik versi, tidak di CI: papan uji buatan
  sendiri (`hermes kanban boards create`), satu tugas diblokir, lalu `comment`, `unblock`, `archive` dengan argv BSD
  §8.5. Papan `default` tidak disentuh.
- Uji browser halaman login butuh HTTPS karena cookie `Secure`: dilakukan lewat `tailscale serve` di mesin pemilik
  (T39). Perilaku browser terhadap cookie itu di `http://127.0.0.1` belum dicek (T-23).
- Tes yang ada: 167 baris cek `t` di `cli/tests/cli.sh` pada `697628b`. Tidak dijalankan untuk T31, karena tidak ada
  kode yang berubah.
- `tools/check-private.sh` wajib exit 0 sebelum setiap push. Username bot dan nama akun Mac adalah data rumah: contoh
  di dokumen dan tes memakai `example_bot` dan `user@example.com`.

### Rilis dan jalan mundur v1.2
- Aksi tidak punya jalan mundur dari Sidekick: komentar menetap di Kanban dan `archive` tidak punya pembatal (TRD
  §14.2 butir 7). Jalan mundur di bawah hanya mencegah aksi berikutnya.
- `[USUL]` U48, urutan pasang di mesin pemilik (T39), tiap langkah menunggu izin pemilik:
  1. `hermes kanban boards export` sebagai catatan keadaan sebelum aksi pertama. Itu bukan pemulih di tempat: `boards
     import` membuat papan baru.
  2. `board --json` saja. Pemilik melihat `ask` dan daftar kartu basi; belum ada yang ditulis.
  3. Satu Jawab dari terminal untuk satu kartu pilihan pemilik, lalu lihat apakah bot mengambilnya (T-22).
  4. App. Lalu `web.login` dan uji dari HP. Kartu basi lain sesudah itu.
- Urutan bangun: T33–T34 (CLI) sudah memberi Jawab dari terminal; T35 dan T37 menambah web, T38 menambah app. Tiap
  modul dipasang di host begitu tesnya lulus (K9a), rilis publik v1.2 sekali di akhir.
- Mematikan login dan aksi web: `web.login` `false` atau hapus kuncinya, lalu `sidekick watch install`, yang memulai
  ulang `watch` (`cli/sidekick:1240`–`1241`); setelan web dibaca sekali saat `watch` mulai (`cli/sidekick:82`).
  Halaman kembali seperti v1.0. Setelan `tailscale serve` tidak berubah di arah mana pun: port dan alamatnya sama.
- Login terkunci: hapus `state/watch/login-fails`. Akun Mac tidak diubah Sidekick, jadi tidak ada yang dipulihkan.
- Semua kunci config baru opsional dan `version` tetap 1, jadi tidak ada `config.json.bak-v<n>`. `actions.jsonl`
  boleh dihapus kapan saja.
- App dan CLI: pasang ulang rilis v1.1. Tag v1.2.0, dmg, zip, dan SHA256SUMS seperti T21.

### Perkiraan v1.2 (penyusun, belum dikunci)
T31 4 · T32 3 · T33 5 · T34 6 · T35 10 · T37 8 · T38 9 · T39 4 = **±49 jam** kerja maintainer, di luar waktu
desainer (T36). Bagian CLI saja (T33–T34): ±11 jam.
