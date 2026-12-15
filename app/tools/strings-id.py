#!/usr/bin/env python3
# Fills the Indonesian translations (and English plurals) in Resources/Localizable.xcstrings. Run after build.sh adds new keys.
# Fails if any key is left without an id translation, so a new string cannot ship untranslated.
import json, sys, pathlib
P = pathlib.Path(__file__).resolve().parent.parent / "Resources/Localizable.xcstrings"
ID = {
 " · %@ free": " · sisa %@", " · Host": " · Host",
 "%@ cannot open files on the shared drive until it is back.": "%@ tidak bisa membuka berkas di drive bersama sampai tersambung lagi.",
 "%@ unreachable": "%@ tak terjangkau", "%@ · in use by another process": "%@ · dipakai proses lain", "%@ · lost %@": "%@ · putus %@",
 "%lld h %lld min": "%lld j %lld mnt", "%lld jobs running": "%lld job berjalan", "%lld min %lld s": "%lld mnt %lld dtk",
 "%lld running": "%lld berjalan", "%lld running on host": "%lld berjalan di host", "%lld s": "%lld dtk", "%lld workers": "%lld worker",
 "All": "Semua", "All normal.": "Semua normal.", "Cancel": "Batal", "Checked %@": "Dicek %@", "Checking…": "Memeriksa…", "Command": "Perintah",
 "Copy command": "Salin perintah", "Disconnected %@": "Terputus %@", "Disconnected on %@ %@": "Terputus di %@ %@",
 "Disk free": "Disk bebas", "Duration": "Durasi", "Exit %lld": "Kode %lld", "Failed %lld": "Gagal %lld", "Failed · exit %lld": "Gagal · kode %lld",
 "Filter": "Saring", "Finished": "Selesai", "Finished on host": "Selesai di host", "Folder": "Folder", "History": "Riwayat", "Host": "Host",
 "Interrupted": "Terputus di tengah", "Job failed: %@": "Job gagal: %@", "Job finished: %@": "Job selesai: %@",
 "Jobs already running on %@ keep running until they finish. New jobs go to the host or another worker.":
   "Job yang sedang jalan di %@ diteruskan sampai selesai. Job baru dikirim ke host atau worker lain.",
 "Jobs sent with `sidekick run` appear here when they start.": "Job yang dikirim dengan `sidekick run` muncul di sini saat mulai.",
 "Last 200 jobs kept": "200 job terakhir disimpan", "Locked by another process": "Dikunci proses lain", "Lost %@": "Putus %@",
 "Mac mini": "Mac mini", "Model proxy": "Proxy model", "Model proxy down on %@": "Proxy model mati di %@", "Mounted at ": "Terpasang di ",
 "Mounted · %@ free": "Terpasang · sisa %@", "New jobs go to the other workers.": "Job baru dikirim ke worker lain.",
 "New jobs run on this Mac.": "Job baru jalan di Mac ini.", "No jobs": "Tidak ada job", "No jobs match this filter.": "Tidak ada job yang cocok dengan saringan ini.",
 "No jobs running": "Tidak ada job berjalan", "No jobs running.": "Tidak ada job berjalan.", "No jobs yet": "Belum ada job",
 "No log was saved for this job.": "Job ini tidak menyimpan log.", "No status": "Status tidak terbaca",
 "Nothing ran, so there is no log.": "Tidak ada yang dijalankan, jadi tidak ada log.", "Off": "Dimatikan", "Off since %@": "Dimatikan %@",
 "On host": "Di host", "On host %lld": "Di host %lld", "Open Sidekick": "Buka Sidekick", "Open full log": "Buka log lengkap", "Overview": "Ringkasan",
 "Port %@ is not forwarded, so jobs there cannot reach the proxy on the host.": "Port %@ tidak diteruskan, jadi job di sana tidak bisa memakai proxy di host.",
 "Quit": "Keluar", "RAM free": "RAM bebas", "Reconnect SSD": "Sambung ulang SSD", "Refresh": "Segarkan", "Rejected": "Ditolak",
 "Rejected · folder outside the data root": "Ditolak · folder di luar akar data", "Release": "Lepas", "Release %@?": "Lepas %@?",
 "Result": "Hasil", "Results not pulled": "Hasil tidak ditarik", "Running": "Berjalan", "Running for": "Lama",
 "Search command or folder": "Cari perintah atau folder", "Search label, command or folder": "Cari label, perintah, atau folder", "Send a job: ": "Kirim job: ", "Settings": "Pengaturan",
 "Shared SSD": "SSD bersama", "Shared SSD disconnected": "SSD bersama terputus", "Show in Finder": "Tampilkan di Finder",
 "Sidekick could not read `sidekick status --json`. Check that the CLI is installed and the config exists, then refresh.":
   "Sidekick tidak bisa membaca `sidekick status --json`. Pastikan CLI terpasang dan config ada, lalu segarkan.",
 "Sidekick, %@, %lld jobs": "Sidekick, %@, %lld job", "Started": "Mulai", "The sidekick CLI is not answering": "CLI sidekick tidak menjawab",
 "The sidekick CLI was not found.": "CLI sidekick tidak ditemukan.", "Tools": "Alat", "Try again": "Coba sambung lagi", "Worker": "Worker", "all normal": "semua normal", "checking": "memeriksa",
 "sidekick run <command>": "sidekick run <perintah>",
 "%@ released": "%@ dilepas", "%@ is a worker again": "%@ jadi worker lagi", "Shared SSD connected again": "SSD bersama tersambung lagi",
 "%@ reachable again": "%@ terjangkau lagi", "%@ still unreachable": "%@ masih tak terjangkau",
 "%@ is %@, so its tools cannot be read.": "%@ sedang %@, jadi alatnya tidak bisa dibaca.", "%@, worker active": "%@, worker aktif", "%@, worker released": "%@, worker dilepas", "%lld missing": "%lld belum ada", "A port that fails here usually needs its tunnel started; the last step shows the command.": "Port yang gagal di sini biasanya perlu tunnel-nya dijalankan; langkah terakhir menampilkan perintahnya.", "Add a worker in Settings first.": "Tambahkan worker di Pengaturan dulu.", "Add another worker": "Tambah worker lain", "Add worker": "Tambah worker", "Aliases are Host names from ~/.ssh/config. Sidekick stores only the names, never keys. Each path is tried Thunderbolt, then LAN, then VPN.": "Alias adalah nama Host di ~/.ssh/config. Sidekick hanya menyimpan namanya, tidak pernah kunci. Jalur dicoba Thunderbolt, lalu LAN, lalu VPN.", "Answer a few questions so Sidekick knows your workers and data folder.": "Jawab beberapa pertanyaan supaya Sidekick tahu worker dan folder data Anda.", "Back": "Kembali", "Check again": "Periksa lagi", "Check and save": "Periksa dan simpan", "Check every": "Periksa tiap", "Checks and notifications": "Pemeriksaan dan notifikasi", "Choose…": "Pilih…", "Compare again": "Bandingkan lagi", "Comparing tools on each worker…": "Membandingkan alat di tiap worker…", "Connected": "Tersambung", "Continue": "Lanjut", "Copy fix": "Salin perbaikan", "Could not compare tools": "Alat tidak bisa dibandingkan", "Data": "Data", "Data folder": "Folder data", "Each forwarded port on this Mac is reachable as 127.0.0.1:<port> on the workers.": "Tiap port yang diteruskan dari Mac ini bisa dipakai di worker sebagai 127.0.0.1:<port>.", "Everything passed. Sidekick is ready.": "Semua lulus. Sidekick siap dipakai.", "Failed": "Gagal", "Warning": "Peringatan", "Fix the items marked above, or save now and fix them later.": "Perbaiki butir yang ditandai di atas, atau simpan sekarang dan perbaiki nanti.", "Forwarded ports": "Port diteruskan", "General": "Umum", "Host: sends jobs to workers": "Host: mengirim job ke worker", "Install %lld on %@": "Pasang %lld di %@", "Install failed": "Pemasangan gagal", "Install finished": "Pemasangan selesai", "Installing on %@…": "Memasang di %@…", "Installed on %@": "Terpasang di %@", "Install on %@ failed · exit %d": "Pemasangan di %@ gagal · kode %d", "Jobs only run from inside the data folder. Workers mount the shared drive at the same path.": "Job hanya jalan dari dalam folder data. Worker memasang drive bersama di path yang sama.", "Jobs only run from inside this folder, so results always land on the drive you choose. Workers need the same path.": "Job hanya jalan dari dalam folder ini, jadi hasilnya selalu tersimpan di drive pilihan Anda. Worker butuh path yang sama.", "LAN alias (required)": "Alias LAN (wajib)", "Lost workers, a lost shared drive and failed jobs always notify once.": "Worker putus, drive bersama putus, dan job gagal selalu diberi tahu sekali.", "Mac": "Mac", "Move %@ down": "Pindahkan %@ ke bawah", "Move %@ up": "Pindahkan %@ ke atas", "Move down": "Ke bawah", "Move up": "Ke atas", "Name": "Nama", "New worker": "Worker baru", "No connection": "Tidak tersambung", "No workers": "Belum ada worker", "Not set": "Belum diisi", "Not set up yet": "Belum disiapkan", "Notify when a job ran longer than": "Beri tahu bila job jalan lebih dari", "OK": "Lulus", "One block per worker. Each alias is a Host in ~/.ssh/config with key login. The LAN alias is required and must pass Test.": "Satu blok per worker. Tiap alias adalah Host di ~/.ssh/config dengan login kunci. Alias LAN wajib dan harus lulus Uji.", "Open Login Items": "Buka Item Login", "Open Sidekick at login": "Buka Sidekick saat login", "Optional. Ports on this Mac that jobs on a worker should reach as 127.0.0.1, for example a local model proxy.": "Opsional. Port di Mac ini yang perlu dijangkau job di worker sebagai 127.0.0.1, misalnya proxy model lokal.", "Order is the tie-break when two workers are equally loaded.": "Urutan menentukan pilihan bila beban dua worker sama.", "Ports and tools": "Port dan alat", "Remove": "Hapus", "Remove %@": "Hapus %@", "Revert": "Batalkan perubahan", "Run:": "Jalankan:", "Running sidekick doctor…": "Menjalankan sidekick doctor…", "Same as this Mac": "Sama dengan Mac ini", "Save": "Simpan", "Save and check": "Simpan dan periksa", "Saved %@. The previous file is kept as config.json.bak.": "Disimpan %@. Berkas sebelumnya disimpan sebagai config.json.bak.", "Saved. Fix the items marked above, then check again.": "Tersimpan. Perbaiki butir yang ditandai di atas, lalu periksa lagi.", "Saved. Some checks failed.": "Tersimpan. Beberapa pemeriksaan gagal.", "Set up Sidekick": "Siapkan Sidekick", "Settings saved": "Pengaturan disimpan", "Shared drive (SMB)": "Drive bersama (SMB)", "Sidekick has no config file yet. Setup asks for your workers and data folder.": "Sidekick belum punya berkas config. Penyiapan menanyakan worker dan folder data Anda.", "Sidekick is not set up yet": "Sidekick belum disiapkan", "Sidekick is ready": "Sidekick siap", "Sidekick saves the config, then runs `sidekick doctor`. Anything that fails comes with one fix.": "Sidekick menyimpan config, lalu menjalankan `sidekick doctor`. Tiap yang gagal disertai satu perbaikan.", "Skip when copying": "Lewati saat menyalin", "Step %lld of %lld": "Langkah %lld dari %lld", "Tags": "Tag", "Test": "Uji", "Test LAN alias": "Uji alias LAN", "Test Thunderbolt alias": "Uji alias Thunderbolt", "Test VPN alias": "Uji alias VPN", "Test folder": "Uji folder", "Test ports": "Uji port", "Testing…": "Menguji…", "The host is the Mac you work on. It sends heavy jobs to the workers and takes them back when a worker leaves.": "Host adalah Mac tempat Anda bekerja. Host mengirim job berat ke worker dan mengambilnya kembali saat worker pergi.", "This Mac is": "Mac ini adalah", "Thunderbolt alias": "Alias Thunderbolt", "Tools installed on this Mac but missing on a worker, from `sidekick tools`. Tools in the skip list (Settings) are left out.": "Alat yang terpasang di Mac ini tapi belum ada di worker, dari `sidekick tools`. Alat di daftar pengecualian (Pengaturan) tidak dihitung.", "Tools not to install": "Alat yang tidak dipasang", "Unsaved changes": "Ada perubahan belum disimpan", "Use lowercase letters, digits and - only.": "Pakai huruf kecil, angka, dan - saja.", "VPN alias": "Alias VPN", "Which Mac is this?": "Mac ini yang mana?", "Worker %lld": "Worker %lld", "Worker: runs jobs from a host": "Worker: menjalankan job dari host", "Workers": "Worker", "You:": "Anda:", "macOS is waiting for your approval in System Settings > General > Login Items.": "macOS menunggu persetujuan Anda di Pengaturan Sistem > Umum > Item Login.", "released": "dilepas", "sidekick doctor": "sidekick doctor", "has every tool this Mac has": "punya semua alat yang ada di Mac ini", "%lld tools missing": "%lld alat belum ada", "unreachable": "tak terjangkau",
 # review T6 fixes
 "%@, %lld failed": "%@, %lld gagal", "Copied": "Disalin", "Everything passed. Save to finish.": "Semua lulus. Simpan untuk menyelesaikan.",
 "Give every worker its own name first.": "Beri tiap worker nama sendiri dulu.", "Runs jobs from a host.": "Menjalankan job dari host.",
 "Sends jobs to workers.": "Mengirim job ke worker.", "Settings…": "Pengaturan…", "Test the LAN alias of %@ first.": "Uji dulu alias LAN %@.",
 "Test the folder first.": "Uji folder dulu.", "Use %@ again": "Pakai %@ lagi",
 "Tools installed on this Mac but missing on a worker, from `sidekick tools`. Tools listed in Settings > Tools not to install are left out.":
   "Alat yang terpasang di Mac ini tapi belum ada di worker, dari `sidekick tools`. Alat di Pengaturan > Alat yang tidak dipasang tidak dihitung.",
}
# T17 (R20 R22 R23 R27)
ID |= {"Disconnected": "Terputus", "Job started: %@": "Job mulai: %@", "Jobs sent from the host show up here.": "Job yang dikirim host tampil di sini.",
       "Label": "Label", "Live log · last 5 lines": "Log langsung · 5 baris terakhir", "Mounted": "Terpasang", "This Mac is a worker": "Mac ini adalah worker"}
# T18 board S8 (DESAIN-V1.0 §S8, strings from the designer)
ID |= {"%@ not readable": "%@ tidak terbaca", "%@ not readable since %@": "%@ tidak terbaca sejak %@",
       "%@, %lld need your decision": "%@, %lld perlu keputusanmu", "%lld h": "%lld j", "%lld min": "%lld mnt",
       "%lld sources read": "%lld sumber terbaca", "9router usage today": "Pemakaian 9router hari ini",
       "Background report stopped.": "Laporan latar mati.", "Blocked since %@": "Diblokir sejak %@", "Board": "Papan",
       "Cache": "Cache", "Done today": "Selesai hari ini", "Hermes chat": "Chat Hermes", "Input": "Input",
       "Install background report": "Pasang laporan latar", "Loading the board…": "Memuat papan…", "Model": "Model",
       "Needs your decision": "Perlu keputusanmu", "No agent or job is working.": "Tidak ada agen atau job yang sedang kerja.",
       "No news since %@": "Tanpa kabar sejak %@", "Not available right now.": "Sedang tidak tersedia.",
       "Nothing finished today yet.": "Belum ada yang selesai hari ini.", "Nothing is stuck.": "Tidak ada yang macet.",
       "Nothing is waiting for you.": "Tidak ada yang menunggumu.", "Open in %@": "Buka di %@", "Output": "Output",
       "Provider": "Provider", "Requests": "Request", "Show %lld more from today": "Tampilkan %lld lainnya hari ini",
       "Stuck or missed": "Macet atau terlewat", "The board could not be read": "Papan tidak terbaca",
       "The board loads directly while this tab is open. Telegram and the web page stop until the background report runs again.":
         "Papan dimuat langsung selama tab ini terbuka. Telegram dan halaman web berhenti sampai laporan latar jalan lagi.",
       "Total": "Total", "Updated %@": "Diperbarui %@", "Working": "Sedang kerja", "done %@": "selesai %@",
       "omp, Codex and Antigravity outside Orca can only report working or done.": "omp, Codex, dan Antigravity di luar Orca hanya bisa melapor sedang kerja atau selesai.",
       "since %@": "sejak %@", "waiting %@": "menunggu %@",
       "Asking Telegram…": "Menghubungi Telegram…", "Board and web page": "Papan dan halaman web", "Bot token": "Token bot",
       "Chat": "Chat", "Chat linked.": "Chat tersambung.", "Daily summary at": "Ringkasan harian pukul",
       "Hide from the board": "Sembunyikan dari papan", "Link chat": "Sambungkan chat", "Message language": "Bahasa pesan",
       "Make a bot with @BotFather, save its token, send the bot any message, then press Link chat. The token is kept in the Keychain, not in config.json.":
         "Buat bot lewat @BotFather, simpan tokennya, kirim pesan apa saja ke bot, lalu tekan Sambungkan chat. Token disimpan di Keychain, tidak di config.json.",
       "Not linked": "Belum tersambung", "Save token": "Simpan token", "Send test": "Kirim uji", "Telegram": "Telegram",
       "Test message sent.": "Pesan uji terkirim.",
       "The page is served on 127.0.0.1 only while the background report runs. Your phone reaches it through Tailscale. Hidden entries are a source, or source:agent, and never reach board.json.":
         "Halaman disajikan di 127.0.0.1 hanya selama laporan latar jalan. HP membukanya lewat Tailscale. Entri tersembunyi berupa sumber atau sumber:agen, dan tidak pernah masuk board.json.",
       "Token saved. Send the bot a message, then press Link chat.": "Token tersimpan. Kirim pesan ke bot, lalu tekan Sambungkan chat.",
       "Use HH:MM, for example 21:00.": "Pakai JJ:MM, misalnya 21:00.", "Use a port from 1024 to 65535.": "Pakai port 1024 sampai 65535.",
       "Web page port": "Port halaman web"}
# v1.2 T38 board actions (designer brief D-9..D-17)
ID.update({
 "%@ · %@ · waiting %@. The task is archived in Hermes. Sidekick can't undo this.": "%@ · %@ · menunggu %@. Tugas diarsipkan di Hermes. Sidekick tidak bisa membatalkannya.",
 "%lld cards waiting over %lld days": "%lld kartu menunggu lebih dari %lld hari", "1 card waiting over %lld days": "1 kartu menunggu lebih dari %lld hari",
 "%lld characters over.": "Kelebihan %lld karakter.", "%lld days": "%lld hari", "1 day": "1 hari",
 "Actions off: Hermes CLI not found.": "Aksi mati: CLI Hermes tidak ketemu.", "Answer": "Jawab", "Resume": "Lanjut",
 "Answer saved, task still blocked. Press Resume.": "Jawaban tercatat, tugas masih diblokir. Tekan Lanjut.",
 "Answer saved. The task waits for its parent.": "Jawaban tercatat. Tugas menunggu induknya.",
 "Answer sent. %@ can continue.": "Jawaban terkirim. %@ bisa lanjut.", "Resumed. %@ can continue.": "Dilanjutkan. %@ bisa lanjut.",
 "Bot asked again · %@": "Bot bertanya lagi · %@", "Can't close: child tasks still wait.": "Tidak bisa ditutup: tugas anak masih menunggu.",
 "Card closed. The task is archived in Hermes.": "Kartu ditutup. Tugas diarsipkan di Hermes.",
 "Close": "Tutup", "Close card": "Tutup kartu", "Close this card?": "Tutup kartu ini?", "Close…": "Tutup…", "More": "Lainnya",
 "Decide each card. Nothing is closed in bulk.": "Putuskan tiap kartu. Tidak ada tutup massal.",
 "Demo: nothing is sent.": "Demo: tidak ada yang dikirim.", "No stale cards.": "Tidak ada kartu basi.",
 "Not sent · exit 1. Your answer is still here.": "Belum terkirim · kode 1. Jawabanmu masih di sini.",
 "Open in Telegram": "Buka di Telegram", "Reason (optional)": "Alasan (boleh kosong)", "Review": "Tinjau", "Send": "Kirim",
 "Sending…": "Mengirim…", "Set a web page port first.": "Isi port halaman web dulu.",
 "Sign in on the web page to act from the phone": "Masuk di halaman web supaya bisa bertindak dari HP",
 "Stale after %lld days": "Basi sesudah %lld hari", "Stale cards · %lld": "Kartu basi · %lld", "Stale · waiting %@": "Basi · menunggu %@",
 "Telegram bots": "Bot Telegram",
 "Telegram bots: Hermes profile = bot username, so a card gets Open in Telegram. Sign-in uses your Mac account and password; without it the page stays read-only.":
   "Bot Telegram: profil Hermes = username bot, supaya kartu punya Buka di Telegram. Masuk memakai akun dan sandi Mac; tanpa itu halaman hanya bisa dibaca.",
 "The bot asked": "Bot bertanya", "The bot's question wasn't recorded.": "Pertanyaan bot tidak tercatat.",
 "This task changed elsewhere. Board refreshed.": "Tugas ini sudah berubah di tempat lain. Papan disegarkan.",
 "Unblocked, bot hasn't picked it up · %@": "Sudah dibuka, bot belum mengambil · %@",
 "Write an answer first.": "Tulis jawaban dulu.", "Your answer": "Jawabanmu",
})
# v1.3 T57 queue (BRIEF-DESAIN-v1.3 D-33..D-35, B3)
ID |= {" · it waits here when every worker is full": " · antre di sini kalau semua worker penuh", "#": "#",
       "%lld in queue": "%lld di antrean", "%lld of %lld jobs": "%lld dari %lld job", "%lld waiting": "%lld menunggu",
       "+ %lld more running · queue in Overview": "+ %lld lainnya berjalan · antrean di Ringkasan",
       "A job that waits longer does not run and is listed as Expired. With no queue, a job runs on this Mac when every worker is full.":
         "Job yang menunggu lebih lama tidak dijalankan dan tercatat Kedaluwarsa. Tanpa antre, job jalan di Mac ini saat semua worker penuh.",
       "Expired": "Kedaluwarsa", "Expired %@": "Kedaluwarsa %@", "Expired · not run": "Kedaluwarsa · tidak dijalankan",
       "Job expired: %@": "Job kedaluwarsa: %@", "Locked · waiting for password": "Terkunci · menunggu sandi",
       "No jobs waiting.": "Tidak ada job yang menunggu.", "No queue": "Tanpa antre", "Not run: waited %@": "Tidak jalan: menunggu %@",
       "Not taking jobs": "Tidak menerima job", "Queue": "Antrean", "Queue in Overview": "Antrean di Ringkasan",
       "Run it again, or raise the wait limit or jobs at once in Settings.": "Jalankan ulang, atau naikkan batas tunggu atau job sekaligus di Pengaturan.",
       "Since": "Sejak", "Wait at most": "Tunggu paling lama", "Waited": "Antre", "Waiting": "Menunggu", "Waiting for": "Menunggu worker",
       "Waiting for a slot": "Menunggu giliran", "Waiting for password": "Menunggu sandi", "full": "penuh",
       "not run after %lld min": "tidak dijalankan sesudah %lld mnt", "oldest first": "yang paling lama di atas",
       "up to %lld per worker": "maks %lld per worker", "waited %@ for %@": "menunggu %@ untuk %@"}
# v1.3 T46 quota (BRIEF-DESAIN-v1.3 D-20..D-30, B3)
ID |= {"Quota": "Kuota", "Model quota": "Kuota model",
       "Read every %lld min": "Dibaca tiap %lld mnt",
       "5 hours": "5 jam", "7 days": "7 hari", "%lld hours": "%lld jam", "%lld d": "%lld hari", "%lld d %lld h": "%lld hari %lld j",
       "%lld%% left": "sisa %lld%%", "%lld percent left": "sisa %lld persen", "Used up": "Habis", "Almost used up": "Hampir habis",
       "Needs login": "Perlu login", "Needs Keychain access": "Perlu izin Keychain", "Read failed %@": "Gagal dibaca %@",
       "Old data · %@": "Data lama · %@", "Reading…": "Membaca…", "resets %@": "reset %@", "in %@": "%@ lagi", "read %@": "dibaca %@",
       "Credit balance %@": "Saldo kredit %@", "Allow Keychain…": "Izinkan Keychain…",
       "%@ cannot be used until %@.": "%@ tidak bisa dipakai sampai %@.",
       "Open %@ CLI once on %@. Sidekick reads again by itself within %lld min.": "Buka %@ CLI sekali di %@. Sidekick membaca lagi sendiri dalam %lld mnt.",
       "The Claude Code login on this Mac is in the Keychain. macOS asks once; Sidekick only reads the quota.": "Login Claude Code di Mac ini ada di Keychain. macOS bertanya sekali; Sidekick hanya membaca kuota.",
       "The login is in the Keychain of %@. Allow it from Sidekick on that Mac.": "Login ada di Keychain %@. Izinkan dari Sidekick di Mac itu.",
       "Timed out.": "Waktu habis.", "Network.": "Jaringan.", "Answer shape changed.": "Bentuk jawaban berubah.",
       "Numbers from %@.": "Angka dari %@.", "Trying again %@.": "Dicoba lagi %@.",
       "Log in to Claude Code or Codex on this Mac and its quota shows up here.": "Login Claude Code atau Codex di Mac ini, kuotanya muncul di sini.",
       "Log in to Claude Code or Codex on %@ and its quota shows up here.": "Login Claude Code atau Codex di %@, kuotanya muncul di sini.",
       "No quota data yet. The first read runs within %lld min.": "Belum ada data kuota. Pembacaan pertama dalam %lld mnt.",
       "Quota reading is off. Turn it on in Settings.": "Pembacaan kuota dimatikan. Nyalakan di Pengaturan.",
       "Same numbers as %@, see above.": "Angka sama dengan %@, lihat di atas.",
       "Read only. Not the same as 9router usage on the Board, which counts today's requests.": "Hanya-baca. Bukan Pemakaian 9router di Papan; itu hitungan request hari ini.",
       "This Mac": "Mac ini", "this Mac": "Mac ini", "This Mac is a worker · %@": "Mac ini adalah worker · %@", "Locked since %@": "Terkunci sejak %@",
       "1 source to look at": "1 sumber perlu dilihat", "%lld sources to look at": "%lld sumber perlu dilihat", "%@, %lld to look at": "%@, %lld perlu dilihat",
       "1 thing to look at": "1 hal perlu dilihat", "%lld things to look at": "%lld hal perlu dilihat",
       "%@ on %@: %lld%% left in the %@ window": "%@ di %@: sisa %lld%% di jendela %@", "Resets %@.": "Reset %@.",
       "%@ on %@ needs login": "%@ di %@ perlu login", "Open %@ CLI once on %@.": "Buka %@ CLI sekali di %@.",
       "%@ has been at its password screen since %@": "%@ menunggu di layar sandi sejak %@",
       "Type the password on the %@. Sidekick reconnects by itself.": "Ketik sandi di %@. Sidekick tersambung lagi sendiri.",
       "Read quota automatically": "Baca kuota otomatis", "Read every": "Baca tiap", "Flag when left is below": "Tandai bila sisa di bawah",
       "Sources not to read": "Sumber yang tidak dibaca", "Use codex, claude or openrouter.": "Pakai codex, claude, atau openrouter.",
       "Read from the Claude Code and Codex logins on each Mac. One limit flags the screen and sends Telegram; 0 turns both off.":
         "Dibaca dari login Claude Code dan Codex di tiap Mac. Satu batas menandai layar dan mengirim Telegram; 0 mematikan keduanya."}
# v1.3 T51 workers (BRIEF-DESAIN-v1.3 D-28, D-30, B1, B2, C-1..C-7)
ID |= {"stats.ok": "Berhasil", "setting.off": "Mati", " and ": " dan ", "%@ · host %@": "%@ · host %@", "%@ · same as host": "%@ · sama dengan host", "%@. See Workers.": "%@. Lihat Worker.",
       "%@: %lld items to look at": "%@: %lld butir perlu dilihat", "%@: 1 item to look at": "%@: 1 butir perlu dilihat", "%lld cores": "%lld inti",
       "%lld items to look at": "%lld butir perlu dilihat", "1 item to look at": "1 butir perlu dilihat",
       "%lld jobs, %lld OK, %lld failed, job time on worker %@": "%lld job, %lld berhasil, %lld gagal, durasi job di worker %@",
       "%lld workers to look at": "%lld worker perlu dilihat", "1 worker to look at": "1 worker perlu dilihat",
       "A macOS setting keeps this Mac awake (SleepDisabled 1)": "Setelan macOS menahan tidur (SleepDisabled 1)", "Allowed": "Diizinkan",
       "Automatic macOS updates are on": "Update otomatis macOS menyala", "Automatic updates": "Update otomatis", "Awake": "Terjaga", "Battery": "Baterai",
       "Battery: %lld%%, not plugged in": "Baterai: %lld%%, tidak dicolok", "Check History for cut-off jobs.": "Cek Riwayat untuk job yang terputus.",
       "Check macOS updates": "Periksa update macOS", "Check macOS updates on %@": "Periksa update macOS di %@", "Claude Code login in the Keychain": "Login Claude Code di Keychain",
       "Clean runs by itself once the worker has no job.": "Clean jalan sendiri begitu worker tanpa job.", "Close the update list": "Tutup daftar update",
       "Disk: %@ free, limit %lld GB": "Disk: sisa %@, batas %lld GB", "Health check failed": "Pemeriksaan kesehatan gagal", "Healthy": "Sehat", "Heat": "Suhu",
       "Heat: macOS is slowing the CPU": "Suhu: macOS memperlambat CPU", "Hours per day": "Jam per hari", "Job time on worker": "Durasi job di worker",
       "Job time on worker = total run time of jobs that ran on that worker. Waiting in the queue is not counted.": "Durasi job di worker = jumlah lama job yang jalan di worker itu. Waktu antre tidak dihitung.",
       "Jobs": "Job", "Jobs at once": "Job sekaligus",
       "Keeps this Mac from sleeping while Sidekick runs and it is plugged in. On battery it sleeps as usual.": "Mac ini tidak tidur selama Sidekick jalan dan dicolok. Saat memakai baterai, tidur seperti biasa.",
       "Last restart": "Restart terakhir", "Lists macOS updates. Sidekick installs nothing.": "Menampilkan update macOS. Sidekick tidak memasang apa pun.",
       "Load": "Beban", "Longest job": "Job terlama", "May sleep": "Boleh tidur",
       "Needed to read the Claude quota on this Mac. Sidekick only reads it.": "Perlu untuk membaca kuota Claude di Mac ini. Sidekick hanya membacanya.",
       "No battery": "Tanpa baterai", "No health data yet. The first check runs within 5 min.": "Belum ada data kesehatan. Pemeriksaan pertama dalam 5 mnt.",
       "No jobs on this worker in that range yet.": "Belum ada job di worker ini dalam rentang itu.", "No updates.": "Tidak ada update.",
       "No workers yet. Add one in Settings.": "Belum ada worker. Tambahkan di Pengaturan.", "Normal": "Normal", "Not installed": "Tidak terpasang",
       "Not reachable since %@": "Tak terjangkau sejak %@",
       "Now the host only sees the macOS slowdown signal for this Mac. With the reader it also sees heat level and CPU power. macOS asks for an admin password once.":
         "Sekarang host hanya melihat tanda perlambatan macOS untuk Mac ini. Dengan pembaca suhu, host juga melihat tingkat suhu dan daya CPU. macOS meminta sandi admin sekali.",
       "On": "Nyala", "Open System Settings on %@": "Buka Pengaturan Sistem di %@", "Opens Screen Sharing to that Mac.": "Membuka Berbagi Layar ke Mac itu.",
       "Plug in %@ or new jobs may stop when it sleeps.": "Colokkan %@, kalau tidak job baru bisa berhenti saat ia tidur.",
       "Read from the macOS slowdown signal, not a temperature reader. Turn the reader on in Sidekick on %@.": "Dibaca dari tanda perlambatan macOS, bukan pembaca suhu. Aktifkan pembaca di Sidekick pada %@.",
       "Read from the temperature reader. Give it room to cool or move heavy jobs elsewhere.": "Dibaca dari pembaca suhu. Beri ruang agar dingin atau pindahkan job berat.",
       "Restarted at %@, connected again": "Restart %@, sudah tersambung lagi", "Sidekick app": "App Sidekick", "Sidekick app %@, host has %@": "App Sidekick %@, host sudah %@",
       "Sidekick does not install updates. Install them on %@; a restart stops at the FileVault password there.": "Sidekick tidak memasang update. Pasang di %@; restart akan berhenti di sandi FileVault di sana.",
       "Sleeps when the lid closes": "Tidur bila lid ditutup", "Slowed down": "Diperlambat", "Stay awake on power": "Tetap bangun saat dicolok", "Stays awake": "Tetap bangun",
       "Stays awake on power": "Tetap bangun saat dicolok", "Temperature reading": "Pembacaan suhu", "This Mac as a worker": "Mac ini sebagai worker",
       "This account name cannot go in a sudo rule.": "Nama akun ini tidak bisa masuk aturan sudo.", "Tried again within 5 min.": "Dicoba lagi dalam 5 mnt.",
       "Try again to reach %@": "Coba lagi menjangkau %@", "Turn it off on %@: sudo pmset -a disablesleep 0": "Matikan di %@: sudo pmset -a disablesleep 0",
       "Turn on temperature reading…": "Aktifkan pembacaan suhu…", "Type the password on the %@. Until then new jobs go to other workers.": "Ketik sandi di %@. Sampai itu, job baru ke worker lain.",
       "Unavailable: no health data yet.": "Tidak tersedia: belum ada data kesehatan.", "Unavailable: the worker is locked.": "Tidak tersedia: worker terkunci.",
       "Unavailable: the worker is lost.": "Tidak tersedia: worker putus.", "Unavailable: the worker is off.": "Tidak tersedia: worker dimatikan.",
       "Update the app once the worker has no job.": "Perbarui app begitu worker tanpa job.", "Updates for %@": "Update untuk %@",
       "Waiting at the password screen since %@": "Menunggu di layar sandi sejak %@", "Waiting for its password": "Menunggu sandi", "Worker statistics": "Statistik worker",
       "Works while the worker has no job. Now %lld jobs running.": "Bisa saat worker tanpa job. Sekarang %lld job berjalan.",
       "Works while the worker has no job. Now 1 job running.": "Bisa saat worker tanpa job. Sekarang 1 job berjalan.",
       "a restart": "restart", "a sleep setting": "setelan tidur", "an older app": "app lama", "as far back as the history goes": "sejauh isi riwayat",
       "automatic macOS updates": "update otomatis macOS", "battery": "baterai", "checked %@": "dicek %@", "data from %@": "data dari %@", "disk": "disk", "heat": "suhu",
       "limit %lld GB": "batas %lld GB", "macOS asks for an admin password once.": "macOS meminta sandi admin sekali.",
       "macOS can restart by itself and stop at the FileVault password. Turn it off in System Settings on %@.": "macOS bisa restart sendiri lalu berhenti di sandi FileVault. Matikan di Pengaturan Sistem pada %@.",
       "needs restart": "perlu restart", "on battery": "pakai baterai", "over the limit": "lewat batas", "plugged in": "dicolok", "read after the password": "terbaca sesudah sandi",
       "setting off or app closed": "setelan mati atau app tutup", "sleeps when idle": "tidur saat diam", "source: macOS signal": "sumber: tanda macOS",
       "source: temperature reader": "sumber: pembaca suhu", "today %@": "hari ini %@"}
# v1.3 K25 worker sleep (working names of PRD K25 until DBD D-36) and T52 app push (brief D-30 words)
ID |= {"Stay awake while a worker": "Tahan tetap bangun saat jadi worker", "Automatic": "Otomatis",
       "Automatic: macOS does not sleep, even with the lid closed or on battery, while the host has this Mac switched on as a worker. Back to normal when it is switched off, when Sidekick quits, or below 20% battery.":
         "Otomatis: macOS tidak tidur, juga saat lid ditutup atau pakai baterai, selama host menyalakan Mac ini sebagai worker. Kembali normal saat dimatikan, saat Sidekick ditutup, atau baterai di bawah 20%.",
       "Not working yet: the sudo rule is not installed. Until then this Mac sleeps when the lid closes.": "Belum bekerja: aturan sudo belum dipasang. Sampai itu, Mac ini tidur saat lid ditutup.",
       "Install sleep rule…": "Pasang aturan tidur…", "Sleep rule": "Aturan tidur",
       "Installs one sudo rule that lets Sidekick run only “pmset -a disablesleep 0” and “… 1” without a password. macOS asks for an admin password once. To remove it: sudo rm /etc/sudoers.d/sidekick-awake":
         "Memasang satu aturan sudo yang hanya mengizinkan Sidekick menjalankan “pmset -a disablesleep 0” dan “… 1” tanpa sandi. macOS meminta sandi admin sekali. Mencabutnya: sudo rm /etc/sudoers.d/sidekick-awake",
       "Sidekick could not read the sudo rule for this account.": "Sidekick tidak bisa membaca aturan sudo untuk akun ini.",
       "Sleep turned off by Sidekick while it is a worker": "Tidur dimatikan Sidekick selama jadi worker",
       "Back on when you switch %@ off, when Sidekick quits there, or below 20%% battery.": "Kembali menyala saat %@ dimatikan, saat Sidekick di sana ditutup, atau baterai di bawah 20%%.",
       "Stays awake, lid closed too": "Bangun meski lid ditutup", "by Sidekick": "oleh Sidekick", "outside Sidekick": "di luar Sidekick",
       "Update app to %@…": "Perbarui app ke %@…", "Update app": "Perbarui app", "Update the Sidekick app on %@?": "Perbarui app Sidekick di %@?",
       "Version %@ is replaced by %@ from this Mac. The old app is kept next to it, so you can go back.": "Versi %@ diganti %@ dari Mac ini. App lama disimpan di sampingnya, jadi bisa kembali.",
       "Copies the Sidekick app from this Mac to %@. The old app is kept next to it.": "Menyalin app Sidekick dari Mac ini ke %@. App lama disimpan di sampingnya.",
       "Sidekick app on %@ updated to %@.": "App Sidekick di %@ diperbarui ke %@.",
       "Opens Software Update in System Settings on that Mac's screen.": "Membuka Pembaruan Perangkat Lunak di Pengaturan Sistem pada layar Mac itu."}
# v1.3 review D (B-4 adjective window in a sentence, B-8 PUEBI comma before "dan" in a list of 3+)
ID |= {"5-hour": "5 jam", "7-day": "7 hari", "%lld-hour": "%lld jam", "list.and3": ", dan "}
# v1.3.1 About panel (README §Credits/§Built with)
ID |= {"About Sidekick": "Tentang Sidekick", "Made by Bruno + @Air_Buddy": "Dibuat oleh Bruno + @Air_Buddy",
       "Built with Hermes Agent": "Dibangun dengan Hermes Agent"}
# v1.3.3 S20 update (AFD §19-§21; maintainer's words until D-37, K29). "Periksa Pembaruan…" = K28; the worker card's
# macOS button stays "Periksa update".
ID |= {"Check for Updates…": "Periksa Pembaruan…", "%@ available": "%@ tersedia", "Check for Updates, Sidekick %@ available": "Periksa Pembaruan, Sidekick %@ tersedia",
       "A Sidekick update is available": "Ada pembaruan Sidekick", "All releases": "Semua rilis", "Sidekick updates": "Pembaruan Sidekick",
       "App update to %@ waiting since %@: worker busy": "Pembaruan app ke %@ tertunda sejak %@: worker sibuk",
       "App update to %@ waiting since %@: worker off or locked": "Pembaruan app ke %@ tertunda sejak %@: worker mati atau terkunci",
       "Automatic app update to %@ failed": "Pembaruan app otomatis ke %@ gagal", "Automatic checks are off in Settings.": "Pemeriksaan otomatis dimatikan di Pengaturan.",
       "Check failed at %@: %@": "Gagal memeriksa pukul %@: %@", "Check for updates automatically": "Periksa pembaruan otomatis", "Check now": "Periksa sekarang",
       "Copied by itself once the worker has no job.": "Disalin sendiri begitu worker tidak punya job.", "Copied by itself when it is back.": "Disalin sendiri saat worker kembali.",
       "Copy new versions to workers": "Salin versi baru ke worker", "Download": "Unduh", "Install": "Pasang", "Install Sidekick %@?": "Pasang Sidekick %@?",
       "Installed: %@": "Terpasang: %@", "Install…": "Pasang…", "an app update": "pembaruan app", "Later": "Nanti", "Not checked yet.": "Belum pernah diperiksa.", "Release notes": "Catatan rilis",
       "One request a day to GitHub, without any of your data. Installing always waits for your click or `sidekick update`. Workers with an older app get this Mac's app once they have no job.":
         "Satu permintaan sehari ke GitHub, tanpa data Anda. Pemasangan selalu menunggu klik Anda atau `sidekick update`. Worker yang app-nya lebih lama mendapat app Mac ini begitu tidak punya job.",
       "One request a day to GitHub, without any of your data. The host copies new versions to this Mac.": "Satu permintaan sehari ke GitHub, tanpa data Anda. Host yang menyalin versi baru ke Mac ini.",
       "Sidekick %@ is available": "Sidekick %@ tersedia", "Sidekick %@ is the latest version. Checked %@.": "Sidekick %@ sudah versi terbaru. Dicek %@.",
       "Sidekick cannot replace the app on this Mac (no write access to Applications). Download the new version yourself.":
         "Sidekick tidak bisa mengganti app di Mac ini (tidak ada izin tulis ke Applications). Unduh versi baru sendiri.",
       "Sidekick is not in Applications on this Mac, so it cannot replace itself. Download the new version yourself.":
         "Sidekick tidak ada di Applications di Mac ini, jadi tidak bisa mengganti dirinya. Unduh versi baru sendiri.",
       "Sidekick quits and opens again with the new version. The current app is kept as Sidekick.app.old, so you can go back.":
         "Sidekick ditutup lalu dibuka lagi dengan versi baru. App sekarang disimpan sebagai Sidekick.app.old, jadi bisa kembali.",
       "Sidekick was updated to %@.": "Sidekick diperbarui ke %@.", "Starting…": "Memulai…",
       "The host copies this version to this Mac by itself. To install it here now: `sidekick update` in Terminal.":
         "Host menyalin versi ini ke Mac ini sendiri. Untuk memasangnya sekarang: `sidekick update` di Terminal.",
       "The sidekick CLI in your PATH runs from a git checkout and is not updated by this; run git pull there.":
         "CLI sidekick di PATH Anda jalan dari checkout git dan tidak ikut diperbarui; jalankan git pull di sana.",
       "The update was cancelled: the new app did not start. The old app is back.": "Pembaruan dibatalkan: app baru tidak mau jalan. App lama dipasang kembali.",
       "Tried again on the next round, or use Update app.": "Dicoba lagi di putaran berikut, atau pakai Perbarui app.",
       "Update cancelled. Nothing was changed.": "Pembaruan dibatalkan. Tidak ada yang diubah.",
       "Downloading Sidekick %@…": "Mengunduh Sidekick %@…", "Download is intact.": "Unduhan utuh.", "App checked.": "App sudah diperiksa.",
       "Waiting for %lld jobs to finish. Installing starts by itself after that.": "Menunggu %lld job selesai. Sesudah itu pemasangan mulai sendiri."}
# v1.3.5 T75 (AFD §23, working words; final words DBD D-39)
ID.update({
 "Automatic: while the host has this Mac switched on as a worker and it is plugged in, macOS does not sleep, even with the lid closed. On battery it sleeps as usual, except while a job runs here. Back to normal when it is switched off, when Sidekick quits, or below 20% battery.":
   "Otomatis: selama host menyalakan Mac ini sebagai worker dan Mac ini dicolok, macOS tidak tidur, juga saat lid ditutup. Di baterai ia tidur seperti biasa, kecuali selama ada job yang jalan di sini. Kembali normal saat dimatikan, saat Sidekick ditutup, atau baterai di bawah 20%.",
 "by Sidekick, plugged in": "oleh Sidekick, dicolok", "by Sidekick, job on battery": "oleh Sidekick, job di baterai",
 "Sleeps as usual": "Tidur seperti biasa", "on battery, no job": "pakai baterai, tanpa job",
 "Awake while the job runs": "Bangun selama ada job", "may sleep if the lid closes": "mungkin tidur bila lid ditutup",
 "Last seen on battery with no job, so it may be asleep.": "Terakhir terlihat pakai baterai tanpa job, mungkin sedang tidur.",
 "Not mounted on %@ (vpn path)": "Tidak di-mount di %@ (jalur vpn)", "Not mounted (vpn path)": "Tidak di-mount (jalur vpn)",
 "Left of each window: green above 70%, yellow 30 to 70%, red below 30%.": "Sisa jatah: hijau di atas 70%, kuning 30 sampai 70%, merah di bawah 30%.",
 "Warning icon below %lld%%.": "Ikon peringatan di bawah %lld%%.", "Warning icon off.": "Ikon peringatan mati.",
})
# v1.4 S21/S22 (DBD §21 D-40..D-42, words from the designer's spec 08-12)
ID |= {"Machines": "Mesin", "main Mac": "Mac utama", "Memory free": "RAM bebas", "no numbers": "tanpa angka",
       "worker · switched off": "worker · dimatikan", "Unreachable": "Tak terjangkau", "Unreachable since %@": "Tak terjangkau sejak %@",
       "No agent working": "Tidak ada agen yang kerja", "1 agent working": "1 agen sedang kerja", "%lld agents working": "%lld agen sedang kerja",
       "No Sidekick jobs": "Tidak ada job Sidekick", " · auto": " · otomatis",
       "+1 more job in the Working column": "+1 job lagi di kolom Sedang kerja", "+%lld more jobs in the Working column": "+%lld job lagi di kolom Sedang kerja",
       "Machine data from %@ · %lld min ago": "Data mesin pukul %@ · %lld mnt lalu", "Reading machines…": "Membaca mesin…",
       "Heavy work outside Sidekick": "Kerja berat di luar Sidekick", "%@ cores · since %@": "%@ inti · sejak %@",
       "No heavy work outside Sidekick.": "Tidak ada kerja berat di luar Sidekick.",
       "Background report stopped: heavy work is not marked.": "Laporan latar mati: kerja berat tidak ditandai.",
       "and 1 other program: %@": "dan 1 program lain: %@", "and %lld other programs: %@": "dan %lld program lain: %@",
       "%@ as worker": "%@ sebagai worker",
       "Heavy work on the main Mac: %@, %@ cores, not through Sidekick.": "Kerja berat di Mac utama: %@, %@ inti, tidak lewat Sidekick.",
       "Board from the main Mac at %@": "Papan dari Mac utama pukul %@", "Board from the main Mac at %@ · %lld min ago": "Papan dari Mac utama pukul %@ · %lld mnt lalu",
       "Read only on this worker. Answer cards and switch workers on the main Mac (%@).": "Hanya-baca di worker ini. Jawab kartu dan saklar worker dari Mac utama (%@).",
       "This copy is cut short: some cards were not sent. Column counts only include cards that arrived; the full board is on the main Mac.":
         "Salinan ini terpotong: sebagian kartu tidak ikut terkirim. Angka kolom hanya menghitung kartu yang sampai; papan lengkap ada di Mac utama.",
       "No board from the main Mac yet.": "Belum ada papan dari Mac utama.",
       "Read only on this worker. Answer cards and switch workers on the main Mac.": "Hanya-baca di worker ini. Jawab kartu dan saklar worker dari Mac utama.",
       "The board arrives once the main Mac reaches this Mac. An older main Mac version or a ": "Papan datang begitu Mac utama menjangkau Mac ini. Mac utama versi lama atau setelan ",
       " setting that is off sends no board.": " yang mati tidak mengirim papan."}
# English plurals: "1 job running", not "1 jobs running".
PLURAL_EN = {"%lld sources read": ("%lld source read", "%lld sources read"), "%lld tools missing": ("%lld tool missing", "%lld tools missing"), "%lld missing": ("%lld missing", "%lld missing"), "%lld jobs running": ("%lld job running", "%lld jobs running"), "Sidekick, %@, %lld jobs": ("Sidekick, %@, %lld job", "Sidekick, %@, %lld jobs"),
             "Waiting for %lld jobs to finish. Installing starts by itself after that.": ("Waiting for %lld job to finish. Installing starts by itself after that.", "Waiting for %lld jobs to finish. Installing starts by itself after that.")}
# v1.4 T104 "Open on phone" sheet (DBD D-45, words from the designer's spec SPEK-RUPA-buka-di-hp 08-12)
ID |= {"Phone page": "Halaman HP", "Open on phone": "Buka di HP", "On your tailnet: %@": "Aktif di tailnet: %@",
       "Not on your tailnet yet.": "Belum aktif di tailnet.", "Open the board on your phone": "Buka papan di HP",
       "For a phone signed in to the same Tailscale account as this Mac.": "Untuk HP yang masuk ke akun Tailscale yang sama dengan Mac ini.",
       "Turn on Tailscale on the phone, same account.": "Nyalakan Tailscale di HP, akun yang sama.",
       "Point the Camera at this code and tap the link.": "Arahkan Kamera ke kode ini, lalu ketuk tautannya.",
       "Sign in with this Mac's account name and password.": "Masuk dengan nama akun dan sandi Mac ini.",
       "Sign-in is off, so the page is read only. To answer cards from the phone, turn on \"Sign in on the web page\" in this section.":
         "Login mati, jadi halaman hanya-baca. Untuk menjawab kartu dari HP, nyalakan \"Masuk di halaman web\" di bagian ini.",
       "Or type this address in Safari or Chrome": "Atau ketik alamat ini di Safari atau Chrome", "Copy address": "Salin alamat",
       "The phone address isn't on yet. Run this once in Terminal on this Mac:": "Alamat HP belum aktif. Jalankan perintah ini sekali di Terminal Mac ini:",
       "The first time, Tailscale may print a link to turn on HTTPS for your tailnet. Approve it, then run the command again.":
         "Pertama kali, Tailscale bisa menampilkan tautan untuk menyalakan HTTPS di tailnet. Setujui, lalu jalankan perintahnya lagi.",
       "Tailscale isn't running on this Mac.": "Tailscale belum jalan di Mac ini.",
       "Open the Tailscale app and sign in, then check again. No Tailscale yet? Get it from tailscale.com/download.":
         "Buka app Tailscale dan masuk, lalu periksa lagi. Belum punya Tailscale? Unduh di tailscale.com/download.",
       "The phone page only answers while the background report runs. Install it, then check again.":
         "Halaman HP hanya menjawab selama laporan latar jalan. Pasang laporan latar, lalu periksa lagi.",
       "QR code for the phone page: %@": "Kode QR halaman HP: %@", "Done": "Selesai"}
# v1.4 U128: the long-session hint on the host board (counts only, no message text).
ID |= {"Long Hermes sessions": "Sesi Hermes panjang", "%lld messages": "%lld pesan",
       "Big by stored message count, not a measure of the model's context.":
         "Besar menurut jumlah pesan tersimpan, bukan ukuran konteks model.",
       "Group": "Grup", "Private chat": "Chat pribadi"}
# v1.4 U129/U130: go back to the older app; login item fallback for ad-hoc signed builds.
ID |= {"Back to the old version…": "Kembali ke versi lama…",
       "Go back to the old Sidekick?": "Kembali ke Sidekick versi lama?", "Go back": "Kembali",
       "Sidekick quits and opens again with the older version. The newer app is removed.":
         "Sidekick ditutup lalu dibuka lagi dengan versi lama. App yang lebih baru dihapus.",
       "Going back…": "Sedang kembali…",
       "macOS refused the login item, so Sidekick registered a login agent instead.":
         "macOS menolak item login, jadi Sidekick mendaftarkan agen login sebagai gantinya."}
# v1.4.3 U141: busy sub-agents on a Hermes chat card.
ID |= {"%lld sub-agents": "%lld sub-agent"}
PLURAL_EN |= {"%lld sub-agents": ("%lld sub-agent", "%lld sub-agents")}
d = json.loads(P.read_text())
missing = []
for k, v in d["strings"].items():
    if k not in ID: missing.append(k); continue
    loc = v.setdefault("localizations", {})
    loc["id"] = {"stringUnit": {"state": "translated", "value": ID[k]}}
    if k in PLURAL_EN:
        one, other = PLURAL_EN[k]
        loc["en"] = {"variations": {"plural": {"one": {"stringUnit": {"state": "translated", "value": one}},
                                               "other": {"stringUnit": {"state": "translated", "value": other}}}}}
P.write_text(json.dumps(d, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
if missing: print("untranslated:", *missing, sep="\n  "); sys.exit(1)
print(f"ok {len(d['strings'])} strings, id complete")
