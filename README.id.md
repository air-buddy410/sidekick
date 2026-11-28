# Sidekick

[English](README.md)

Sidekick membuat satu Mac (host) bisa menyerahkan kerja berat yang aman diulang ke satu sampai tiga Mac lain
(worker) di meja yang sama. Render, build, atau ekspor jalan di worker yang paling longgar, lalu hasilnya kembali ke
folder yang sama. Kalau semua worker mati, sibuk, atau tak terjangkau, job jalan di host, jadi tidak ada yang
menunggu laptop yang sedang dibawa pergi.

Isinya dua bagian:

- `sidekick`, satu skrip bash untuk mengirim job, menyimpan riwayat, dan memeriksa penyiapan. Dipakai agen dan skrip.
- Sidekick.app, app menu bar yang menampilkan jalur tiap worker (Thunderbolt, LAN, atau VPN), drive bersama, port
  yang diteruskan, beban, dan job yang berjalan, dengan saklar per worker.

![Panel menu bar dengan tiga worker (data demo)](docs/screenshots/menu.png)

![Jendela Ringkasan (data demo)](docs/screenshots/overview.png)

Tangkapan layar diambil dari mode demo app (`-demo 3w-normal`), bukan dari penyiapan nyata.

## Status

Versi 0.1. CLI sudah dipakai setiap hari pada pasangan dua Mac. App punya menu bar, ringkasan, riwayat, alat,
pengaturan, penyiapan pertama, dan buka saat login. Unduh dari
[Releases](https://github.com/air-buddy410/sidekick/releases/latest) (zip atau dmg, Apple silicon) atau bangun dari
sumber seperti di bawah.

## Syarat

- macOS 14 atau lebih baru di setiap Mac, Apple silicon. `sidekick doctor` dan `sidekick mcp` butuh macOS 15 atau
  lebih baru (memakai `/usr/bin/jq`).
- Remote Login menyala di setiap worker (System Settings → General → Sharing → Remote Login).
- Kunci ssh di host yang bisa masuk ke tiap worker tanpa sandi.
- Folder proyek (`dataRoot`) ada di drive yang terjangkau worker, biasanya share SMB dari host.
- Untuk membangun app: Xcode 27 atau lebih baru (compiler Swift di Xcode 26.6 crash pada kode ini).

## Pasang

### Lewat agen

Minta Claude Code, Codex, atau Gemini CLI di host mengikuti [INSTALL-AGENT.md](INSTALL-AGENT.md). Agen berhenti di
langkah yang butuh sandi atau klik di System Settings, dan `sidekick doctor` memastikan hasilnya.

### Unduh

Ambil `Sidekick-<versi>.dmg` atau `.zip` dari [Releases](https://github.com/air-buddy410/sidekick/releases/latest),
cocokkan dengan `SHA256SUMS`, lalu seret Sidekick.app ke Applications. App membawa salinan CLI sendiri di
`Sidekick.app/Contents/Resources/sidekick`; tautkan kalau mau memakai `sidekick` di shell:
`ln -sf /Applications/Sidekick.app/Contents/Resources/sidekick ~/.local/bin/sidekick`.
Unduhan ini tidak dinotarisasi, jadi baca [Membuka app yang tidak dinotarisasi](#membuka-app-yang-tidak-dinotarisasi).

### Dari sumber

```sh
git clone https://github.com/air-buddy410/sidekick.git ~/Sidekick
mkdir -p ~/.local/bin && ln -sf ~/Sidekick/cli/sidekick ~/.local/bin/sidekick
bash ~/Sidekick/cli/tests/cli.sh          # diakhiri "all tests passed"
~/Sidekick/app/build.sh                   # membangun app/build/Sidekick.app dan menjalankan uji-dirinya
cp -R ~/Sidekick/app/build/Sidekick.app /Applications/
```

Buka Sidekick. Tanpa config, app langsung membuka jendela penyiapan: pilih Host atau Worker, tambah worker dan uji
tiap alias ssh, lalu pilih folder data dan port yang diteruskan. CLI membaca `config.json` yang sama. Rujukan field
ada di [docs/BSD.md](docs/BSD.md), dan [cli/config.example.json](cli/config.example.json) bisa jadi titik awal.

### Alias ssh

Sidekick hanya menyimpan nama alias dan tidak pernah membaca kunci. Beri tiap worker satu alias per jalur. Sidekick
mencoba kabel dulu, lalu LAN, lalu VPN.

```sshconfig
Host macbook-cable
  HostName <cable-ip>              # bridge Thunderbolt, link-local; `sidekick find-cable macbook` mencarinya lagi
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
Host macbook-lan
  HostName <worker-name>.local
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
Host macbook-vpn
  HostName <worker-vpn-ip>         # misalnya alamat Tailscale
  User <worker-user>
  IdentityFile ~/.ssh/id_ed25519
```

Jalankan `ssh-copy-id macbook-lan` sekali, lalu cek aliasnya dengan `sidekick ssh-test macbook-lan`.

### Membuka app yang tidak dinotarisasi

Build Sidekick ditandatangani ad hoc dan tidak dinotarisasi. Salinan yang kamu bangun sendiri terbuka biasa.
Salinan yang diunduh lewat browser diblokir saat pertama: coba buka sekali, lalu ke System Settings → Privacy &
Security dan klik Open Anyway. Di macOS 14 bisa juga klik kanan (Control-klik) app lalu pilih Open. Atau hapus
tanda karantina di Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Sidekick.app
```

## Pakai

```sh
cd /Volumes/Work/my-video                 # harus di dalam dataRoot, kalau tidak exit 3
sidekick run npx hyperframes render . -o out.mp4
sidekick run --on studio make             # worker tertentu
sidekick switch macbook off               # laptop dibawa pergi; job pindah ke worker lain atau host
sidekick check                            # satu baris per worker: nama, on/off, jalur
```

Perintah lain dan cara worker dipilih: [cli/README.md](cli/README.md). Riwayat menyimpan perintah apa adanya, jadi
jangan menaruh rahasia di argumen.

## Server MCP

`sidekick mcp` adalah server MCP lewat stdio dengan lima tool: `status`, `check`, `switch`, `run`, `tools`. `run`
hanya menerima folder di dalam `dataRoot` dan punya argumen `timeoutSeconds` (bawaan 600).

Claude Code:

```sh
claude mcp add sidekick -- sidekick mcp
```

Claude Desktop (`~/Library/Application Support/Claude/claude_desktop_config.json`) butuh path lengkap, karena tidak
membaca PATH shell:

```json
{ "mcpServers": { "sidekick": { "command": "/Users/<you>/.local/bin/sidekick", "args": ["mcp"] } } }
```

## Dokumen proyek

Kebutuhan, desain, dan rencana ada di [docs/](docs/): PRD, TRD, AFD, DBD, BSD, IPD.

## Lisensi

MIT, lihat [LICENSE](LICENSE).
