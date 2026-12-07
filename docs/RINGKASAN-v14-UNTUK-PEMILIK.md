# Ringkasan v1.4 untuk pemilik (Sidekick)
Badan: PRIBADI · Status: rancangan, belum ada kode · Lingkup dan enam pilihan pemilik dijawab 07-12.
Rincian teknis tetap usul penyusun sampai ringkasan ini disetujui.

## Apa yang dibangun di 1.4
A. Papan mesin: app Mac dan web selalu menampilkan host dan tiap worker — beban, CPU, RAM bebas, slot terisi, job
berjalan dengan labelnya, dan saklar worker (host tidak punya saklar/slot). Mesin diam tampil; angka tua diberi jam.
B. Papan sama di worker: app worker (dan web worker bila port web diisi) punya halaman Papan hanya-baca. Jawab,
tutup, dan saklar tetap di host. Belum ada kiriman → kosong; cache lama diberi jam, kartu terpotong diberi tanda.
C1. Aturan tim: build, tes, render, dan e2e lewat `sidekick run`, dengan laporan kepatuhan mingguan satu perintah.
Laporan memisahkan job Sidekick dan kerja berat terdeteksi; durasi job/kelompok paralel dijumlah, bukan waktu
dinding atau waktu CPU. Cakupan tidak lengkap, bukan ukuran kepatuhan seluruh tim.
C2. Kirim otomatis: perintah berat tanpa awalan dikirim ke worker. Bawaannya MATI sesudah update; dinyalakan
`sidekick auto on` sesudah uji dua Mac lulus. Pola bawaan hanya render Hyperframes/Remotion, `ffmpeg`, `blender -b`;
tes/build/e2e didukung, dinyalakan per proyek. Slot penuh → ANTRE, bukan Mac mini; habis waktu → tidak dijalankan.
Semua worker mati/saklar off → host, tercatat fallback. Kirim gagal saat worker hidup → gagal, bukan host.
C3. Tanda kerja berat: papan host menandai program di luar Sidekick yang memakai CPU setara 1 inti selama 5 menit —
nama, persen CPU, sejak kapan. Tidak ada proses yang dihentikan.

## Enam jawaban pemilik yang mengubah rancangan
C2 mati sesudah update, dipakai sesudah uji dua Mac lulus. Pola render/`ffmpeg`/`blender -b`; tes/build/e2e per proyek.
Slot penuh = antre, bukan host. Ambang C3 1 inti/5 menit, bisa diatur. Papan
worker memuat kartu berjudul, blok Mesin, dan antrean — tanpa isi pertanyaan bot, aksi, kuota, pemakaian 9router — dan
`board.toWorkers` mematikannya. Tidak ada angka sasaran kepatuhan di 1.4; laporan empat minggu dulu.

## Apa yang berubah bagi Bapak sehari-hari
Papan menjawab "Mac mana yang kerja?" tanpa bertanya: worker diam kelihatan, job berlabel kelihatan di mesinnya,
kerja berat yang lolos dari Sidekick ditandai. Kirim otomatis tidak mengubah apa pun sampai Bapak menyalakannya.

## Mematikan C2
Sementara: `SIDEKICK_AUTO=0` atau berkas `.sidekick-local` di folder proyek. Tetap: `sidekick auto off` (shim
tinggal, meneruskan program asli; job berjalan tidak dibatalkan). Mundur ke 1.3.6: `auto off` dulu; cabut cache papan.

## Angka dan yang masih terbuka
12 tugas; estimasi awal ±54 jam maintainer belum dihitung ulang setelah audit, di luar desainer/perbaikan review.
Terbuka: arah dan rupa tampilan (desainer), persetujuan Bapak atas ringkasan ini, lalu izin per langkah untuk
memasang build, mengubah PATH agen, dan menyalakan `auto`.

Lampiran: K35/K36, Q68–Q73 → PRD §43 (U110–U124, AC95–AC106) · TRD §19 (T-49–T-54) · AFD §24–§26 ·
DBD §20–§21 (D-40–D-43) · BSD §12 · IPD v1.4 (T89–T100).
