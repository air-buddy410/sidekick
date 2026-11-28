# PRD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer
- Versi 0.1 · 2026-11-27 · Status: **draft**, belum disetujui pemilik sebagai paket
- Disusun bersama agen LLM (Claude Opus 5.5); keputusan tetap dari pemilik.

## 1. Masalah
Satu Mac (host) memikul semua layanan 24 jam dan semua kerja berat, sementara Mac kedua di meja yang sama sering
menganggur. Skrip pengalihan kerja sudah ada dan jalan (kirim job, saklar worker, samakan alat), tapi statusnya tidak terlihat: pemilik harus bertanya ke bot untuk tahu apakah Mac kedua
menyala, lewat kabel atau WiFi, SSD tersambung, atau ada job yang sedang jalan.

Kata pemilik: "aku ingin ada UI yang bisa kelihatan dan ada status nya, jadi tau tanpa bertanya ke kamu".

Tujuan app menurut pemilik (27-11): "apps ini diciptakan untuk beban kerja macmini bisa terbagi dan tidak kerja
sendirian".

## 2. Pengguna
- **Pemilik dua Mac**: melihat status sekilas, menekan "keluar/balik" saat membawa laptop.
- **Agen/bot di host**: mengirim job lewat CLI, tidak memakai UI.
- **Pengguna GitHub**: orang lain dengan pasangan Mac serupa; memasang dari rilis, mengisi pengaturan sendiri.

## 3. Tujuan terukur
| ID | Tujuan | Ukuran |
|---|---|---|
| G1 | Status terlihat tanpa bertanya | Semua status di §4 R1–R6 tampil ≤30 dtk setelah berubah |
| G2 | Beban berat pindah dari host | Job lewat CLI jalan di worker saat on; render Hyperframes 46,7 dtk video: 20,7 dtk di worker vs 46,1 dtk di host (diukur 27-11) |
| G3 | Fallback tanpa campur tangan | Worker off/tak terjangkau → job jalan di host, 100% kasus uji |
| G4 | Bisa dipakai orang lain | Repo publik tanpa host, IP, akun, path, atau kunci milik pemilik |

## 4. Kebutuhan
| ID | Kebutuhan | Prioritas |
|---|---|---|
| R1 | Status saklar worker (on/off) dan alasan off (manual / tak terjangkau) | wajib |
| R2 | Jalur aktif ke worker: kabel Thunderbolt, LAN, atau VPN (Tailscale) | wajib |
| R3 | Status SSD bersama di worker (mount SMB) | wajib |
| R4 | Status port yang diteruskan ke worker (mis. proxy model 127.0.0.1:20128) | wajib |
| R5 | Beban CPU, RAM bebas, disk sisa worker | wajib |
| R6 | Daftar job berjalan: perintah, folder, lama jalan, mesin | wajib |
| R7 | Tombol: worker keluar / balik, sambung ulang SSD, mulai ulang tunnel | wajib |
| R8 | Riwayat job (≥ 200 terakhir): mulai, selesai, durasi, kode keluar, mesin, fallback ya/tidak | wajib |
| R9 | Notifikasi macOS: worker putus, SSD putus, tunnel mati, job gagal, job selesai > 60 dtk | wajib |
| R10 | Selisih alat host vs worker (brew/cask/npm -g/uv tool) + tombol "samakan" | wajib |
| R11 | CLI `sidekick run <perintah>` setara `kerja-di-macbook` (sinkron → jalan → tarik hasil → bersihkan) | wajib |
| R12 | Penjaga data: folder di luar akar yang diizinkan (SSD) ditolak, exit 3 | wajib |
| R13 | Pengaturan: host worker, alias kabel/LAN/VPN, akar data, port diteruskan, daftar kecuali alat | wajib |
| R14 | Cari ulang IP kabel Thunderbolt (link-local berubah tiap colok/restart) | sebaiknya |
| R15 | Mode worker: app yang sama di Mac kedua menampilkan status lokal + job yang diterima | sebaiknya |
| R16 | Ikon menu bar merah bila R3/R4 gagal; angka = jumlah job | wajib |
| R17 | Banyak worker: daftar worker (nama, jenis Mac, tag); R1–R7, R10, R14 berlaku per worker | wajib |
| R18 | Pilih worker: `--on <nama>` > tag cocok (`--tag`) > worker on & menganggur dengan beban terendah; semua off/sibuk → host | wajib |
| R19 | Satu job berat per worker sekaligus (kunci per worker di host) | wajib |

## 5. Lingkup
- **Masuk:** satu host + satu atau lebih worker (dirancang & diuji sampai 3), macOS 14+, Apple silicon; job sekali
  jalan yang aman diulang.
- **Di luar lingkup v1:** lebih dari satu host, antrean/penjadwal (semua worker sibuk/off → job jalan di host), pembagian 50:50, pemindahan job yang sedang
  jalan, Linux/Windows, menjalankan layanan 24 jam di worker, App Store.

## 6. Kriteria penerimaan
- AC1 (R1–R6, R16): mematikan Wi-Fi worker → ikon berubah ≤30 dtk; menyalakan lagi → pulih ≤60 dtk.
- AC2 (R11, G3): saklar off → `sidekick run hostname` mencetak nama host; on → nama worker.
- AC3 (R12): `sidekick run` dari `/tmp` → exit 3, tidak ada berkas terkirim.
- AC4 (R8): 3 job (sukses, gagal, fallback) muncul di riwayat dengan kode keluar benar.
- AC5 (R9): cabut kabel TB + matikan Wi-Fi worker → satu notifikasi, bukan berulang tiap 30 dtk.
- AC6 (G4): `tools/check-private.sh` exit 0: pohon kerja + seluruh riwayat (`git log -p --all`) bersih dari pola data
  rumah. Polanya dibaca dari berkas DI LUAR repo (`~/.config/sidekick-dev/private-patterns`, satu ERE per baris),
  karena daftar pola itu sendiri data rumah.
- AC7 (R17–R19): dua worker (MacBook + worker uji `localhost`) → dua job bersamaan jatuh ke worker berbeda, job
  ketiga jalan di host; `--on` dan `--tag` dihormati.

## 7. Keputusan pemilik (kutipan)
- Nama: Sidekick, proyek pribadi pemilik (27-11).
- "aku mau apps ini jadi apps yang jadi, dan aku bisa share di github".
- Pembagian beban: kerja berat ke worker selama on, host cadangan — "aku ikut saran mu … tapi nanti jika macbook
  mati bisa kembali ke stelan macmini saja".
- Data kerja di SSD: "data\" yang di oper ke macbook tetap ikuti aturan di mac mini, seperti file nya harus di simpan di ssd external".
- Model lewat host: semua panggilan model dari worker lewat proxy model lokal di host (port diteruskan, R4).
- Alat 1:1: "buat dong 1:1 tools kita di macbook dan mac mini".
- Desain dikerjakan desainer terpisah, bukan oleh penyusun kode.

## 8. Keputusan Q1–Q5 (dijawab pemilik 2026-11-27)
- Q1 Distribusi: "rilis tanpa tanda tangan" → ad-hoc signed, tanpa notarisasi; README menjelaskan "Open Anyway".
- Q2 Lisensi: "gas lisensi MIT".
- Q3 Repo: akun GitHub `air-buddy410` ("benar di repo itu").
- Q4 Bahasa UI: "ya inggris dan indonesia".
- Q5 Multi-worker: "untuk case kita memang 1 host tapi ini kan mau aku share free di github, adakan fitur multi
  workernya" → v1 = 1 host + banyak worker (R17–R19).

## 9. Pertanyaan terbuka
- Q6 (dibuka 27-11, pemilik): "apps ini bisa di install dengan LLM lain? misal user lain mau pasang ini lewat claude bisa?
  atau ada server MCP biar bisa LLM lain juga setup langsung". Usulan maintainer: (a) `INSTALL-AGENT.md` + `sidekick doctor`
  supaya agen apa pun (Claude Code, Codex, Gemini CLI) bisa memasang dan memeriksa; langkah bersandi tetap diketik
  pengguna; (b) `sidekick mcp` (server MCP stdio: status, check, switch, run, tools) supaya LLM bisa memakai worker.
  **Keputusan pemilik 27-11: dua-duanya masuk v1** (+±5 jam).
- Tidak ada yang menahan T2. Persetujuan enam dokumen sebagai paket: menunggu pemilik.
- Desain v1 ditolak ("masih AI-SLOP bangetc"). v2: "aku suka logo A"; "warna aku suka tapi kurang dikit aja, coba
  biar bisa keliatan macbook dan macmini nya tersambung" → v3 oleh desainer.
