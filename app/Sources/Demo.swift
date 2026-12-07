import Foundation

// Fixed data for screenshots and design review: `Sidekick -demo <scene>`. Never reads real logs (design review question #2).
// Same numbers as mockup v3 (desain/src/v3.swift): check at 14:32, SSD lost 14:30, start + running time = 14:32.
enum Demo {
  /// v1.3 scenes (`v13…`) use the brief's moment, Wed 2 Dec 2026 14:32 (BRIEF-DESAIN-v1.3 Prinsip 4).
  static let v13 = UserDefaults.standard.string(forKey: "demo")?.hasPrefix("v13") == true
  /// v1.4 scenes (`v14…`): DATA-CONTOH-v14, Mon 7 Dec 2026 14:32; the board comes from `-demoBoardFile <board.json>`.
  static let v14 = UserDefaults.standard.string(forKey: "demo")?.hasPrefix("v14") == true
  static let now = v14 ? d13("14:32:30", day: "07") : v13 ? d13("14:32:00") : d("27T14:32:00")
  static let ssdLost = d("27T14:30:00")
  static let seenFailuresAt = d("27T09:00:00")
  static func d(_ s: String) -> Date { try! Date("2026-11-\(s)+08:00", strategy: .iso8601) }
  static func d13(_ hms: String, day: String = "02") -> Date { try! Date("2026-12-\(day)T\(hms)+08:00", strategy: .iso8601) }
  static let scenes = ["checking", "1w-normal", "1w-wifi", "1w-vpn", "1w-off", "1w-down", "1w-ssd", "3w-normal", "3w-masalah", "3w-ssd", "worker", "worker-empty", "v13", "v13-worker"]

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
  /// v1.3 demo jobs r1–r3 show the same log lines as j1–j3 (review D C-3), so the S3 capture has a live log.
  static func log(_ id: String) -> [String] { liveLog[id] ?? liveLog["j" + id.dropFirst()] ?? [] }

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
    case "v13", "v14": return v13Status
    case "v14-worker": return status("v13-worker")
    case "v13-worker":
      return Status(ts: now, role: "worker", dataRoot: nil, dataFreeBytes: nil,
                    host: Metrics(kind: "MacBook Pro", ssd: true, ports: [:], cpuPct: 78, memFreeBytes: 6_200_000_000, diskFreeBytes: 398_000_000_000), workers: [], jobs: [])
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

  // MARK: v1.3 moment (mockup v1.3-part-1 run4/queue4): MacBook Pro and Mac Studio full 2/2, MacBook Air locked 13:58
  static var v13Status: Status {
    func w13(_ x: Worker, run: Int, wait: Int, cpu: Double, mem: Int64, disk: Int64) -> Worker {
      var x = x; x.running = run; x.maxJobs = 2; x.waiting = wait; x.busy = run > 0; x.cpuPct = cpu; x.memFreeBytes = mem; x.diskFreeBytes = disk; return x
    }
    var a = off(air, UserDefaults.standard.bool(forKey: "demo135") ? "unreachable" : "locked", "27T00:00:00"); a.since = d13("13:58:00"); a.maxJobs = 2; a.running = 0; a.waiting = 0
    func j(_ id: String, _ cmd: String, _ dir: String, _ start: String, _ on: String, _ label: String, kind: String = "run") -> RunningJob {
      RunningJob(id: id, cmd: cmd, dir: "\(root)/\(dir)", startedAt: d13(start), machine: on, label: label, kind: kind)
    }
    func q(_ pos: Int, _ label: String, _ cmd: String, _ ws: [String], _ since: String) -> Queued {
      Queued(id: "q\(pos)", kind: "run", label: label, cmd: cmd, workers: ws, since: d13(since), pos: pos)
    }
    return Status(ts: now, dataRoot: root, dataFreeBytes: 1_200_000_000_000, host: host,
      workers: [w13(mbp, run: 2, wait: 3, cpu: 78, mem: 6_200_000_000, disk: 398_000_000_000),
                w13(studio, run: 2, wait: 2, cpu: 92, mem: 21_400_000_000, disk: 18_000_000_000), a],
      jobs: [j("r1", "npx hyperframes render .", "Video/2026-12-02-promo", "13:51:48", "macbook", "render promo"),
             j("r2", "uv run build.py", "Brief/2026-12-02-deck", "14:00:55", "macbook", "build deck"),
             j("r3", "blender -b scene.blend -a", "3D/2026-11-26-villa-uluwatu", "13:39:20", "studio", "render villa"),
             j("r4", "gh run watch", "Dev/example-repo", "13:57:58", "studio", "CI example-repo #142", kind: "external")],
      queue: [q(1, "render reel", "npx hyperframes render .", ["macbook"], "14:05:00"),
              q(2, "build docs", "uv run mkdocs build", ["macbook", "studio"], "14:12:00"),
              q(3, "thumbnail", "python3 thumbs.py", ["macbook"], "14:19:00"),
              q(4, "render kamar", "blender -b kamar.blend -a", ["studio"], "14:26:00")])
  }
  // MARK: v1.3 S16/S17 (mockup v1.3-part-2 hMBP, hStudio, hAir, stats); BSD 9.4/9.5 shape through the real decoders
  static var health: [String: Health] {
    let m = #"{"name":"macbook","state":"ok","checkedAt":"2026-12-02T14:30:00+08:00","thermal":{"source":"script","level":"Nominal","cpuW":6.1},"battery":{"pct":84,"ac":true},"diskFreeBytes":398000000000,"load":3.2,"cores":10,"bootAt":"2026-11-30T08:12:00+08:00","macos":"27.2.1","app":"1.3.0","autoUpdate":false,"fileVault":true,"keepAwake":true,"warn":[]}"#
    let s = #"{"name":"studio","state":"ok","checkedAt":"2026-12-02T14:30:00+08:00","thermal":{"source":"pmset","level":"warning","cpuW":null},"battery":null,"diskFreeBytes":18000000000,"load":14.8,"cores":20,"bootAt":"2026-11-25T21:40:00+08:00","macos":"27.2.1","app":"1.2.0","autoUpdate":true,"fileVault":true,"keepAwake":false,"warn":["thermal","disk","autoUpdate","app"]}"#
    let a = #"{"name":"air","state":"locked","checkedAt":"2026-12-02T13:55:00+08:00","thermal":{"source":"pmset","level":"Nominal","cpuW":null},"battery":{"pct":62,"ac":true},"diskFreeBytes":96000000000,"load":0.4,"cores":8,"bootAt":null,"macos":"27.2.1","app":"1.3.0","autoUpdate":false,"fileVault":true,"keepAwake":true,"warn":[]}"#
    // v1.3.5 review shots (`-demo135 YES`): macbook on battery with a job, air last seen on battery with no job
    if UserDefaults.standard.bool(forKey: "demo135") {
      let m5 = m.replacingOccurrences(of: #""battery":{"pct":84,"ac":true}"#, with: #""battery":{"pct":71,"ac":false}"#).replacingOccurrences(of: #""warn":[]"#, with: #""warn":[],"sleepDisabled":true,"sleepAuto":true,"sleepReason":"job""#)
        .replacingOccurrences(of: UserDefaults.standard.string(forKey: "demoAwake") == "keep" ? #","sleepDisabled":true,"sleepAuto":true,"sleepReason":"job""# : "\u{0}", with: "")   // `-demoAwake keep`: keepAwake only
      let a5 = a.replacingOccurrences(of: #""battery":{"pct":62,"ac":true}"#, with: #""battery":{"pct":62,"ac":false}"#).replacingOccurrences(of: #""warn":[]"#, with: #""warn":[],"sleepDisabled":false,"sleepReason":"on-battery""#)
      return Dictionary(uniqueKeysWithValues: [m5, s, a5].compactMap { try? Health.decode(Data($0.utf8)) }.map { ($0.name, $0) })
    }
    return Dictionary(uniqueKeysWithValues: [m, s, a].compactMap { try? Health.decode(Data($0.utf8)) }.map { ($0.name, $0) })
  }
  static var stats: WorkerStats? {
    func days(_ h: [Double]) -> String {
      (0..<8).map { i in let d = ["2026-11-25", "2026-11-26", "2026-11-27", "2026-11-28", "2026-11-29", "2026-11-30", "2026-12-01", "2026-12-02"][i]
        return #"{"day":"\#(d)","jobs":\#(h[i] > 0 ? 5 : 0),"seconds":\#(Int(h[i] * 3600)),"failed":0}"# }.joined(separator: ",")
    }
    let j = #"{"since":"2026-11-25T09:00:00+08:00","until":"2026-12-02T14:30:00+08:00","workers":["#
      + #"{"name":"macbook","jobs":100,"ok":98,"failed":2,"seconds":36000,"longest":{"label":"ci: build","seconds":1800,"day":"2026-11-30"},"days":[\#(days([0.8, 1.2, 1.5, 0.3, 0.9, 4.0, 0.8, 0.5]))]},"#
      + #"{"name":"studio","jobs":64,"ok":63,"failed":1,"seconds":81600,"longest":{"label":"render villa","seconds":8040,"day":"2026-12-01"},"days":[\#(days([2.0, 3.5, 1.0, 0, 4.2, 3.0, 6.5, 2.5]))]},"#
      + #"{"name":"air","jobs":18,"ok":18,"failed":0,"seconds":11160,"longest":{"label":"build docs","seconds":1440,"day":"2026-11-27"},"days":[\#(days([0.5, 0.4, 1.1, 0, 0.3, 0.6, 0.2, 0]))]}]}"#
    return try? JSONDecoder.iso.decode(WorkerStats.self, from: Data(j.utf8))
  }
  /// History of the v1.3 moment (mockup S4-S8): a done job that waited 12 min, one expired after 60 min.
  static let history13: [JobRecord] = {
    var ok = JobRecord(id: "e1", cmd: "uv run build.py", dir: "\(root)/Brief/2026-12-02-deck", machine: "macbook", start: d13("13:12:00"), exit: 0, durationMs: 41_000, status: "ok", label: "build deck")
    ok.waitMs = 12 * 60_000
    let ex = JobRecord(id: "e2", cmd: "ffmpeg -i take3.wav take3.m4a", dir: "\(root)/Video/podcast-12", machine: nil, start: d13("12:47:00"), exit: nil, durationMs: 0,
                       status: "expired", label: "export audio", waitMs: 60 * 60_000, workers: ["macbook"])
    return [ok, ex,
            JobRecord(id: "e3", cmd: "npm test", dir: "\(root)/Dev/checkout", machine: "macbook", start: d13("12:05:00"), exit: 1, durationMs: 48_000, status: "failed", label: "checkout tests"),
            JobRecord(id: "e4", cmd: "blender -b scene.blend -a", dir: "\(root)/3D/2026-11-26-villa-uluwatu", machine: "studio", start: d13("11:30:00"), exit: 0, durationMs: 8_040_000, status: "ok", label: "render villa")]
  }()
  /// v1.3.3 S20 (`-demoUpdate available|latest|failed|devcli|blocked`); BSD 10.3 shape through the real decoder.
  static func update(_ k: String, worker: Bool) -> UpdateInfo? {
    let latest = k == "latest" ? "1.3.0" : "1.3.3"
    let notes = "Check for Updates: Sidekick checks GitHub once a day and installs a new version on your click.\nWorkers get the host's version by themselves once they have no job.\nQuota numbers are green, yellow or red by what is left.\n\nFull notes: https://github.com/air-buddy410/sidekick/releases"
    let j = #"{"checkedAt":"2026-12-02T14:10:00+08:00","okAt":"2026-12-02T14:10:00+08:00","error":\#(k == "failed" ? #""timeout""# : "null"),"current":"1.3.0","cli":"1.3.0","latest":"\#(latest)","available":\#(k != "latest"),"publishedAt":"2026-12-02T02:00:00Z","url":"https://github.com/air-buddy410/sidekick/releases/tag/v1.3.3","notes":\#(String(decoding: try! JSONEncoder().encode(notes), as: UTF8.self)),"blocked":\#(k == "blocked" ? #""not-writable""# : "null"),"devCli":\#(k == "devcli")}"#
    return try? UpdateInfo.decode(Data(j.utf8))
  }
  static let sync: [String: SyncW] = ["studio": SyncW(name: "studio", app: "1.2.0", state: UserDefaults.standard.string(forKey: "demoSync") ?? "pending", reason: "busy", since: d13("14:05:00"))]   // B-10 shot: 4 to look at, update row text2
  // MARK: v1.3 quota (mockup v1.3-part-1 quotaA); BSD 9.2 shape, so it goes through the same decoder as real data
  nonisolated(unsafe) static var keychainAllowed = false
  nonisolated(unsafe) static var suhuOn = false
  nonisolated(unsafe) static var awake = Awake(want: 0, sleepDisabled: false, rule: false, reason: "no-rule")   // S6 worker: rule not yet installed
  static func quota(worker: Bool) -> Quota? {
    let cx = #"{"name":"codex","state":"ok","plan":"Plus","checkedAt":"2026-12-02T14:30:00+08:00","okAt":"2026-12-02T14:30:00+08:00","limited":false,"windows":[{"name":"5h","usedPct":91,"resetAt":"2026-12-02T15:10:00+08:00"},{"name":"7d","usedPct":64,"resetAt":"2026-12-05T09:00:00+08:00"}]}"#
    let cl = #"{"name":"claude","state":"ok","plan":"Max","checkedAt":"2026-12-02T14:30:00+08:00","okAt":"2026-12-02T14:30:00+08:00","windows":[{"name":"5h","usedPct":22,"resetAt":"2026-12-02T17:00:00+08:00"},{"name":"7d","usedPct":48,"resetAt":"2026-12-03T10:00:00+08:00"},{"name":"7d opus","usedPct":81,"resetAt":"2026-12-03T10:00:00+08:00"}]}"#
    let or = #"{"name":"openrouter","state":"ok","checkedAt":"2026-12-02T14:30:00+08:00","okAt":"2026-12-02T14:30:00+08:00","windows":[],"credits":{"balance":12.4}}"#
    let clS = #"{"name":"claude","state":"ok","plan":"Pro","checkedAt":"2026-12-02T14:30:00+08:00","okAt":"2026-12-02T14:30:00+08:00","windows":[{"name":"5h","usedPct":40,"resetAt":"2026-12-02T16:00:00+08:00"},{"name":"7d","usedPct":55,"resetAt":"2026-12-04T08:00:00+08:00"}]}"#
    let cxS = #"{"name":"codex","state":"login","checkedAt":"2026-12-02T14:30:00+08:00","windows":[]}"#
    let clA = #"{"name":"claude","state":"ok","plan":"Pro","checkedAt":"2026-12-02T13:55:00+08:00","okAt":"2026-12-02T13:55:00+08:00","windows":[{"name":"5h","usedPct":10,"resetAt":"2026-12-02T16:40:00+08:00"},{"name":"7d","usedPct":30,"resetAt":"2026-12-04T08:00:00+08:00"}]}"#
    let clW = keychainAllowed ? clS : #"{"name":"claude","state":"permit","checkedAt":"2026-12-02T14:30:00+08:00","windows":[]}"#
    let m = worker
      ? #"[{"name":"local","state":"ok","ts":"2026-12-02T14:30:00+08:00","sources":[\#(cx),\#(clW)]}]"#
      : #"[{"name":"host","state":"ok","ts":"2026-12-02T14:30:00+08:00","sources":[\#(cx),\#(cl),\#(or)]},{"name":"macbook","state":"ok","ts":"2026-12-02T14:30:00+08:00","sources":[\#(cx),\#(cl)]},{"name":"studio","state":"ok","ts":"2026-12-02T14:30:00+08:00","sources":[\#(clS),\#(cxS)]},{"name":"air","state":"off","ts":"2026-12-02T13:55:00+08:00","sources":[\#(clA)]}]"#
    return try? Quota.decode(Data(#"{"ts":"2026-12-02T14:30:00+08:00","minutes":5,"lowPct":10,"machines":\#(m)}"#.utf8))
  }
  static func history(_ scene: String) -> [JobRecord] { scene.hasPrefix("v13") ? history13 : history }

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
  // MARK: S8 board, design data (DESAIN-V1.0 "Data contoh"), made up: no real agent, job or machine
  static let boardJSON = #"""
{"ts":"2026-11-29T14:32:00+08:00","staleDays":7,"hermes":true,"host":{"title":"Mac mini","kind":"mini"},
 "sources":[{"name":"hermes-kanban","ok":true,"error":null,"cards":4,"since":null},{"name":"orca","ok":true,"error":null,"cards":2,"since":null},{"name":"claude-code","ok":true,"error":null,"cards":3,"since":null},{"name":"codex","ok":true,"error":null,"cards":2,"since":null},{"name":"hermes-chat","ok":false,"error":"database is locked","cards":0,"since":"2026-11-29T14:20:00+08:00"},{"name":"sidekick","ok":true,"error":null,"cards":6,"since":null},{"name":"opencode","ok":true,"error":null,"cards":2,"since":null},{"name":"antigravity","ok":true,"error":null,"cards":2,"since":null},{"name":"omp","ok":true,"error":null,"cards":1,"since":null}],"cards":[
  {"id":"hermes-kanban:t_ex01","source":"hermes-kanban","harness":"Hermes","agent":"reviewer","machine":"host","title":"Pick one of two palettes for the pricing page","state":"decide","since":"2026-11-29T11:22:00+08:00","reason":"needs_input","open":["hermes","kanban","show","t_ex01"],"actions":["answer","close"],"answered":false,"stale":false,"ask":"Palette A keeps the current teal; palette B moves to warm orange. A is safer for contrast, B matches the new logo. Which one?","chat":"https://t.me/example_reviewer_bot?text=t_ex01%20"},
  {"id":"orca:ex-frontend-12","source":"orca","harness":"Orca","agent":"frontend","machine":"macbook-pro","title":"Permission to run the test database migration","state":"decide","since":"2026-11-29T14:08:00+08:00","reason":"needs_input","open":["orca","open","ex-frontend-12"]},
  {"id":"claude-code:ex-docs-3","source":"claude-code","harness":"Claude Code","agent":"docs","machine":"host","title":"Update the install README","state":"working","since":"2026-11-29T14:02:00+08:00","reason":null,"open":null},
  {"id":"hermes-kanban:t_ex02","source":"hermes-kanban","harness":"Hermes","agent":"backend","machine":"host","title":"Add tests for CSV import","state":"working","since":"2026-11-29T13:48:00+08:00","reason":null,"open":["hermes","kanban","show","t_ex02"]},
  {"id":"sidekick:j_ex11","source":"sidekick","harness":"Sidekick","agent":"render promo","machine":"macbook-pro","title":"npx hyperframes render .","state":"working","since":"2026-11-29T14:28:00+08:00","reason":null,"open":null},
  {"id":"codex:ex-builder-7","source":"codex","harness":"Codex","agent":"builder","machine":"macbook-pro","title":"Refactor the billing module","state":"working","since":"2026-11-29T14:20:00+08:00","reason":null,"open":null},
  {"id":"sidekick:j_ex12","source":"sidekick","harness":"Sidekick","agent":"render villa","machine":"mac-studio","title":"blender -b scene.blend -a","state":"working","since":"2026-11-29T14:17:00+08:00","reason":null,"open":null},
  {"id":"opencode:ex-rev-42","source":"opencode","harness":"OpenCode","agent":"reviewer","machine":"host","title":"Review PR #42 navigation","state":"done","since":"2026-11-29T13:40:00+08:00","reason":null,"open":null},
  {"id":"sidekick:j_ex09","source":"sidekick","harness":"Sidekick","agent":"build deck","machine":"macbook-pro","title":"uv run build.py","state":"done","since":"2026-11-29T13:12:00+08:00","reason":null,"open":null},
  {"id":"antigravity:ex-res-5","source":"antigravity","harness":"Antigravity","agent":"research","machine":"host","title":"Summarize Swift release notes","state":"done","since":"2026-11-29T12:05:00+08:00","reason":null,"open":null},
  {"id":"omp:ex-fe-9","source":"omp","harness":"omp","agent":"frontend","machine":"macbook-pro","title":"Fix button spacing on phones","state":"done","since":"2026-11-29T11:30:00+08:00","reason":null,"open":null},
  {"id":"sidekick:j_ex08","source":"sidekick","harness":"Sidekick","agent":"CI example-repo #141","machine":"host","title":"gh run watch","state":"done","since":"2026-11-29T10:58:00+08:00","reason":null,"open":null},
  {"id":"opencode:ex-rev-41","source":"opencode","harness":"OpenCode","agent":"reviewer","machine":"host","title":"Fix typo in settings copy","state":"done","since":"2026-11-29T10:41:00+08:00","reason":null,"open":null},
  {"id":"claude-code:ex-docs-2","source":"claude-code","harness":"Claude Code","agent":"docs","machine":"host","title":"Add alt text to screenshots","state":"done","since":"2026-11-29T10:20:00+08:00","reason":null,"open":null},
  {"id":"codex:ex-builder-6","source":"codex","harness":"Codex","agent":"builder","machine":"macbook-pro","title":"Bump lint rules to the new preset","state":"done","since":"2026-11-29T09:52:00+08:00","reason":null,"open":null},
  {"id":"sidekick:j_ex07","source":"sidekick","harness":"Sidekick","agent":"CI example-repo #140","machine":"host","title":"gh run watch","state":"done","since":"2026-11-29T09:31:00+08:00","reason":null,"open":null},
  {"id":"hermes-kanban:t_ex03","source":"hermes-kanban","harness":"Hermes","agent":"backend","machine":"host","title":"Rename keys in the env sample","state":"done","since":"2026-11-29T09:14:00+08:00","reason":null,"open":null},
  {"id":"orca:ex-frontend-11","source":"orca","harness":"Orca","agent":"frontend","machine":"macbook-pro","title":"Tidy footer links","state":"done","since":"2026-11-29T08:47:00+08:00","reason":null,"open":null},
  {"id":"antigravity:ex-res-4","source":"antigravity","harness":"Antigravity","agent":"research","machine":"host","title":"List open accessibility issues","state":"done","since":"2026-11-29T08:20:00+08:00","reason":null,"open":null},
  {"id":"sidekick:j_ex10","source":"sidekick","harness":"Sidekick","agent":"checkout tests","machine":"macbook-pro","title":"npm test","state":"stuck","since":"2026-11-29T14:05:00+08:00","reason":"failed","exit":1,"open":null},
  {"id":"hermes-kanban:t_ex04","source":"hermes-kanban","harness":"Hermes","agent":"backend","machine":"host","title":"No test API key yet","state":"stuck","since":"2026-11-20T12:40:00+08:00","reason":"blocked","open":["hermes","kanban","show","t_ex04"],"actions":["resume","close"],"answered":null,"stale":true,"ask":"I need a test API key for the payment sandbox before I can go on.","chat":null},
  {"id":"claude-code:ex-docs-1","source":"claude-code","harness":"Claude Code","agent":"docs","machine":"host","title":"Translate the user guide","state":"stuck","since":"2026-11-29T11:50:00+08:00","reason":"silent","open":null}],
 "workers":[{"name":"macbook-pro","title":"MacBook Pro","kind":"laptop","switch":"on","path":"cable","busy":true,"up":"up"},{"name":"mac-studio","title":"Mac Studio","kind":"studio","switch":"on","path":"lan","busy":true,"up":"up"},{"name":"macbook-air","title":"MacBook Air","kind":"laptop","switch":"off","path":"vpn","busy":false,"up":"off"}],
 "usage":{"since":"2026-11-29T00:00:00+08:00","rows":[{"provider":"provider-1","model":"model-a-large","requests":214,"input":1240000,"cached":610000,"output":98400},{"provider":"provider-1","model":"model-b-fast","requests":156,"input":402000,"cached":120000,"output":41200},{"provider":"provider-2","model":"model-c-mini","requests":42,"input":88100,"cached":0,"output":12600}]}}
"""#
  /// Indonesian titles for the made-up cards only; real board titles are shown as written.
  static let boardID: [String: String] = [
    "Pick one of two palettes for the pricing page": "Pilih satu dari dua palet halaman harga",
    "Permission to run the test database migration": "Izin menjalankan migrasi database uji",
    "Update the install README": "Perbarui README instalasi",
    "Add tests for CSV import": "Tambah tes untuk impor CSV",
    "Refactor the billing module": "Refaktor modul tagihan",
    "Review PR #42 navigation": "Tinjau PR #42 navigasi",
    "Summarize Swift release notes": "Rangkum catatan rilis Swift",
    "Fix button spacing on phones": "Perbaiki jarak tombol di HP",
    "Fix typo in settings copy": "Perbaiki salah ketik di teks pengaturan",
    "Add alt text to screenshots": "Tambah teks alt ke tangkapan layar",
    "Bump lint rules to the new preset": "Naikkan aturan lint ke preset baru",
    "Rename keys in the env sample": "Ganti nama kunci di contoh env",
    "Tidy footer links": "Rapikan tautan kaki halaman",
    "List open accessibility issues": "Daftar isu aksesibilitas terbuka",
    "checkout tests": "tes checkout",
    "No test API key yet": "Kunci API uji belum ada",
    "Translate the user guide": "Terjemahkan panduan pengguna",
  ]
  /// `-demoBoardFile`: a review board (tools/v14-*.json); `_mock.id` holds Indonesian titles for its made-up cards.
  static func fileBoard() -> Board? {
    guard let f = UserDefaults.standard.string(forKey: "demoBoardFile"), let d = FileManager.default.contents(atPath: f) else { return nil }
    var b: Board
    do { b = try Board.decode(d) } catch { FileHandle.standardError.write(Data("demoBoardFile: \(error)\n".utf8)); return nil }
    let tr = ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any]).flatMap { ($0["_mock"] as? [String: Any])?["id"] as? [String: String] } ?? [:]
    if Locale.preferredLanguages.first?.hasPrefix("id") == true {
      for i in b.cards.indices { b.cards[i].title = b.cards[i].title.map { tr[$0] ?? $0 }; b.cards[i].agent = b.cards[i].agent.map { tr[$0] ?? $0 } }
    }
    return b
  }
  /// S22 review: the file must be a worker copy (readOnly), like ~/.sidekick/board.json; no file = the empty state.
  static func workerBoard() -> Board? {
    guard let f = UserDefaults.standard.string(forKey: "demoBoardFile"), var b = Board.workerCopy(FileManager.default.contents(atPath: f)) else { return nil }
    b.cards = zip(b.cards, fileBoard()?.cards ?? b.cards).map { var c = $0; c.title = $1.title; c.agent = $1.agent; return c }   // ID titles
    return b
  }
  static func board() -> Board? {
    if v14 { return fileBoard() }
    guard var b = try? Board.decode(Data(boardJSON.utf8)) else { return nil }
    if v13 {   // S4-S8: the expired job on top of the Stuck column (BSD 9.3 reason expired)
      b.cards.insert(Board.Card(id: "sidekick:e2", source: "sidekick", harness: "Sidekick", agent: "export audio", machine: "macbook-pro",
                                title: "ffmpeg -i take3.wav take3.m4a", state: "stuck", since: d13("12:47:00"), reason: "expired"), at: 0)
    }
    if Locale.preferredLanguages.first?.hasPrefix("id") == true {
      for i in b.cards.indices { b.cards[i].title = b.cards[i].title.map { boardID[$0] ?? $0 }; b.cards[i].agent = b.cards[i].agent.map { boardID[$0] ?? $0 } }
    }
    return b
  }
}
