# BSD — Sidekick

- Pemilik: pemilik proyek · Penyusun: maintainer · Versi 0.1 · 2026-11-27 · Status: **draft**
- Disusun bersama agen LLM (Claude Opus 5.5).

## 0. Tanpa backend
Sidekick tidak punya server, database, atau akun. Semua data lokal di Mac pengguna, berupa berkas teks. Kontrak
"backend" = antarmuka CLI `sidekick` dan tiga berkas di bawah.

Lokasi: `~/Library/Application Support/Sidekick/` (bisa diganti env `SIDEKICK_HOME`).

## 1. `config.json` (ditulis app S6/S7, dibaca CLI)
| Field | Tipe | Wajib | Contoh | Catatan |
|---|---|---|---|---|
| `version` | int | ya | 1 | skema |
| `role` | `"host"`\|`"worker"` | ya | `"host"` | |
| `workers[]` | array | ya (host) | | satu objek per worker; urutan = prioritas saat beban sama |
| `workers[].name` | string `[a-z0-9-]` | ya | `"macbook"` | unik; dipakai `--on` |
| `workers[].kind` | string | tidak | `"MacBook Pro"` | ikon & diagram |
| `workers[].tags` | string[] | tidak | `["render"]` | R18 |
| `workers[].cable` / `.lan` / `.vpn` | string | `.lan` ya | `"macbook-lan"` | alias `~/.ssh/config` |
| `workers[].cableHostOverride` | string\|null | tidak | `"<cable-ip>"` | hasil R14 |
| `dataRoot` | path | ya | `"/Volumes/Work"` | R12 |
| `share.url` | string | tidak | `"smb://host.local/Work"` | mount worker |
| `forwardPorts` | int[] | tidak | `[20128]` | R4 |
| `pollSeconds` | int 10–300 | ya | 30 | |
| `tools.exclude` | string[] | tidak | `["docker","nginx"]` | R10 |
| `notify.longJobSeconds` | int | ya | 60 | R9 |
Validasi: CLI menolak config host tanpa minimal satu worker ber-`lan`, nama worker ganda, atau tanpa `dataRoot`; path dinormalisasi `realpath`.
Tidak ada rahasia di berkas ini (TRD §4).

## 2. `state/switch` dan keluaran `sidekick status --json`
- `state/switch/<nama>`: per worker, satu baris `on`|`off`, + baris kedua alasan (`manual`|`unreachable <iso8601>`).
- `status --json`:
```json
{"ts":"2026-11-27T13:45:00+08:00",
 "workers":[{"name":"macbook","kind":"MacBook Pro","switch":"on","reason":null,"path":"cable",
   "ssd":true,"ports":{"20128":200},"load":2.09,"memFreePct":72,"diskFree":"54Gi","busy":true}],
 "jobs":[{"id":"…","cmd":"npx hyperframes render .","dir":"…","startedAt":"…","machine":"macbook"}]}
```

## 3. `state/jobs.jsonl` (riwayat, R8)
Satu objek per baris; dua baris per job (mulai, selesai) dengan `id` sama — app menggabungkan.
| Field | Tipe | Catatan |
|---|---|---|
| `id` | string (uuid v4) | |
| `event` | `"start"`\|`"end"` | |
| `ts` | ISO 8601 dengan zona | |
| `cmd` | string | apa adanya; README memperingatkan rahasia di argumen |
| `dir` | path | folder sumber |
| `machine` | nama worker \| `"host"` | tempat jalan |
| `pick` | string | alasan pilihan: `on`, `tag:<t>`, `idle-load`, `all-busy`, `all-off` |
| `fallback` | bool | `true` bila seharusnya worker tapi jalan di host |
| `exit` | int\|null | hanya di `end` |
| `durationMs` | int\|null | hanya di `end` |
| `status` | `"ok"`\|`"failed"`\|`"interrupted"`\|`"pull-failed"` | hanya di `end` |
Retensi: CLI memangkas ke 1000 job terakhir saat berkas > 1 MB. Ditulis dengan `>>` satu baris (atomik untuk baris
< PIPE_BUF).

## 4. Kontrak CLI
| Perintah | Keluaran | Kode keluar |
|---|---|---|
| `sidekick run [--on <nama>] [--tag <t>] <cmd…>` | stdout/stderr perintah | kode perintah; 3 = di luar `dataRoot`; 2 = salah pakai |
| `sidekick switch <nama> on\|off` | `macbook: on` | 0; 2 nama tak dikenal |
| `sidekick check [<nama>]` | satu baris per worker, mis. `macbook on cable` | 0 bila ≥1 on, 1 semua off |
| `sidekick status --json` | §2 | 0 |
| `sidekick tools [sync] [--json] [<nama>]` | selisih per worker per kategori; `--json` = `{"workers":[{"name","state","missing":{brew,cask,npm,uv}\|null}]}` (null = off/tak terjangkau) | 0 |
| `sidekick config set < baru.json` | `saved <path>` | 0; 2 config tidak sah (berkas lama tidak disentuh). Tulis `config.json.baru`, validasi = aturan §1, salin lama ke `config.json.bak`, `mv` atomik. Satu-satunya jalan app menulis config (S6/S7) |
| `sidekick ssh-test <alias>` | `{"alias","ok","error","fix"}`, ssh BatchMode, tanpa config | 0 tersambung, 1 gagal (fix `(user) …` dari pesan ssh) |
| `SIDEKICK_CONFIG=<berkas> sidekick doctor --json` | doctor membaca draf, bukan config tersimpan (S7 sebelum simpan) | 0/1 |
| `sidekick find-cable <nama>` | HostName baru | 0 ketemu, 1 tidak |

## 5. Migrasi
- Dari skrip lama pemilik (kirim job, saklar, samakan alat): pembungkus tipis memanggil `sidekick` dengan argumen
  sama; berkas status saklar lama dibaca sekali sebagai nilai awal `state/switch/<nama>`.
- Skema naik versi → CLI menulis `config.json.bak-v<n>` sebelum mengubah.
