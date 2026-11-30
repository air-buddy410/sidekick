# PRD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer
- Versi 1.2 · 2026-11-30 · Status: draft 1.2; lingkup v1.0 disetujui pemilik (K9); v1.1 disetujui lewat ringkasan (K15); bagian v1.2 (§23–§29) menunggu tinjauan pemilik
- Disusun bersama agen LLM (Claude Fable 5.2); keputusan tetap dari pemilik.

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
- **Di luar lingkup v0.1:** lebih dari satu host, antrean/penjadwal (semua worker sibuk/off → job jalan di host), pembagian 50:50, pemindahan job yang sedang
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

## 10. Tujuan tambahan v1.0 (29-11)
| ID | Tujuan | Ukuran |
|---|---|---|
| G5 | Pekerjaan worker terlihat tanpa bertanya | job berjalan menampilkan label pengirim di menu Mac ≤30 dtk setelah mulai, dan di Telegram ≤30 dtk |
| G6 | Notifikasi lengkap | setiap job mulai dan selesai/gagal menurut aturan R25; ringkasan harian sekali sehari |
| G7 | Satu papan untuk semua harness | pemilik bisa menjawab empat pertanyaan §11 tanpa bertanya ke bot: worker sedang apa dan untuk siapa, job mana yang gagal, agen mana yang menunggu keputusannya, apa yang macet |

## 11. Empat pertanyaan pemilik (dasar kriteria papan)
Kata pemilik 29-11: "biar gampang aku track apa yang kelewat dan apa saja yang butuh keputusan dan mereka sedang apa".
Papan dianggap berguna kalau empat pertanyaan ini bisa dijawab tanpa bertanya ke bot: worker sedang mengerjakan apa
dan untuk siapa; job mana yang gagal; agen mana yang menunggu keputusan; apa yang macet atau terlewat.

## 12. Kebutuhan v1.0 (lanjutan §4)
| ID | Kebutuhan | Prioritas |
|---|---|---|
| R20 | Label pengirim per job (`--label` atau env), tampil di menu, Ringkasan, Riwayat, notifikasi, papan | wajib |
| R21 | Job luar (`claim`/`release`) untuk CI, memakai kunci worker yang sama | wajib |
| R22 | Lima baris terakhir log job berjalan di Ringkasan, diperbarui ≤2 dtk | wajib |
| R23 | Job yang sedang dijalankan worker tampil di app mode worker | wajib |
| R24 | `sidekick watch` di host bekerja tanpa app terbuka | wajib |
| R25 | Telegram: job mulai, selesai, gagal, masalah worker/SSD/tunnel; job luar hanya kalau gagal | wajib |
| R26 | Ringkasan harian pukul `telegram.summaryTime` | wajib |
| R27 | Notifikasi macOS mengikuti aturan R25 | wajib |
| R28 | `sidekick tools` membandingkan versi, bukan hanya nama | wajib |
| R29 | Versi CLI agen ikut dibandingkan (`tools.versions`) | sebaiknya |
| R30 | Berkas config agen disalin host ke worker menurut daftar pilihan pengguna | wajib |
| R31 | Sinkron otomatis saat worker menganggur | sebaiknya |
| R32 | `board --json`: empat kolom, semua sumber, bentuk satu | wajib |
| R33 | Sembilan adaptor sumber untuk tujuh harness dan job Sidekick sendiri; satu sumber gagal tidak menghilangkan yang lain | wajib |
| R34 | Tab Papan di app Mac | wajib |
| R35 | Papan hanya membaca; tidak ada tombol yang menjalankan atau menjawab | wajib |
| R36 | Panel pemakaian 9router hari ini per model dan provider | wajib |
| R37 | Halaman web papan untuk HP, hanya lewat Tailscale | wajib |

Rincian, urutan bangun, dan keputusan turunannya ada di `docs/SPEC-v1.md`; berkas itu dihapus setelah enam dokumen
ini menggantikannya.

## 13. Lingkup v1.0 (menggantikan §5)
- **Masuk:** R1–R37; tujuh harness (Hermes Agent lewat Kanban dan chat, Orca, omp, Claude Code, Codex, OpenCode,
  Antigravity) ditambah job Sidekick sendiri; macOS 15+ untuk fitur v1.0.
- **Di luar:** menjawab atau menjalankan apa pun dari papan dan Telegram; laporan mingguan; angka "waktu dihemat";
  notifikasi macOS di worker; log job di web atau Telegram; alat MCP untuk papan dan pemakaian; login web selain
  Tailscale; antrean job; adaptor untuk harness di luar tujuh itu; upgrade host otomatis.

## 14. Kriteria penerimaan v1.0
AC1–AC7 tetap. AC8–AC19 ada di `docs/SPEC-v1.md` §11 (label, claim, log langsung, Telegram, ringkasan, kesetaraan
alat, papan, keamanan, web, 9router, aksesibilitas, siklus `watch`).

## 15. Keputusan v1.0 (29-11)
- K9 "ikut saran semua" atas lima pertanyaan ringkasan: lingkup penuh dengan pemasangan bertahap di kedua Mac;
  "Kanban" dan path bawaan Hermes Agent boleh masuk repo; profil pribadi disembunyikan dari papan; pertanyaan chat
  tanpa tombol tidak masuk v1.0; 15 usulan penyusun diterima.
- Daftar lengkap dan butir yang masih terbuka: `docs/SPEC-v1.md` §14a.

## 16. v1.1 (30-11): bersih-bersih disk (`clean`)
Tanda di bagian v1.1 semua dokumen: Keputusan pemilik = kata pemilik, dikutip; Temuan penyusun = hasil ukur atau baca
kode; `[USUL]` = usulan penyusun, belum disetujui; TERBUKA = belum diputuskan, bawaan aman dipakai sementara.
`mole:` di rujukan kode = `/opt/homebrew/Cellar/mole/1.75.0/libexec/`.

### 16.1 Masalah
Kata pemilik 30-11: "bisa tidak ada fitur untuk clear cache bekas build, CI atau sampah yang menumpuk sehabis build aplikasi, deploy, merge, push untuk host dan sidekick? setiap agent bekerja pasti storage menurun. bisa kah buat fitur clean check dan bersihkan sampah otomatis? seperti apps MO ?"

Temuan penyusun (30-11, 16:45–18:48): sisa disk sistem host 49,3 GB, worker 32,1 GB, SSD kerja 205 GB (`df -k`,
GB desimal). `mo history --json` di host: 23 sesi `mo clean` antara 24-09 dan 30-11, median 3,85 GB per sesi; lima
sesi terakhir 56–255 dtk. Tidak ada penjadwal yang ditemukan di crontab atau LaunchAgents.

### 16.2 Tujuan terukur
| ID | Tujuan | Ukuran |
|---|---|---|
| G8 | Disk tidak habis tanpa campur tangan | sisa disk sistem di bawah ambang → kembali di atas ambang sesudah satu pembersihan otomatis, atau pemilik diberi tahu bahwa itu tidak cukup atau belum bisa jalan |
| G9 | Nol data non-ulang terhapus | tiap path yang dihapus otomatis adalah cache atau sisa build yang di-ignore git; log, Trash, dan path daftar lindung tidak pernah muncul sebagai REMOVED di catatan Mole |
| G10 | Keadaan disk terlihat tanpa bertanya | versi Mole, sisa disk, ukuran yang bisa dibersihkan, dan riwayat terakhir tampil per mesin di app dan di `clean check` |

## 17. Kebutuhan v1.1 (lanjutan §12)
| ID | Kebutuhan | Prioritas |
|---|---|---|
| R38 | `sidekick clean check [host\|<worker>] [--json]`: laporan baca-saja per mesin (versi Mole, sisa disk, ukuran golongan otomatis, ukuran golongan lapor, pembersihan terakhir) | wajib |
| R39 | `sidekick clean run [host\|<worker>]`: membersihkan golongan otomatis saja, tanpa tanya | wajib |
| R40 | Dua golongan (K11). Otomatis: cache dan sisa build/CI yang di-ignore git. Lapor: selain itu | wajib |
| R41 | Daftar lindung: Sidekick menulis whitelist Mole sebelum tiap `run`; entri milik pengguna tidak dihapus | wajib |
| R42 | Pemicu otomatis di `watch` (K12): sisa disk di bawah `clean.thresholdGB` dan mesin diam, paling sering sekali per `clean.minHours` | wajib |
| R43 | Tiap pembersihan tercatat di riwayat job; Telegram bila gagal atau membebaskan ≥ `clean.notifyGB` | wajib |
| R44 | Tampilan clean per mesin di app (K14), termasuk keadaan Mole belum terpasang dengan tombol pasang | wajib |
| R45 | `doctor`: Mole terpasang di host dan tiap worker; tidak ada = FAIL dengan satu perbaikan (K14) | wajib |
| R46 | Mole masuk daftar alat: keluar dari `tools.exclude`, `tools sync` memasangnya di worker (K10, K14) | wajib |
| R47 | `[USUL]` U16: golongan lapor bisa dihapus tangan lewat `sidekick clean run --all <mesin>` dengan konfirmasi ketik | sebaiknya |
| R48 | Batas: tidak pernah sudo; milik CI hanya dilapor; folder backup tidak disentuh (K13) | wajib |

## 18. Lingkup v1.1
- Masuk: R38–R48 di host dan worker, dengan Mole 1.75.x.
- Di luar: backup mesin virtual di SSD kerja (K13, sesi backup terpisah); `mo optimize`, `uninstall`, `installer`,
  `slim`; pembersihan tingkat sistem yang butuh sudo; folder `_work` dan toolcache runner CI (pengawas CI sudah
  me-reset `_work` tiap job, Sidekick hanya melapor ukurannya); alat MCP untuk `clean`; tampilan clean di halaman web.
- TERBUKA, tidak masuk sampai dijawab: `node_modules`, venv, vendor ikut otomatis (Q7).

## 19. Kriteria penerimaan v1.1
- AC20 (R38): `clean check --json` dengan `mo` tiruan mengembalikan bentuk BSD §7.2; tidak ada berkas terhapus dan
  `mo` tiruan hanya menerima `--version`, `--dry-run`, dan `history`.
- AC21 (R39–R41, G9): sesudah `clean run` di mesin tiruan, cache dan `.next` yang di-ignore hilang; `node_modules`,
  folder build yang tidak di-ignore, Trash, dan `~/Library/Logs/Sidekick` utuh; baris whitelist milik pengguna utuh.
- AC22 (R41): `mo` dipanggil tanpa `--dry-run` hanya sesudah berkas whitelist memuat blok Sidekick; gagal menulis
  whitelist → exit 1 dan `mo` tidak dipanggil.
- AC23 (R42): sisa di bawah ambang dan mesin diam → satu pembersihan; siklus `watch` berikutnya dalam `minHours` → nol.
  Worker terkunci atau host punya job berjalan → nol.
- AC24 (R43): pembersihan sukses di bawah `notifyGB` = nol pesan Telegram; gagal = satu pesan; baris mulai dan selesai
  ada di `jobs.jsonl` dengan label `sidekick: clean`.
- AC25 (R45, R46): tanpa `mo` di worker tiruan, `doctor` exit 1 dengan perbaikan `sidekick tools sync <worker>`, dan
  `tools sync` mencatat `brew install mole`.
- AC26 (R44): tampilan clean bisa dipakai dengan keyboard saja, berlabel VoiceOver, kontras ≥ 4,5:1, semua keadaan
  AFD §11 punya tangkapan demo.
- AC27 (R48): `sudo` tidak pernah muncul di perintah yang dijalankan Sidekick untuk `clean` (cek di tes tiruan).

## 20. Keputusan pemilik v1.1 (30-11)
K10–K13 = teks pilihan yang diklik pemilik. K14 = pertanyaan pemilik dan jawaban yang ia terima.
- K10 Mesin: "Sidekick memanggil Mole (mo clean/purge), dipasang juga di MacBook".
- K11 Yang boleh otomatis: "Hanya yang bisa dibuat ulang (cache, sisa build/CI yang di-ignore git); sisanya lapor saja".
- K12 Pemicu: "Saat sisa disk di bawah ambang (misal 20 GB), dan hanya kalau mesin sedang diam".
- K13 Backup mesin virtual ikut dibersihkan atau tidak: "Tidak, itu urusan backup (sesi terpisah)".
- K14 Pemilik bertanya: "jadi nanti ada plugin mole terinstall kelihatan di sidekick kan?" Jawaban yang ia terima
  (ringkasan penyusun, bukan kata pemilik): Mole tetap app Homebrew terpisah; terlihat di daftar alat (`tools`,
  dikeluarkan dari `tools.exclude`, `tools sync` memasangnya bila hilang) dan di tampilan clean per mesin (versi Mole,
  sisa disk, ukuran yang bisa dibersihkan, riwayat terakhir); bila tidak terpasang tampil teks Mole belum terpasang
  dengan tombol pasang, dan `doctor` FAIL dengan perbaikan.

- K15 (30-11, setelah draft T22): pemilik menjawab "aku ikut saran" atas lima pertanyaan ringkasan: draft v1.1 jadi
  dasar dan bagian CLI (T23–T26) mulai dengan bawaan aman; log dan Trash dilindungi permanen di whitelist Mole (Q9 =
  U17); purge otomatis mati, artefak build hanya dilapor (U24); SSD kerja di bawah ambang hanya dilapor (Q13); Mole
  pasangan skrip di worker dipakai apa adanya, tanpa Homebrew (Q15). Q7 dan Q8 tetap memakai bawaan aman.
- Temuan penyusun "mo clean sungguhan 30-11 13:56" dijalankan pemilik sendiri (kata pemilik: "aku yang menjalankan mole tadi").

## 21. Temuan penyusun yang mengubah rancangan (rincian TRD §13.2)
- Tanpa daftar lindung, `mo clean` menghapus log Sidekick sendiri: catatan Mole untuk sesi 30-11 13:56 di host memuat
  190 path REMOVED di `~/Library/Logs`, termasuk `~/Library/Logs/Sidekick`, dan 58 isi Trash.
- Menulis berkas whitelist membuang perlindungan bawaan opsional Mole (Gradle, model lokal, dan lain-lain) kalau
  bawaannya tidak ikut disalin.
- Mole tidak memeriksa git-ignore dan tidak punya opsi memilih jenis target; batas K11 harus dibuat Sidekick.
- Mole 1.75.0 sudah ada di worker, dipasang dengan skrip pemasang ke `/usr/local/bin/mo`, bukan lewat Homebrew, dan
  di luar PATH yang dipakai Sidekick untuk worker (`cli/sidekick:13`). `mo history` di worker: 16 sesi `mo clean`,
  terakhir 30-11 14:02 (4,59 GB). Brief penyusunan menulis Mole belum ada di worker; itu keliru untuk pemasangan
  skrip dan benar untuk Homebrew.

## 22. Pertanyaan terbuka v1.1
| ID | Hal | Bawaan aman sampai dijawab | Pemutus |
|---|---|---|---|
| Q7 | `node_modules`, venv, vendor ikut dihapus otomatis? (ditanya 30-11, belum dijawab) | TIDAK, hanya dilapor | pemilik |
| Q8 | Ambang (ditanya 30-11, belum dijawab) | 20 GB sisa, host dan worker, bisa diubah di config | pemilik |
| Q9 | `[USUL]` U17: `~/Library/Logs` dan Trash masuk daftar lindung dan menetap di whitelist Mole. Akibatnya `mo clean` yang dijalankan tangan juga tidak lagi mengosongkan Trash dan tidak menghapus log | dilindungi | pemilik |
| Q10 | `[USUL]` U18: `brew cleanup` dan prune Docker lokal, yang ikut dijalankan `mo clean`, dibiarkan | dibiarkan; keduanya membuang unduhan dan cache build | pemilik |
| Q11 | `[USUL]` U19: arti diam untuk host = tidak ada job Sidekick berjalan dan beban 1 menit di bawah jumlah inti. Temuan: beban 1 menit host 14,5–23,6 pada 10 inti tanpa satu pun job Sidekick (30-11 15:57–16:54, sebagian dari dry-run penyusun sendiri); kalau beban seperti itu biasa, pembersihan otomatis host jarang jalan dengan batas ini | batas beban dipakai; kalau tertahan lebih dari `minHours`, pemilik diberi tahu | pemilik |
| Q12 | `[USUL]` U20: `minHours` 6, `notifyGB` 1 | dipakai | pemilik |
| Q13 | SSD kerja (`dataRoot`) di bawah ambang: ikut memicu atau hanya dilapor? | hanya dilapor | pemilik |
| Q14 | Arah visual tampilan clean (DBD §10) | batas teknis DBD §9 saja; app belum dibangun | desainer |
| Q15 | Worker punya Mole pasangan skrip. K10 dan K14 menyebut Homebrew: pasangan skrip dihapus, dibiarkan berdampingan, atau dipakai apa adanya? | tidak menghapus apa pun; Homebrew dipasang saat integrasi atas izin pemilik | pemilik |

Butir uji teknis (pemutus maintainer): T-12 sampai T-17 di TRD §13.3.

## 23. v1.2 (30-11): papan bisa ditindaklanjuti dan login web
Tanda seperti §16: Keputusan pemilik = kata pemilik, dikutip; Temuan penyusun = hasil ukur atau baca kode; `[USUL]` =
usulan penyusun, belum disetujui; TERBUKA = belum diputuskan, bawaan aman dipakai sementara. `hermes:` di rujukan kode
= sumber Hermes Agent v0.23.5 yang terpasang di host, folder `hermes_cli/`. Rujukan `path:baris` di bagian v1.2 semua
dokumen menunjuk commit `697628b`. v1.2 dibangun sesudah v1.1 selesai (IPD).

### 23.1 Masalah
Kata pemilik 30-11: "need your decision, working, done today, stuck or missed. jika working dan done aman tapi need your decision atau stuck gimana caranya kita berinteraksi ke bot nya biar dia lanjut?"

Temuan penyusun (`state/board.json` 30-11 20:52): 159 kartu, yaitu 14 `decide`, 2 `stuck`, 2 `working`, 141 `done`. Semua
`decide` dari `hermes-kanban` dengan alasan `needs_input`. Dari 15 kartu Hermes Kanban yang diblokir (14 `decide` dan 1
`stuck`): 13 lebih tua dari 7 hari, 12 dari 14 hari, 6 dari 30 hari, tertua 49 hari. Papan tidak punya jalan menjawab:
klik kartu di app menjalankan `hermes kanban show <id>` dengan keluaran dibuang (`app/Sources/Board.swift:62`, dibaca
dari kode), halaman web tidak punya aksi (`cli/web/index.html:212`), dan kartu hanya memuat judul tugas, bukan
pertanyaan bot (`cli/sidekick:821`).

### 23.2 Tujuan terukur
| ID | Tujuan | Ukuran |
|---|---|---|
| G11 | Keputusan dijawab dari papan | dari Kirim sampai jawaban tercatat sebagai komentar dan tugas keluar dari `blocked`: ≤10 dtk, tanpa terminal, dari app dan dari HP |
| G12 | Kartu basi habis diputuskan | kartu Hermes Kanban yang diblokir lebih lama dari `board.staleDays`: 13 pada 30-11 → 0 sesudah pemilik memutuskan tiap kartu; tiap keputusan punya satu baris di catatan aksi |
| G13 | Halaman web hanya untuk pemilik | dengan login menyala, tanpa sesi isi papan dan semua aksi menjawab 401; sandi Mac tidak tersimpan dan tidak tercatat di mana pun; tebakan sandi berhenti di batas R57 |

## 24. Kebutuhan v1.2 (lanjutan §17)
| ID | Kebutuhan | Prioritas |
|---|---|---|
| R49 | Teks pertanyaan bot tampil di kartu Hermes Kanban yang diblokir, di app dan web (`[USUL]` U32, field `ask`) | wajib |
| R50 | Jawab (K16 butir 1): pemilik mengetik jawaban di app atau web; Sidekick menjalankan `hermes kanban comment` lalu `hermes kanban unblock` untuk tugas itu | wajib |
| R51 | Hasil tiap aksi dilaporkan apa adanya: tugas lanjut (`ready`), menunggu tugas induk (`todo`), keadaan kartu sudah berubah, atau gagal di tengah (jawaban tercatat, blokir belum terbuka) | wajib |
| R52 | Buka di Telegram (K16 butir 2): tautan ke chat bot pemilik tugas dengan nomor tugas sudah terisi; Sidekick tidak menulis dan tidak mengirim apa pun; tanpa username bot tombol tidak tampil | wajib |
| R53 | Daftar kartu basi (K16 butir 3): kartu Hermes Kanban yang diblokir lebih lama dari `board.staleDays`, tertua dulu | wajib |
| R54 | Tiap kartu basi diputuskan satu per satu: Tutup (dengan konfirmasi) atau Lanjut; tidak ada aksi massal | wajib |
| R55 | Login web memakai akun dan sandi Mac host (K17), dicek dengan `dscl . -authonly`; Sidekick tidak membuat, menyimpan, atau mencatat sandi | wajib |
| R56 | Sesi: cookie sesudah login, habis sendiri sesudah diam `web.sessionMinutes` dan paling lama 12 jam (`[USUL]` U36), tombol Keluar | wajib |
| R57 | Batas percobaan: 5 login gagal dalam 15 menit → semua login ditolak tanpa memanggil `dscl` sampai gagal tertua berumur 15 menit, dan satu pesan Telegram (`[USUL]` U37) | wajib |
| R58 | Catatan aksi: login berhasil, gagal, ditolak, keluar, jawab, lanjut, tutup, masing-masing satu baris di `state/actions.jsonl`, tanpa sandi dan tanpa isi jawaban | wajib |
| R59 | Satu kontrak CLI untuk app dan web: `sidekick board answer\|resume\|close <id-kartu>` | wajib |
| R60 | Halaman web tetap hanya lewat tailnet dan HTTPS (`tailscale serve`), server tetap di 127.0.0.1; tiap POST dilindungi CSRF | wajib |
| R61 | Batas aksi: hanya kartu Hermes Kanban berstatus `blocked`; perintah `hermes` dijalankan sebagai argv tanpa shell dengan id tervalidasi; Sidekick tidak pernah membuka DB Kanban dalam mode tulis | wajib |
| R62 | Tanpa CLI `hermes`: papan dan login tetap jalan, tombol aksi tidak tampil, dan `doctor` FAIL dengan satu perbaikan kalau sumber Hermes Kanban ada di mesin itu | wajib |
| R63 | `[USUL]` U42: tugas yang dipindah Hermes ke `triage`, dan tugas `ready` yang blokirnya sudah dibuka tetapi 10 menit belum diambil bot, tampil di kolom Macet atau terlewat. Tanpa ini pertanyaan kedua bot sesudah dijawab tidak tampil di papan (§28) | wajib |

## 25. Lingkup v1.2
- Masuk: R49–R63 di host, untuk kartu Hermes Kanban yang berstatus `blocked`.
- Perubahan lingkup atas keputusan pemilik K16 dan K17 (temuan penyusun, bukan dicoret diam-diam): R35 (papan hanya
  membaca, tanpa tombol yang menjalankan atau menjawab) dan dua butir Di luar di §13 (menjawab atau menjalankan apa pun
  dari papan dan Telegram; login web selain Tailscale) tidak berlaku lagi untuk tiga aksi K16 dan login K17. Sisanya
  tetap: sumber selain Hermes Kanban hanya-baca, Telegram tidak menjawab dan tidak menjalankan apa pun, dan R37 (hanya
  lewat Tailscale) tetap berlaku. Login adalah lapis kedua di atas Tailscale, bukan penggantinya.
- Di luar: aksi untuk sumber lain (Orca, chat Hermes, transkrip, job Sidekick gagal) dan untuk kartu tanpa kabar;
  jawab atau tutup massal; membuat, menugaskan ulang, atau menyunting tugas; menjawab dari Telegram; akses dari luar
  tailnet (Funnel); akun atau sandi buatan Sidekick; faktor kedua; alat MCP untuk aksi papan; login di worker.
- TERBUKA, memakai bawaan aman sampai dijawab: Q16–Q26.

## 26. Kriteria penerimaan v1.2
Semua dengan `hermes` dan `dscl` tiruan (IPD), kecuali disebut lain.
- AC28 (R49): tugas `blocked` di fixture dengan alasan blokir → kartu `board --json` memuat `ask` = teks itu, tanpa
  karakter kendali, paling panjang 1000 karakter; kartu sumber lain tidak punya `ask`.
- AC29 (R50, R59, R61): `board answer` memanggil `hermes` tepat dua kali dan berurutan, `comment` lalu `unblock`, dengan
  argv BSD §8.5. Jawaban `"; rm -rf ~` dan `--force` tiba sebagai satu unsur argv dan tidak dijalankan.
- AC30 (R51): `unblock` tiruan keluar 1 → exit 1 dan keluaran menyebut komentar sudah tertulis. Tugas yang sudah tidak
  `blocked` sebelum aksi → exit 4 dan nol panggilan `hermes`.
- AC31 (R61): id di luar pola, id yang tidak ada di papan, dan kartu bukan Hermes Kanban → exit 2 atau 4, nol
  panggilan `hermes`. Tes jalan dengan HOME tiruan dan papan fixture; papan asli tidak tersentuh (IPD).
- AC32 (R52): kartu yang profilnya ada di `board.bots` punya `chat` = `https://t.me/<username>?text=…` ter-enkode;
  tanpa entri `chat` null. Membuka tautan tidak menjalankan proses dan tidak menulis berkas.
- AC33 (R53, R54): kartu berumur 1 dan 9 hari dengan `staleDays` 7 → hanya yang 9 hari `stale: true`. `board close`
  dengan alasan → `comment` lalu `archive`; tanpa alasan → `archive` saja; tugas yang punya anak menunggu → exit 4,
  nol panggilan `hermes` (U33).
- AC34 (R55): sandi benar → 204 dan cookie `Secure; HttpOnly; SameSite=Strict`; sandi salah → 401. Sandi uji tidak
  muncul di argv `dscl` tiruan, di log server, di `actions.jsonl`, atau di berkas mana pun di bawah folder state.
- AC35 (R55, R60): tanpa sesi `GET /board.json` dan tiap POST aksi → 401; dengan sesi tetapi tanpa token CSRF atau
  dengan Origin asing → 403; nama akun selain akun yang menjalankan Sidekick → 401 dan `dscl` tidak dipanggil (U43).
- AC36 (R56): sesi diam melewati `web.sessionMinutes` → 401; `POST /logout` mematikan cookie saat itu juga; server
  mulai ulang → semua sesi hilang.
- AC37 (R57): 5 gagal → percobaan ke-6 dijawab 429 dengan `Retry-After`, jumlah panggilan `dscl` tetap 5, satu pesan
  Telegram diantre; sandi benar selama masa tolak tetap 429.
- AC38 (R58): tiap aksi meninggalkan tepat satu baris `actions.jsonl` berisi waktu, jalur, pelaku, aksi, id, hasil;
  tidak ada baris yang memuat isi jawaban, sandi, atau nama akun yang diketik saat gagal.
- AC39 (R62): tanpa `hermes` dan dengan `kanban.db` di fixture, semua kartu punya `actions: []`, `board answer` exit 1,
  `doctor` exit 1 dengan satu perbaikan, dan isi papan lainnya sama.
- AC40 (R50–R56): form login, form jawab, dan semua tombol bisa dipakai dengan keyboard saja, berlabel untuk pembaca
  layar, kontras ≥ 4,5:1, hasil aksi diumumkan; teks yang sedang diketik tidak hilang saat papan menyegarkan diri.
- AC41 (`[USUL]` U35): tanpa `web.login`, halaman berperilaku seperti v1.0: tiap POST ditolak, `board.json` yang
  disajikan tanpa `ask`, `actions`, dan `chat`; AC16 tetap lulus. Dengan `web.login` menyala tetapi tanpa Ruby,
  halaman tidak disajikan sama sekali.
- AC42 (R63): tugas `triage` di fixture → kartu `stuck` dengan `reason` `triage`. Tugas `ready` yang blokirnya dibuka
  11 menit lalu → `stuck` dengan `reason` `waiting-bot`; yang dibuka 5 menit lalu, dan tugas `todo`, tidak tampil.

## 27. Keputusan pemilik v1.2 (30-11)
- K16 Pemilik ditawari tiga fitur dan menjawab: "aku mau 3 fitur itu di buat". Tiga fitur yang ditawarkan (teks
  penyusun, bukan kata pemilik):
  1. Tombol Jawab di kartu Hermes Kanban: pemilik mengetik jawaban di app atau di web HP, Sidekick menjalankan
     `hermes kanban comment <id> "<jawaban>"` lalu `hermes kanban unblock <id>`.
  2. Tombol Buka di Telegram: membuka chat bot pemilik tugas dengan pesan berisi nomor tugas yang sudah terisi. Papan
     tetap tidak menulis apa pun untuk aksi ini.
  3. Bersihkan kartu basi: daftar kartu Butuh keputusan/Macet yang lama untuk diputuskan pemilik, tutup atau lanjut.
- K17 Kata pemilik: "dan di web kita bisa buat login sesuai username mac dan password mac bukan password yang di buat lagi".
  Artinya login web memakai akun dan sandi Mac host, tanpa sandi baru.

## 28. Temuan penyusun yang mengubah rancangan (rincian TRD §14.2)
- Kartu tidak membawa pertanyaan bot, jadi Jawab tidak bisa dipakai tanpa field baru (R49).
- `hermes` tidak ada di PATH `watch`; tanpa pencarian sendiri, aksi dari web selalu gagal.
- Membuka blokir tidak selalu berarti bot lanjut: tugas dengan induk terbuka jatuh ke `todo`, dan tugas yang sudah
  dijawab hilang dari papan sampai bot mengambilnya (R51, R63).
- Kalau bot bertanya lagi sesudah dijawab, Hermes memindahkan tugas itu ke `triage`, bukan kembali ke `blocked`, dan
  papan sekarang tidak menampilkan `triage`. Dibaca dari kode Hermes, belum diuji (TRD §14.2 butir 4). Karena itu R63
  ditandai wajib walau masih usulan.
- `block` tidak menutup kartu yang sudah diblokir. Pilihan nyata untuk Tutup: `complete` atau `archive`, dan keduanya
  melepas tugas anak (Q16).
- Lanjut tanpa jawaban pada kartu `needs_input` membuat bot jalan lagi dengan pertanyaan yang belum terjawab, lalu
  blokir berikutnya masuk `triage` seperti butir di atas (Q26).
- Username bot Telegram tidak tersimpan di config Hermes; mengambilnya butuh token bot, yang tidak boleh dibaca
  Sidekick (Q20).
- Tebakan sandi lewat web dihitung terhadap akun Mac sungguhan, dan sandi itu membuka seluruh Mac. Rem dari macOS
  bergantung pada kebijakan tiap mesin, jadi batas R57 wajib ada di Sidekick sendiri.

## 29. Pertanyaan terbuka v1.2
| ID | Hal | Bawaan aman sampai dijawab | Pemutus |
|---|---|---|---|
| Q16 | Tutup = `complete`, `archive`, atau lain? Temuan: `block` pada kartu yang sudah diblokir ditolak atau hanya mengisi jenis blokirnya; `complete` menandai selesai dan tampil di Selesai hari ini; `archive` menyembunyikan dan tidak ditemukan perintah pembatalnya; keduanya melepas tugas anak | `[USUL]` U33: komentar alasan lalu `archive`; ditolak kalau ada tugas anak yang menunggu | pemilik |
| Q17 | Umur berapa hari sebuah kartu disebut basi? Data 30-11: 13 kartu > 7 hari, 12 > 14, 6 > 30 | `[USUL]` U34: 7 hari, bisa diubah di config | pemilik |
| Q18 | App Mac ikut meminta sandi sebelum Jawab atau Tutup? | `[USUL]` U44: tidak; app jalan sebagai akun Mac yang sudah masuk, sama seperti Terminal. Tutup tetap minta konfirmasi | pemilik |
| Q19 | Akun Mac mana saja yang boleh login di web? | `[USUL]` U43: hanya akun yang menjalankan Sidekick; nama lain ditolak tanpa memanggil `dscl` | pemilik |
| Q20 | Dari mana username bot Telegram tiap profil? | `[USUL]` U40: diisi tangan di `board.bots`; tanpa isian tombol tidak tampil | pemilik |
| Q21 | Login menyala sendiri untuk pemasangan baru? | `[USUL]` U35: mati; halaman tetap seperti v1.0, dinyalakan di mesin pemilik saat integrasi | pemilik |
| Q22 | Lama sesi dan batas percobaan. Akibat angka usulan: paling banyak 480 tebakan sandi per hari dari dalam tailnet, tanpa kunci yang menetap | `[USUL]` U36 dan U37: diam 30 menit, paling lama 12 jam; 5 gagal per 15 menit | pemilik |
| Q23 | Kartu Macet jenis lain (tanpa kabar, job Sidekick gagal, sumber selain Hermes Kanban) ikut punya aksi? | tidak; hanya dibuka seperti sekarang | pemilik |
| Q24 | Nama penulis komentar jawaban. Temuan: dari 766 komentar di papan host (12 penulis) tidak ada yang berpenulis `user` atau `owner`; 706 memakai nama profil yang ada | `[USUL]` U41: `owner` | pemilik |
| Q25 | Arah visual form, tombol, daftar kartu basi, dan halaman login (DBD §12) | batas teknis DBD §11 saja; tampilan belum dibangun | desainer |
| Q26 | Lanjut pada kartu Perlu keputusanmu (`needs_input`): boleh tanpa jawaban? | `[USUL]` U47: tidak; untuk kartu itu Lanjut membuka form Jawab. Lanjut tanpa jawaban hanya untuk kartu Macet yang diblokir dengan alasan lain, dan untuk kartu yang jawabannya sudah tercatat tetapi blokirnya belum terbuka (R51) | pemilik |

Butir uji teknis (pemutus maintainer): T-18 sampai T-23 di TRD §14.3.
