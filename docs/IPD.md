# IPD — Sidekick

- Pemilik: pemilik proyek · Penyusun & pelaksana: maintainer · Desain: desainer · Versi 0.1 · 2026-11-27 · Status: **draft**
- Disusun bersama agen LLM (Claude Opus 5.5).
- Gerbang: implementasi T2+ mulai setelah pemilik menyetujui enam dokumen ini; T5 setelah DBD [DESAINER] terisi.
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
| T9 | Ganti SwiftBar di Mac mini & MacBook dengan Sidekick | — | T7a (build lokal; pasang ulang sesudah T8) | maintainer | **berjalan 28-11**: Mac mini selesai (app di /Applications, buka saat login ON, saklar off→on dari menu mengubah `check`, job uji tampil di menu lalu masuk Riwayat); MacBook: app + config worker terpasang, menunggu pemilik menyalakan buka saat login (perlu klik GUI). Perbaikan: job berjalan kini punya `startedAt` (BSD §2), sebelumnya menu menampilkan "CLI is not answering" selama ada job | SwiftBar dilepas; status sama |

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
