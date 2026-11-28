# AFD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 0.1 · 2026-11-27 · Status: **draft**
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
