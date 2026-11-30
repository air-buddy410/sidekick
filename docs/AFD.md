# AFD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 1.2 · 2026-11-30 · Status: draft 1.2; bagian v1.2 (§12–§14) belum ditinjau pemilik
- Disusun bersama agen LLM (Claude Fable 5.2). Desain visual: DBD.md.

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

## 9. Layar tambahan v1.1 (`clean`)
| ID | Layar | Isi | Kebutuhan |
|---|---|---|---|
| S11 | Jendela: tampilan clean | Satu kartu per mesin (host dan tiap worker): versi Mole, sisa disk dan ambang, bisa dibersihkan otomatis, hanya dilapor, pembersihan terakhir; tombol Periksa dan Bersihkan | R38, R39, R44 |

Letak S11 (tab sendiri atau bagian di Alat) TERBUKA, DBD §10. S5 Alat menampilkan Mole seperti alat lain (R46). S4
Riwayat menampilkan job `sidekick: clean` tanpa perubahan layar. Halaman web (S9) tidak berubah.

## 10. Alur tambahan v1.1
**A9 Periksa.** S11 → Periksa, atau `sidekick clean check [mesin]` → mesin sibuk: lewati dan tampilkan hasil terakhir →
`mo clean --dry-run` di mesin itu → hasil dibagi dua golongan (R40) → ditulis ke `state/clean/<mesin>.json` → kartu
diperbarui. Tidak ada yang dihapus. Untuk host, app menitipkan permintaan ke `watch` (TRD §13.3 U27).

**A10 Bersihkan dengan tangan.** S11 → Bersihkan → lembar konfirmasi menyebut mesin dan ukuran golongan otomatis →
`sidekick clean run <mesin>` → worker: `claim` (terkunci: berhenti, pesan sibuk) → tulis blok daftar lindung →
dry-run → saringan git-ignore → `mo clean` → `release` → sisa disk diukur ulang → kartu dan riwayat diperbarui. Untuk host,
app menitipkan permintaan ke `watch` seperti A9; dari terminal perintahnya jalan langsung.

**A11 Otomatis.** `watch` tiap siklus, per mesin: sisa disk sistem di bawah `thresholdGB` → sudah lewat `minHours`
sejak percobaan terakhir → mesin diam (worker on dan tidak terkunci; host tanpa job berjalan dan beban di bawah batas)
→ A10 tanpa konfirmasi, di latar, berlabel `sidekick: clean`. Telegram hanya bila gagal atau membebaskan ≥ `notifyGB`.
Satu syarat tidak terpenuhi: tidak terjadi apa-apa, dicoba lagi siklus berikut. `clean.auto` mati: A11 tidak jalan.

**A12 Sudah bersih, masih di bawah ambang.** Satu pesan Telegram dan satu notifikasi macOS: sisa disk, berapa yang
dibebaskan, dan ukuran golongan lapor. Tidak diulang selama keadaannya sama (kunci `<mesin>:disk` di
`state/watch/problems`). Pesan yang sama dipakai kalau pembersihan tertahan lebih dari `minHours` karena mesin tidak
pernah diam (PRD Q11).

**A13 Mole tidak ketemu.** `clean check` → `mo` tidak ada → exit 1 → kartu menampilkan Mole belum terpasang. Worker:
tombol pasang menjalankan `sidekick tools sync <worker>`. Host: baris perbaikan `brew install mole` untuk disalin
(Sidekick tidak mengubah host, TRD §10 butir 5). `doctor` FAIL sampai terpasang.

**A14 Hapus golongan lapor dengan tangan (R47, usulan).** `sidekick clean run --all <mesin>` → daftar path dan ukuran
→ pengguna mengetik nama mesin → blok daftar lindung ditulis tanpa pola golongan lapor → `mo purge --yes`. Hanya di
CLI; tidak ada tombol di app sampai PRD Q7 dijawab.

## 11. Kondisi tambahan v1.1
| Kondisi | Tampilan | Pemulihan |
|---|---|---|
| Belum pernah diperiksa (kosong) | Kartu berisi sisa disk dari status dan teks *Belum diperiksa* | tombol Periksa |
| Sedang memeriksa atau membersihkan (memuat) | Indikator kerja di kartu itu saja; tombol kartu itu mati; kartu lain tetap bisa dipakai | otomatis |
| Tidak ada yang bisa dibersihkan | *Tidak ada yang perlu dibersihkan* dan jam periksa | (tidak perlu) |
| Mole belum terpasang | *Mole belum terpasang* dan tombol pasang (worker) atau baris perbaikan (host) | A13 |
| Mesin sibuk | *Sedang menjalankan job, dicoba lagi saat diam*; hasil periksa terakhir tetap tampil | otomatis |
| Worker off atau tak terjangkau | Kartu redup, alasan dan jam seperti S3 | tombol Worker balik |
| Pembersihan gagal atau kena batas waktu (galat) | Baris galat di kartu dengan kode keluar; riwayat merah; Telegram sekali | Bersihkan lagi; otomatis mencoba lagi sesudah `minHours` |
| Pindai tidak tuntas (dry-run keluar 1) | Angka ditandai *sebagian*, dengan jam | Periksa lagi saat mesin lebih longgar |
| Daftar lindung tidak bisa ditulis | Galat *daftar lindung tidak tertulis, tidak ada yang dihapus* | pengguna memperbaiki izin `~/.config/mole` |
| Hasil periksa lebih tua dari 24 jam | Tanggal dan jam periksa ditampilkan | Periksa |
| Sudah dibersihkan, masih di bawah ambang | Peringatan sisa disk dan ukuran golongan lapor | A14, atau pengguna menghapus sendiri |
| `watch` tidak jalan | Kartu tetap menampilkan hasil terakhir dan teks *pembersihan otomatis mati* | tombol pasang `watch` (S8) |

## 12. Layar tambahan v1.2 (aksi papan dan login web)
| ID | Layar | Isi | Kebutuhan |
|---|---|---|---|
| S12 | Form Jawab (app dan web) | Agen, judul, pertanyaan bot utuh (`ask`), kolom jawaban, Kirim, Batal, Buka di Telegram | R49–R52 |
| S13 | Daftar kartu basi (app dan web) | Kartu Hermes Kanban yang diblokir lebih lama dari `board.staleDays`, tertua dulu: umur, pertanyaan, Jawab atau Lanjut, Tutup | R53, R54 |
| S14 | Halaman login web | Nama akun Mac host, sandi, Masuk; pesan salah, terkunci, ditolak | R55–R57 |

S8 dan S9 berubah: kartu yang punya `actions` mendapat tombol; S9 menambah Keluar dan nama akun yang sedang masuk.
Bentuk dan letak S12–S14 TERBUKA (DBD §12). Empat kolom, urutannya, dan kartu sumber lain tidak berubah. A6 tetap
berlaku untuk kartu tanpa `actions`; kalimat terakhirnya (tidak ada tombol yang menjawab) tidak berlaku lagi untuk
kartu Hermes Kanban yang diblokir (PRD §25).

## 13. Alur tambahan v1.2
**A15 Masuk (web).** Buka halaman → `GET /session` → belum ada sesi: S14 → akun dan sandi → `POST /login` → server
mengecek berurutan: datang lewat `tailscale serve`, belum terkunci, nama akun = akun yang menjalankan Sidekick, lalu
`dscl . -authonly` → 204 dan cookie → papan dimuat. Halaman membuang sandi dari memorinya begitu dikirim.

**A16 Keluar dan sesi habis.** Keluar → `POST /logout` → S14. Sesi habis (diam selama `web.sessionMinutes`, lewat 12
jam, atau server mulai ulang) → permintaan berikut dijawab 401 → S14 dengan teks sesi habis. Jawaban yang sedang
diketik tetap ada sesudah masuk lagi; ia hanya disimpan di memori halaman.

**A17 Jawab.** Kartu → Jawab → S12 → ketik → Kirim → tombol mati, indikator berteks → `sidekick board answer` → cek
ulang bahwa tugas masih `blocked` → `hermes kanban comment` → `hermes kanban unblock` → salah satu hasil:
- `ready`: jawaban terkirim dan tugas siap diambil bot. Kartu hilang dari kolomnya pada segaran berikut.
- `todo`: jawaban tercatat, tugas menunggu tugas induknya selesai.
- Gagal sebelum komentar tertulis: tidak ada yang berubah, teks tetap di kolom, Kirim bisa diulang.
- Komentar tertulis tetapi `unblock` gagal: jawaban tercatat, blokir belum terbuka. Lanjut (A20) membukanya tanpa
  menulis komentar kedua.
- Tugas sudah berubah (dijawab atau ditutup di tempat lain): form ditutup, satu baris penjelasan, papan disegarkan.

**A18 Buka di Telegram.** Tombol di kartu atau di S12 → tautan `chat` dibuka (app: lewat sistem; web: tab baru) →
Telegram menampilkan chat bot pemilik tugas dengan nomor tugas di kolom ketik → pemilik melengkapi dan mengirim
sendiri. Sidekick tidak mengirim, tidak mencatat, dan tidak tahu apakah pesannya terkirim atau apa yang dilakukan bot.

**A19 Lihat kartu basi.** S13 → kartu `stale`, tertua dulu, dengan jumlahnya → tiap kartu diputuskan sendiri lewat
A17, A20, atau A21. Tidak ada pilih semua.

**A20 Lanjut.** Kartu Macet yang diblokir, atau kartu yang jawabannya sudah tercatat → Lanjut → `sidekick board
resume` → `hermes kanban unblock` → hasil seperti A17. Pada kartu Perlu keputusanmu yang belum dijawab, Lanjut membuka
S12 (PRD Q26).

**A21 Tutup.** Tutup → konfirmasi menyebut agen, judul, umur, dan bahwa tugas diarsipkan di Hermes tanpa tombol batal
di Sidekick → alasan (boleh kosong) → `sidekick board close` → cek tugas anak → `comment` → `archive` → kartu hilang.
Ada tugas anak yang menunggu: ditolak, tidak ada yang berubah, pesan menyebut jumlah anaknya.

**A22 Dari app.** A17–A21 tanpa login: app memanggil CLI yang sama secara langsung (PRD Q18). Mode demo menampilkan
tombol tetapi tidak menjalankan apa pun.

**A23 Bot bertanya lagi, atau belum mengambil (R63, usulan).** `watch` melihat tugas di `triage`, atau tugas `ready`
yang blokirnya dibuka lebih dari 10 menit lalu → kartu di Macet atau terlewat dengan alasan `triage` atau
`waiting-bot`. Kartu itu hanya bisa dibuka dan Buka di Telegram; aksi lain untuknya di luar v1.2. Tugas `todo` yang
menunggu induknya tidak ditampilkan: induknya sendiri tampil kalau diblokir atau sedang jalan.

## 14. Kondisi tambahan v1.2
| Kondisi | Tampilan | Pemulihan |
|---|---|---|
| Belum masuk | S14; tidak ada isi papan yang dikirim ke browser | masuk |
| Akun atau sandi salah | Satu pesan yang sama untuk keduanya; kolom sandi dikosongkan dan mendapat fokus | coba lagi |
| Terlalu banyak percobaan | Teks terkunci dan sisa waktunya; Masuk mati dengan alasan sebagai teks | menunggu; app dan CLI tetap bisa dipakai |
| Akses ditolak (bukan lewat `tailscale serve`) | Teks: halaman ini hanya bisa dipakai lewat Tailscale | buka alamat `tailscale serve` |
| Sesi habis | S14 dengan teks sesi habis; draf jawaban dipertahankan | masuk lagi |
| `web.login` mati | Halaman seperti v1.0: tanpa login, tanpa tombol aksi, tanpa `ask` | pemilik menyalakan `web.login` |
| CLI `hermes` tidak ketemu | Kartu tanpa tombol aksi dan satu baris kecil bahwa aksi mati; `doctor` FAIL | pasang Hermes Agent |
| Sedang mengirim (memuat) | Indikator berteks di kartu itu; tombolnya mati; kartu lain tetap bisa dipakai | otomatis |
| Jawaban kosong atau lebih dari 2000 karakter | Kirim mati dengan alasan sebagai teks; penghitung karakter | sunting |
| `ask` kosong | Judul tugas dan teks bahwa pertanyaannya tidak tercatat; Jawab tetap bisa | Buka di Telegram |
| Tidak ada kartu basi (kosong) | Teks tidak ada kartu basi | (tidak perlu) |
| Aksi gagal (galat) | Baris galat di kartu dengan kode keluar; draf tetap | Kirim lagi |
| Gagal sebagian | Teks: jawaban tercatat, blokir belum terbuka | Lanjut (A20) |
| Tugas sudah berubah | Form ditutup, satu baris penjelasan, papan disegarkan | (tidak perlu) |
| Tutup ditolak | Pesan dengan jumlah tugas anak yang menunggu | putuskan di Hermes, atau Buka di Telegram |
| Bot tanpa isian di `board.bots` | Tombol Buka di Telegram tidak tampil | isi `board.bots` |
| Ruby atau WEBrick tidak ada, `web.login` menyala | Halaman tidak disajikan (tidak turun ke halaman tanpa login); `doctor` FAIL | (user) pasang Ruby, atau matikan `web.login` |
| `watch` tidak jalan | Halaman web tidak terjangkau; app tetap bisa menjawab | tombol pasang `watch` (S8) |
| Papan lebih tua dari 3 menit | Aksi tetap jalan: CLI mengecek ulang ke Hermes, bukan ke `board.json` | `watch` memperbarui |
