# AFD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.0 · 2026-11-29 · Status: **draft 1.0**
- Disusun bersama agen LLM (Claude Opus 5.5). Desain visual: DBD.md.

## 1. Peran
- **Host** (Mac utama, satu): melihat semua worker, mengirim job, menyamakan alat.
- **Worker** (Mac kedua): melihat status lokal dan job yang diterima.
- **Bot/CLI**: hanya `sidekick run|switch|check|tools`; tanpa UI.
Peran dipilih sekali di layar pertama; bisa diganti di Pengaturan.

## 2. Layar
| ID | Layar | Isi | Kebutuhan |
|---|---|---|---|
| S1 | Ikon menu bar | Ikon status; merah bila SSD/tunnel gagal; angka = job berjalan | R16 |
| S2 | Menu bar terbuka | Ringkasan R1–R6, tombol R7, "Buka Sidekick" | R1–R7 |
| S3 | Jendela: Ringkasan | Kartu: Worker, Jalur, SSD, Tunnel, Beban; job berjalan | R1–R6 |
| S4 | Jendela: Riwayat | Tabel job, filter (sukses/gagal/fallback), detail log | R8 |
| S5 | Jendela: Alat | Selisih per kategori, daftar kecuali, tombol Samakan + log | R10 |
| S6 | Pengaturan | Daftar worker (tambah/hapus/urutkan, jenis Mac, tag, alias ssh), akar data, share, port, interval, notifikasi, peran | R13, R14, R17 |
| S7 | Penyiapan pertama | Peran → alias ssh (uji) → akar data → port → selesai | R13 |

Layar host menampilkan 1–N worker (dirancang sampai 3): tiap worker punya baris/kartu, saklar, dan tautan sendiri
ke host (DBD v0.3). Satu worker = keadaan utama.

## 3. Alur utama
**A1 Lihat status (host).** Login → app jalan (SMAppService) → S1 abu-abu "memeriksa" → siklus pertama ≤ 2 dtk →
hijau/merah. Klik → S2.

**A2 Bawa laptop keluar.** S2 → "Worker keluar" → `sidekick switch off` → S1 menampilkan off; job baru jalan di host.
Pulang → "Worker balik" → `sidekick switch on` → `check` → jalur terdeteksi.

**A3 Bot mengirim job.** `cd <proyek di akar data> && sidekick run <cmd>` → pilih worker (R18) → kunci worker (R19) →
sinkron → jalan → tarik →
bersihkan → baris riwayat. S1 menampilkan angka job selama jalan; notifikasi bila > 60 dtk.

**A4 Samakan alat.** S5 → tampil selisih → "Samakan" → log berjalan di panel → selisih dihitung ulang.

**A5 Penyiapan pertama.** S7 per langkah dengan tombol "Uji": ssh BatchMode ke tiap alias; akar data harus ada
dan bisa ditulis; port diuji `curl`.

## 4. Kondisi
| Kondisi | Tampilan | Pemulihan |
|---|---|---|
| Memeriksa (siklus pertama) | Ikon abu-abu, teks "Memeriksa…" | otomatis |
| Worker off manual | Ikon laptop dicoret, "Off — job jalan di host" | tombol "Worker balik" |
| Worker tak terjangkau | Sama, alasan "tak terjangkau sejak hh:mm" + notifikasi sekali | otomatis saat kembali + "Worker balik" |
| Lewat LAN/VPN, bukan kabel | Jalur oranye + "Cari ulang kabel" | R14 |
| SSD putus | Kartu SSD merah, ikon merah | "Sambung ulang SSD" |
| Tunnel mati | Kartu tunnel merah, ikon merah | "Mulai ulang tunnel" |
| Tidak ada job | "Tidak ada job" abu-abu | — |
| Job gagal | Baris merah di riwayat + notifikasi | buka log |
| Folder di luar akar data | CLI exit 3, pesan "pindahkan ke <akar>" | pengguna pindahkan |
| Semua worker sibuk/off | Job jalan di host; riwayat bertanda fallback + alasan | otomatis |
| Config belum ada | Langsung S7 | — |
| ssh ditolak (kunci) | Kartu Worker merah "ssh ditolak", tautan README bagian kunci | pengguna perbaiki kunci |

## 5. Alur data
- App → `sidekick status --json` (lokal) → JSON status (BSD.md §2) → UI.
- CLI → `jobs.jsonl` (tambah baris mulai, baris selesai) → app membaca ekor berkas tiap siklus.
- Tombol → CLI subprocess → selesai → paksa siklus status.

## 6. Layar tambahan v1.0
| ID | Layar | Isi | Kebutuhan |
|---|---|---|---|
| S8 | Jendela: Papan | Empat kolom: Perlu keputusanmu \| Sedang kerja \| Selesai hari ini \| Macet atau terlewat. Kartu: agen, harness, mesin, sedang apa, sejak kapan. Klik kartu membuka harness asalnya | R32–R35 |
| S9 | Halaman web papan | Isi S8 dalam satu halaman, ditambah keadaan worker dan panel pemakaian. Untuk HP, hanya lewat Tailscale | R36, R37 |
| S10 | Menu mode worker | Job yang sedang dijalankan worker itu: label, perintah, lama | R23 |

S3 menambah lima baris terakhir log job berjalan (R22). S8 dan S9 memakai kolom yang sama supaya pemilik tidak
belajar dua tata letak.

## 7. Alur tambahan v1.0
**A6 Lihat papan.** Menu bar atau S8 → `state/board.json` (kalau `watch` jalan) atau `sidekick board --json` (kalau
tidak) → empat kolom → klik kartu → harness asalnya terbuka. Tidak ada tombol yang menjawab atau menghentikan.

**A7 Notifikasi.** Job mulai → `watch` membaca `jobs.jsonl` → notifikasi macOS (app di host) dan pesan Telegram →
job selesai/gagal → pesan kedua. Job `quiet` (CI) hanya saat gagal. Pukul 21:00 → satu ringkasan harian.

**A8 Samakan alat.** `watch` tiap jam → ada selisih, worker hidup dan tidak terkunci → kunci worker → `tools sync`
dan `files sync` → tercatat sebagai job `sidekick: parity` → lepas kunci.

## 8. Kondisi tambahan v1.0
| Kondisi | Tampilan | Pemulihan |
|---|---|---|
| `watch` tidak jalan | Papan tetap tampil dari `board --json`; S8 menampilkan "laporan latar mati" | tombol pasang `watch` |
| Satu sumber tidak terbaca | Kolom lain tetap terisi; satu baris kecil "sumber X tidak terbaca sejak hh:mm" | otomatis saat berkasnya kembali |
| `board.json` lebih tua dari 3 menit | Halaman web menampilkan jam data terakhir | `watch` memperbarui |
| Telegram belum disetel | Papan dan notifikasi macOS tetap jalan; Pengaturan menampilkan langkah setel | `telegram set`, `telegram link` |
| 9router tidak ada | Panel pemakaian tidak tampil | (tidak perlu) |
| Worker menjalankan job | S10 menampilkan label dan lama; Buka Sidekick di worker tetap bisa | (tidak perlu) |
| Token Telegram ditolak | Pesan "token ditolak" di Pengaturan, tidak ada percobaan ulang berulang | `telegram set` lagi |
