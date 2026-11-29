import Foundation

// Fixed data for screenshots and design review: `Sidekick -demo <scene>`. Never reads real logs (design review question #2).
// Same numbers as mockup v3 (desain/src/v3.swift): check at 14:32, SSD lost 14:30, start + running time = 14:32.
enum Demo {
  static let now = d("27T14:32:00")
  static let ssdLost = d("27T14:30:00")
  static let seenFailuresAt = d("27T09:00:00")
  static func d(_ s: String) -> Date { try! Date("2026-11-\(s)+08:00", strategy: .iso8601) }
  static let scenes = ["checking", "1w-normal", "1w-wifi", "1w-vpn", "1w-off", "1w-down", "1w-ssd", "3w-normal", "3w-masalah", "3w-ssd", "worker", "worker-empty"]

  static let root = "/Volumes/Work"
  static let host = Metrics(kind: "Mac mini", ssd: true, ports: ["20128": true], cpuPct: 41, memFreeBytes: 12_400_000_000, diskFreeBytes: 318_000_000_000)
  static func w(_ name: String, _ kind: String, _ path: String?, _ lat: Double?, cpu: Double, mem: Int64, disk: Int64, iface: String? = nil) -> Worker {
    Worker(name: name, kind: kind, switch: "on", reason: nil, since: nil, path: path, latencyMs: lat, ssd: true, ports: ["20128": true],
           cpuPct: cpu, memFreeBytes: mem, diskFreeBytes: disk, iface: iface, busy: false)
  }
  static let mbp = w("macbook", "MacBook Pro", "cable", 0.4, cpu: 23, mem: 9_800_000_000, disk: 412_000_000_000, iface: "Thunderbolt Bridge")
  static let studio = w("studio", "Mac Studio", "lan", 0.9, cpu: 61, mem: 38_200_000_000, disk: 1_200_000_000_000, iface: "Ethernet")
  static let air = w("air", "MacBook Air", "lan", 4.2, cpu: 8, mem: 5_100_000_000, disk: 96_000_000_000, iface: "Wi-Fi")

  static func off(_ x: Worker, _ reason: String, _ since: String) -> Worker {
    var x = x; x.switch = "off"; x.reason = reason; x.since = d(since)
    x.path = nil; x.latencyMs = nil; x.ssd = nil; x.ports = [:]; x.cpuPct = nil; x.memFreeBytes = nil; x.diskFreeBytes = nil
    return x
  }
  static func job(_ id: String, _ cmd: String, _ dir: String, _ start: String, _ on: String, _ label: String? = nil) -> RunningJob {
    RunningJob(id: id, cmd: cmd, dir: "\(root)/\(dir)", startedAt: d(start), machine: on, label: label, kind: "run")
  }
  static let jHF = job("j1", "npx hyperframes render .", "Video/2026-11-27-promo", "27T14:28:48", "macbook", "render promo")   // 3 min 12 s
  static let jUV = job("j2", "uv run build.py", "Brief/2026-11-27-deck", "27T14:31:19", "macbook", "build deck")             // 41 s
  static let jBL = job("j3", "blender -b scene.blend -a", "3D/2026-11-26-cabin-scene", "27T14:17:24", "studio", "render villa") // 14 min 36 s
  /// R22 live log, design data (DESAIN-V1.0 "Log render promo"); fewer than 5 lines sit at the bottom.
  static let liveLog: [String: [String]] = [
    "j1": ["Rendering frame 2140/3600", "  encoder: h264 crf 18, 30 fps", "Wrote chunk 07 (12.4 MB)",
           "warning: font fallback for 'Instrument Serif' in scene-04/title.html, using the system serif instead", "Rendering frame 2260/3600"],
    "j2": ["Building slides 12/18", "Embedding fonts", "Slide 13: image 2400×1350 resized"],
    "j3": ["Fra:118 Mem:2.1G | Rendering 64/128 samples", "Fra:118 Mem:2.1G | Denoising", "Saved: frame_0118.png",
           "Fra:119 Mem:2.1G | Syncing objects", "Fra:119 Mem:2.1G | Rendering 12/128 samples"],
  ]

  static func status(_ k: String) -> Status? {
    func s(_ ws: [Worker], _ js: [RunningJob]) -> Status {
      var ws = ws
      for i in ws.indices { ws[i].busy = js.contains { $0.machine == ws[i].name } }
      return Status(ts: now, dataRoot: root, dataFreeBytes: 1_200_000_000_000, host: host, workers: ws, jobs: js)
    }
    var ssdOff = mbp; ssdOff.ssd = false
    switch k {
    case "1w-normal": return s([mbp], [jHF, jUV])
    case "1w-wifi": var x = mbp; x.path = "lan"; x.iface = "Wi-Fi"; x.latencyMs = 4.2; return s([x], [jHF, jUV])
    case "1w-vpn": var x = mbp; x.path = "vpn"; x.iface = "Tailscale"; x.latencyMs = 38; return s([x], [jHF, jUV])
    case "1w-off":
      var j = jUV; j.machine = "host"
      return s([off(mbp, "manual", "27T14:10:00")], [j])
    case "1w-down": return s([off(mbp, "unreachable", "27T14:21:00")], [])
    case "1w-ssd": return s([ssdOff], [jHF, jUV])
    case "3w-normal": return s([mbp, studio, air], [jHF, jUV, jBL])
    case "3w-masalah": return s([mbp, off(studio, "manual", "27T13:40:00"), off(air, "unreachable", "27T14:21:00")], [jHF, jUV])
    case "3w-ssd": return s([ssdOff, studio, air], [jHF, jUV, jBL])
    case "worker", "worker-empty":   // S10: this Mac is a worker, jobs from running.json (no dir, no machine)
      let js = k == "worker" ? [jHF, jUV].map { RunningJob(id: $0.id, cmd: $0.cmd, dir: "", startedAt: $0.startedAt, machine: nil, label: $0.label) } : []
      return Status(ts: now, role: "worker", dataRoot: nil, dataFreeBytes: nil,
                    host: Metrics(kind: "MacBook Pro", ssd: true, ports: [:], cpuPct: 23, memFreeBytes: 9_800_000_000, diskFreeBytes: 412_000_000_000), workers: [], jobs: js)
    default: return nil
    }
  }

  /// Demo actions change the fixed data in memory only, so a click shows its result without touching any Mac.
  static func apply(_ args: [String], to st: Status?) -> Status? {
    guard var st, !st.isWorker, args.count >= 2, let i = st.workers.firstIndex(where: { $0.name == args[1] }) else { return st }
    switch (args[0], args.last) {
    case ("switch", "off"): st.workers[i] = off(st.workers[i], "manual", "27T14:32:00")
    case ("switch", "on"): st.workers[i] = [mbp, studio, air].first { $0.name == args[1] } ?? st.workers[i]
    case ("remount", _): st.workers[i].ssd = true
    default: break
    }
    return st
  }

  static let history: [JobRecord] = [
    r("h1", "npx hyperframes render .", "Video/2026-11-27-promo", "27T14:27:47", 133, 1, "failed", on: "macbook", label: "render promo"),
    r("h2", "uv run build.py", "Brief/2026-11-27-deck", "27T14:10:30", 46, 0, "ok", on: "host", fb: true, label: "build deck"),
    r("h3", "blender -b scene.blend -a", "3D/2026-11-26-cabin-scene", "27T13:02:00", 862, 0, "ok", on: "studio", label: "render villa"),
    r("h4", "ffmpeg -i in.mov -c:v h264 out.mp4", "Video/booth-v2", "27T12:15:00", 151, 0, "ok", on: "macbook"),
    r("h5", "python3 export_pdf.py", "Brief/2026-11-27-deck", "27T11:58:00", 9, 0, "ok", on: "macbook"),
    r("h6", "npm run build", "Dev/sidekick-site", "27T11:20:00", 37, 1, "failed", on: "macbook"),
    r("h7", "make", "/tmp/coba", "27T10:51:00", 0, 3, "rejected", on: nil),
    r("h8", "npx remotion render", "Video/reel-edukasi", "26T17:30:00", 185, 0, "ok", on: "host", fb: true),
    r("h9", "uv run ocr.py scan.pdf", "Brief/arsip-nota", "26T15:11:00", 52, 0, "ok", on: "air"),
    r("h10", "npx hyperframes render .", "Video/2026-11-26-teaser", "26T10:44:00", 291, 0, "ok", on: "macbook"),
  ]
  static func r(_ id: String, _ cmd: String, _ dir: String, _ ts: String, _ sec: Int, _ exit: Int, _ st: String,
                on: String?, fb: Bool = false, label: String? = nil) -> JobRecord {
    JobRecord(id: id, cmd: cmd, dir: dir.hasPrefix("/") ? dir : "\(root)/\(dir)", machine: on, fallback: fb,
              start: d(ts), exit: exit, durationMs: sec * 1000, status: st, label: label)
  }

  static let log = """
  [14:29:52] encoding frame 812/1401
  [14:29:58] write /Volumes/Work/Video/2026-11-27-promo/out/frame-0812.png
  [14:30:00] error: ENOENT /Volumes/Work not mounted
  [14:30:00] exit 1
  """

  // MARK: S5–S7 fixed data
  static func config(_ names: [String]) -> Config {
    let all = [mbp, studio, air].filter { names.contains($0.name) }
    var c = Config(dataRoot: root, share: .init(url: "smb://my-host.local/Work"), forwardPorts: [20128])
    c.tools = .init(exclude: ["docker", "nginx"])
    c.workers = all.map { w in
      Config.Worker(name: w.name, kind: w.kind, tags: w.name == "air" ? nil : ["render"],
                    cable: w.name == "macbook" ? "macbook-cable" : nil, lan: "\(w.name)-lan", vpn: w.name == "studio" ? nil : "\(w.name)-vpn")
    }
    return c
  }
  static func doctor(_ c: Config?) -> Doctor {
    var ch = [DoctorCheck(target: "host", check: "rsync", ok: true, fix: nil), DoctorCheck(target: "host", check: "jq", ok: true, fix: nil),
              DoctorCheck(target: "host", check: "config", ok: true, fix: nil),
              DoctorCheck(target: "host", check: "dataRoot \(c?.dataRoot ?? root)", ok: true, fix: nil)]
    for w in c?.workers ?? [] {
      ch.append(DoctorCheck(target: w.name, check: "ssh (\(w.cable == nil ? "lan" : "cable"))", ok: true, fix: nil))
      ch.append(DoctorCheck(target: w.name, check: "mount \(c?.dataRoot ?? root)", ok: w.name != "air",
                            fix: w.name == "air" ? "(user) ssh air-lan \"open 'smb://my-host.local/Work'\"" : nil))
    }
    return Doctor(checks: ch, ok: ch.allSatisfy(\.ok))
  }
  static func tools(_ st: Status?, synced: Set<String>) -> ToolsReport {
    let miss: [String: [String: [String]]] = [
      "macbook": ["brew": ["ffmpeg", "yt-dlp"], "cask": [], "npm": ["hyperframes"], "uv": ["ruff"]],
      "studio": ["brew": [], "cask": ["blender"], "npm": [], "uv": []],
      "air": ["brew": ["imagemagick"], "cask": [], "npm": [], "uv": []],
    ]
    return ToolsReport(workers: (st?.workers ?? []).map { w in
      guard w.up == .up else { return .init(name: w.name, state: w.reason == "manual" ? "off manual" : "off unreachable", missing: nil) }
      let m = synced.contains(w.name) ? ["brew": [], "cask": [], "npm": [], "uv": []] : miss[w.name] ?? [:]
      return .init(name: w.name, state: "on \(w.path ?? "lan")", missing: m)
    })
  }
  static let syncLog = ["macbook", "==> Fetching ffmpeg", "==> Installing ffmpeg", "==> Pouring ffmpeg--8.0.arm64_tahoe.bottle.tar.gz",
                        "==> Installing yt-dlp", "added 1 package in 6s", "Installed 1 executable: ruff"]
}
