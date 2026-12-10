import Foundation
import Observation
import SwiftUI  // AccessibilityNotification
import UserNotifications

// Data contract: docs/BSD.md §2–4 (`sidekick status --json`, state/jobs.jsonl). The app only reads and calls the CLI.

struct Metrics: Codable, Hashable {
  var kind: String?
  var ssd: Bool?
  var ports: [String: Bool]?
  var cpuPct: Double?
  var memFreeBytes: Int64?
  var diskFreeBytes: Int64?
}

struct Worker: Codable, Identifiable, Hashable {
  var name: String
  var kind: String?
  var `switch`: String
  var reason: String?
  var since: Date?
  var path: String?
  var latencyMs: Double?
  var ssd: Bool?
  var ports: [String: Bool]?
  var cpuPct: Double?
  var memFreeBytes: Int64?
  var diskFreeBytes: Int64?
  var iface: String?
  var busy: Bool?
  var running: Int? = nil, maxJobs: Int? = nil, waiting: Int? = nil   // v1.3 BSD 9.3; nil = CLI v1.2
  var id: String { name }

  var title: String { kind ?? name }
  /// Locked = at the FileVault password screen after a restart (U64): drawn like unreachable, but its own words.
  var locked: Bool { `switch` != "on" && reason == "locked" }
  var up: Up { `switch` == "on" ? .up : (reason == "unreachable" || locked ? .down : .off) }
  var full: Bool { up == .up && maxJobs.map { (running ?? 0) >= $0 } == true }
  /// Saklar shows intent: an unreachable worker is still switched on.
  var wanted: Bool { !(`switch` == "off" && reason == "manual") }
  var link: Link? {
    switch path {
    case "cable": .cable
    case "lan": (iface ?? "").localizedCaseInsensitiveContains("wi-fi") ? .wifi : .lan
    case "vpn": .vpn
    default: nil
    }
  }
}

struct RunningJob: Decodable, Identifiable, Hashable {
  var id: String, cmd: String, dir: String, startedAt: Date, machine: String?
  var label: String? = nil, kind: String? = nil, elapsed: String? = nil
  private enum K: String, CodingKey { case id, cmd, dir, startedAt, since, machine, label, kind, elapsed }
}
extension RunningJob {
  /// Host jobs (BSD §6.1) and worker jobs: running.json `since` (§6.2), or the ps fallback with only `cmd` and `elapsed` (§6.7).
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    cmd = try c.decode(String.self, forKey: .cmd)
    elapsed = try c.decodeIfPresent(String.self, forKey: .elapsed)
    id = try c.decodeIfPresent(String.self, forKey: .id) ?? "\(cmd) \(elapsed ?? "")"
    dir = try c.decodeIfPresent(String.self, forKey: .dir) ?? ""
    startedAt = try c.decodeIfPresent(Date.self, forKey: .startedAt) ?? c.decodeIfPresent(Date.self, forKey: .since) ?? .distantPast
    machine = try c.decodeIfPresent(String.self, forKey: .machine)
    label = try c.decodeIfPresent(String.self, forKey: .label)
    kind = try c.decodeIfPresent(String.self, forKey: .kind)
  }
  /// ps etime `[[dd-]hh:]mm:ss` in seconds.
  static func seconds(_ etime: String) -> Int {
    let d = etime.split(separator: "-"), hms = d.last?.split(separator: ":").map { Int($0) ?? 0 } ?? []
    return (d.count > 1 ? (Int(d[0]) ?? 0) * 86400 : 0) + hms.reduce(0) { $0 * 60 + $1 }
  }
}

struct Status: Decodable {
  var ts: Date
  var role: String?
  var dataRoot: String?
  var dataFreeBytes: Int64?
  var host: Metrics?
  var workers: [Worker]
  var jobs: [RunningJob]
  var queue: [Queued] = []   // v1.3 S18, oldest first; host only

  private enum K: String, CodingKey { case ts, role, dataRoot, dataFreeBytes, host, workers, jobs, queue }
  init(ts: Date, role: String? = nil, dataRoot: String?, dataFreeBytes: Int64?, host: Metrics?, workers: [Worker], jobs: [RunningJob], queue: [Queued] = []) {
    self.ts = ts; self.role = role; self.dataRoot = dataRoot; self.dataFreeBytes = dataFreeBytes; self.host = host; self.workers = workers; self.jobs = jobs; self.queue = queue
  }
  /// Host shape (BSD §2) and worker shape (§6.7): a worker has its own metrics at the top and no workers.
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    let ts = try c.decode(Date.self, forKey: .ts)
    self.ts = ts
    role = try c.decodeIfPresent(String.self, forKey: .role)
    dataRoot = try c.decodeIfPresent(String.self, forKey: .dataRoot)
    dataFreeBytes = try c.decodeIfPresent(Int64.self, forKey: .dataFreeBytes)
    host = try role == "worker" ? Metrics(from: d) : c.decodeIfPresent(Metrics.self, forKey: .host)
    workers = try c.decodeIfPresent([Worker].self, forKey: .workers) ?? []
    queue = try c.decodeIfPresent([Queued].self, forKey: .queue) ?? []
    jobs = try c.decode([RunningJob].self, forKey: .jobs).map { j in
      var j = j
      if let e = j.elapsed, j.startedAt == .distantPast { j.startedAt = ts.addingTimeInterval(-Double(RunningJob.seconds(e))) }
      return j
    }
  }
  var isWorker: Bool { role == "worker" }

  static func decode(_ d: Data) throws -> Status {
    let j = JSONDecoder(); j.dateDecodingStrategy = .iso8601
    return try j.decode(Status.self, from: d)
  }
  func worker(_ n: String?) -> Worker? { workers.first { $0.name == n } }
  func jobs(on n: String) -> [RunningJob] { jobs.filter { $0.machine == n } }
  /// The CI supervisor and other tools take a worker's lock without a running/ entry (task T5 note).
  func usedElsewhere(_ w: Worker) -> Bool { w.busy == true && jobs(on: w.name).isEmpty }
  var allOff: Bool { workers.allSatisfy { $0.up != .up } }
}

// MARK: v1.3 quota (BSD 9.2): `quota --json`, state/quota.json, board.json.quota
struct Quota: Decodable, Equatable {
  struct Window: Decodable, Equatable { var name: String, usedPct: Double, resetAt: Date? }
  struct Source: Decodable, Equatable, Identifiable {
    var name: String, state: String, plan: String?, checkedAt: Date?, okAt: Date?, retryAt: Date?, error: String?, limited: Bool?
    var windows: [Window]?, credits: Credits?
    struct Credits: Decodable, Equatable { var balance: Double? }
    var id: String { name }
    var wins: [Window] { windows ?? [] }
  }
  struct Machine: Decodable, Equatable, Identifiable {
    var name: String, state: String, ts: Date?
    var sources: [Source]
    var id: String { name }
  }
  var ts: Date?, minutes: Int?, lowPct: Int?
  var machines: [Machine]
  static func decode(_ d: Data) throws -> Quota { try JSONDecoder.iso.decode(Quota.self, from: d) }
}
/// The state a source row shows (brief D-24), from the CLI state plus the numbers.
enum QState: Equatable { case ok, low, out, login, permit, error, stale, reading }
extension Quota.Source {
  /// D-22: left = 100 - used; out = provider says limited or one window at 100.
  func state(low: Int, stale: Bool, reading: Bool) -> QState {
    if reading { return .reading }
    switch state {
    case "login": return .login
    case "permit": return .permit
    case "error": return .error
    default: break
    }
    if stale { return .stale }
    if limited == true || wins.contains(where: { $0.usedPct >= 100 }) { return .out }
    if low > 0 && wins.contains(where: { 100 - $0.usedPct < Double(low) }) { return .low }
    return .ok
  }
}
extension Quota.Machine {
  /// C-4: fold only when sources, window names, resets AND every percentage match the host exactly.
  func same(as h: Quota.Machine?) -> Bool {
    guard let h, name != "host", !sources.isEmpty, sources.allSatisfy({ $0.state == "ok" }), h.sources.allSatisfy({ $0.state == "ok" }) else { return false }
    // each worker source against the host's source of the same name (the host may read more, e.g. OpenRouter)
    return sources.allSatisfy { s in !s.wins.isEmpty && h.sources.first { $0.name == s.name }?.wins == s.wins }
  }
}

/// One ticket of `status --json` queue[] (BSD 9.3).
struct Queued: Decodable, Identifiable, Hashable {
  var id: String, kind: String?, label: String?, cmd: String, workers: [String], since: Date, pos: Int
}

struct JobRecord: Identifiable, Hashable {
  let id: String
  var cmd = "", dir = "", machine: String? = nil, fallback = false
  var start = Date.distantPast
  var exit: Int?, durationMs: Int?, status: String?
  var label: String? = nil, kind: String? = nil, quiet = false
  var waitMs: Int? = nil, workers: [String]? = nil   // v1.3: time in the queue; expired = the workers it waited for
  var auto = false                                     // v1.4 BSD 12.4: sent by `run --auto` (D-42e)

  /// R20: label, else the first 80 characters of the command (same as `watch`).
  var name: String { label ?? String(cmd.prefix(80)) }
  /// Same rule as `watch` (R25): rejected is the user's own mistake, shown in the terminal at once.
  var failed: Bool { status != nil && status != "ok" && status != "rejected" }

  enum Outcome { case running, ok, onHost, failed, interrupted, pullFailed, rejected, expired }
  var outcome: Outcome {
    switch status {
    case nil: .running
    case "ok": fallback ? .onHost : .ok
    case "interrupted": .interrupted
    case "pull-failed": .pullFailed
    case "rejected": .rejected
    case "expired": .expired
    default: exit == 3 ? .rejected : .failed
    }
  }
  /// Expired counts with the failures (brief K24 B4): it needs action, though it is drawn warn, not fail.
  var isProblem: Bool { [.failed, .interrupted, .pullFailed, .rejected, .expired].contains(outcome) }

  private struct Line: Decodable {
    let id: String, event: String, ts: Date
    let cmd: String?, dir: String?, machine: String?, fallback: Bool?
    let exit: Int?, durationMs: Int?, status: String?
    let label: String?, kind: String?, quiet: Bool?
    let waitMs: Int?, workers: [String]?
    let auto: Bool?
  }

  /// Merges the start/end lines of each id (BSD §3), newest first.
  static func parse(_ text: String, keep: Int = 200) -> [JobRecord] {
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    var byId: [String: JobRecord] = [:]
    for raw in text.split(whereSeparator: \.isNewline) {
      // a half-written line (CLI still appending) is skipped and read on the next cycle
      guard let l = try? dec.decode(Line.self, from: Data(raw.utf8)) else { continue }
      var r = byId[l.id] ?? JobRecord(id: l.id)
      if let v = l.cmd { r.cmd = v }
      if let v = l.dir { r.dir = v }
      if let v = l.machine { r.machine = v }
      if let v = l.fallback { r.fallback = v }
      if let v = l.label { r.label = v }
      if let v = l.kind { r.kind = v }
      if let v = l.quiet { r.quiet = v }
      if let v = l.waitMs { r.waitMs = v }
      if let v = l.workers { r.workers = v }
      if l.auto == true { r.auto = true }
      if l.event == "start" { r.start = l.ts } else {
        r.exit = l.exit; r.durationMs = l.durationMs; r.status = l.status ?? "failed"
        if r.start == .distantPast { r.start = l.ts.addingTimeInterval(-Double(l.durationMs ?? 0) / 1000) }
      }
      byId[l.id] = r
    }
    return Array(byId.values.sorted { $0.start > $1.start }.prefix(keep))
  }

  enum Notice { case start, done, failed }
  /// R25 U1 U2 (same rule as `watch`): what to post for events not in `seen` ("<id> s" / "<id> e").
  /// longJobSeconds 0 = start and finish; N = no start, finish only at N s or more. Failed always; quiet only when failed.
  static func notices(_ h: [JobRecord], seen: Set<String>, long: Int) -> [(JobRecord, Notice)] {
    h.compactMap { r in
      if r.status != nil && !seen.contains(r.id + " e") {   // started and ended since the last read = one finish message (U1)
        if r.failed { return (r, .failed) }
        return !r.quiet && r.status == "ok" && (long == 0 || (r.durationMs ?? 0) / 1000 >= long) ? (r, .done) : nil
      }
      return r.status == nil && !seen.contains(r.id + " s") && long == 0 && !r.quiet ? (r, .start) : nil
    }
  }
  static func events(_ h: [JobRecord]) -> Set<String> { Set(h.flatMap { [$0.id + " s"] + ($0.status == nil ? [] : [$0.id + " e"]) }) }
}

/// Last `n` lines of a log without reading the whole file: only the final 16 kB (R22, logs can be hundreds of MB).
func tail(_ url: URL, _ n: Int) -> [String] {
  guard let h = try? FileHandle(forReadingFrom: url) else { return [] }
  defer { try? h.close() }
  let end = (try? h.seekToEnd()) ?? 0, from = end > 16_384 ? end - 16_384 : 0
  try? h.seek(toOffset: from)
  let text = String(decoding: (try? h.readToEnd()) ?? Data(), as: UTF8.self)
    .replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)   // colour codes from npm, brew…
  var l = text.split(whereSeparator: \.isNewline)  // \r progress lines count too
  if from > 0, !l.isEmpty { l.removeFirst() }   // cut in the middle of a line
  return l.suffix(n).map(String.init)
}

enum Paths {
  static let home: URL = ProcessInfo.processInfo.environment["SIDEKICK_HOME"].map { URL(fileURLWithPath: $0) }
    ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/Sidekick")
  static let jobs = home.appending(path: "state/jobs.jsonl")
  static let config = home.appending(path: "config.json")
  static let board = home.appending(path: "state/board.json")
  static let workerBoard = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".sidekick/board.json")   // BSD 12.3, written by the host
  static let watchPid = home.appending(path: "state/watch/pid")
  static func log(_ id: String) -> URL { home.appending(path: "state/logs/\(id).log") }
  static var cli: String? {
    let h = FileManager.default.homeDirectoryForCurrentUser.path
    let c = [Bundle.main.path(forResource: "sidekick", ofType: nil), "\(h)/.local/bin/sidekick", "/opt/homebrew/bin/sidekick", "/usr/local/bin/sidekick"]
    return c.compactMap { $0 }.first { FileManager.default.isExecutableFile(atPath: $0) }
  }
}

struct CLIError: LocalizedError { let errorDescription: String? }

/// Runs the bundled CLI. `input` goes to stdin, `env` is added to the app's environment, `ok` = exit codes that are answers, not errors.
func runCLI(_ args: [String], input: Data? = nil, env: [String: String] = [:], ok: Set<Int32> = [0]) throws -> Data {
  guard let exe = Paths.cli else { throw CLIError(errorDescription: String(localized: "The sidekick CLI was not found.")) }
  let p = Process(), out = Pipe(), err = Pipe(), inp = Pipe()
  p.executableURL = URL(fileURLWithPath: exe); p.arguments = args
  p.environment = ProcessInfo.processInfo.environment.merging(env) { $1 }
  p.standardOutput = out; p.standardError = err; p.standardInput = inp
  try p.run()
  // config is a few kB, under the pipe buffer, so writing before reading cannot block
  if let input { inp.fileHandleForWriting.write(input) }
  try? inp.fileHandleForWriting.close()
  let d = out.fileHandleForReading.readDataToEndOfFile()
  let e = err.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  guard ok.contains(p.terminationStatus) else {
    let msg = String(decoding: e, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    throw CLIError(errorDescription: msg.isEmpty ? "exit \(p.terminationStatus)" : msg.replacingOccurrences(of: "sidekick: ", with: ""))
  }
  return d
}
func cli(_ args: [String], input: Data? = nil, env: [String: String] = [:], ok: Set<Int32> = [0]) async throws -> Data {
  try await Task.detached { try runCLI(args, input: input, env: env, ok: ok) }.value
}
func decode<D: Decodable>(_ t: D.Type, _ d: Data) throws -> D { try JSONDecoder().decode(t, from: d) }

/// Streams one CLI run into `log` line by line (S5 tools sync, review: the user sees brew working, not a frozen button).
@MainActor @Observable final class LiveRun {
  var log = ""
  var running = false
  var exit: Int32?
  func run(_ args: [String]) async {
    log = ""; exit = nil; running = true
    defer { running = false }
    guard let exe = Paths.cli else { log = String(localized: "The sidekick CLI was not found."); exit = -1; return }
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: exe); p.arguments = args
    p.standardOutput = pipe; p.standardError = pipe
    pipe.fileHandleForReading.readabilityHandler = { h in
      let d = h.availableData
      guard !d.isEmpty else { return }
      let s = String(decoding: d, as: UTF8.self)
      Task { @MainActor in self.log += s }
    }
    exit = await withCheckedContinuation { c in
      p.terminationHandler = { c.resume(returning: $0.terminationStatus) }
      do { try p.run() } catch { c.resume(returning: -1) }
    }
    pipe.fileHandleForReading.readabilityHandler = nil
    let rest = pipe.fileHandleForReading.readDataToEndOfFile()
    if !rest.isEmpty { log += String(decoding: rest, as: UTF8.self) }
  }
  /// Demo: prints the given lines with a pause, so the running state can be seen and captured.
  func demo(_ lines: [String]) async {
    log = ""; exit = nil; running = true
    for l in lines { try? await Task.sleep(for: .milliseconds(400)); log += l + "\n" }
    exit = 0; running = false
  }
}

// MARK: config.json (BSD §1). The app edits it; `sidekick config set` validates, backs up and replaces it.
struct Config: Codable, Equatable {
  struct Worker: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "", kind: String?, tags: [String]?, cable: String?, lan = "", vpn: String?, cableHostOverride: String?
    var maxJobs: Int?   // v1.3 1-8, nil = 2; app v1.2 dropped it on save (BSD 9.1)
    enum CodingKeys: String, CodingKey { case name, kind, tags, cable, lan, vpn, cableHostOverride, maxJobs }
  }
  struct Share: Codable, Equatable { var url: String? }
  struct Notify: Codable, Equatable { var longJobSeconds = 60 }
  struct Tools: Codable, Equatable { var exclude: [String]? }
  struct Telegram: Codable, Equatable { var summaryTime: String?, lang: String? }   // chatId belongs to `telegram link`
  struct BoardOpts: Codable, Equatable { var exclude: [String]?, bots: [String: String]?, staleDays: Int? }
  struct Web: Codable, Equatable { var port: Int?, login: Bool? }
  struct Queue: Codable, Equatable { var waitMinutes: Int? }   // v1.3 BSD 9.1, host only; nil = 60
  /// v1.3 BSD 9.1; nil = default (auto true, 5 min, 10 %). quota.keychain belongs to `quota --keychain`, kept by encoded(keeping:).
  struct WorkerOpts: Codable, Equatable { var keepAwake: Bool?, disableSleep: Bool? }   // v1.3 U62, U77; read only in a worker config
  struct QuotaOpts: Codable, Equatable { var auto: Bool?, minutes: Int?, lowPct: Int?, exclude: [String]? }
  struct UpdateOpts: Codable, Equatable { var auto: Bool?, syncWorkers: Bool? }   // v1.3.3 BSD 10.2; nil = true
  var version = 1, role = "host", dataRoot = ""
  var share: Share?, forwardPorts: [Int]?
  var pollSeconds = 30, notify = Notify()
  var syncExclude: [String]?, tools: Tools?, workers: [Worker]?
  var telegram: Telegram?, board: BoardOpts?, web: Web?
  var queue: Queue?
  var quota: QuotaOpts?
  var worker: WorkerOpts?
  var update: UpdateOpts?

  /// Trimmed, empty optionals dropped, so the file only holds what the user filled in.
  func cleaned() -> Config {
    func t(_ s: String?) -> String? { let v = s?.trimmingCharacters(in: .whitespaces) ?? ""; return v.isEmpty ? nil : v }
    func l(_ a: [String]?) -> [String]? { let v = (a ?? []).compactMap(t); return v.isEmpty ? nil : v }
    var c = self
    c.dataRoot = t(dataRoot) ?? ""
    c.share = t(share?.url).map { Share(url: $0) }
    c.syncExclude = l(syncExclude)
    c.tools = l(tools?.exclude).map { Tools(exclude: $0) }
    c.forwardPorts = (forwardPorts ?? []).isEmpty ? nil : forwardPorts
    let tg = Telegram(summaryTime: t(telegram?.summaryTime), lang: t(telegram?.lang))
    c.telegram = tg == Telegram() ? nil : tg
    let bo = BoardOpts(exclude: l(board?.exclude), bots: (board?.bots ?? [:]).isEmpty ? nil : board?.bots, staleDays: board?.staleDays)
    c.board = bo == BoardOpts() ? nil : bo
    let wb = Web(port: web?.port, login: web?.login == true ? true : nil)
    c.web = wb == Web() ? nil : wb
    c.queue = queue?.waitMinutes == nil || queue?.waitMinutes == 60 ? nil : queue
    let qo = QuotaOpts(auto: quota?.auto == false ? false : nil, minutes: quota?.minutes == 5 ? nil : quota?.minutes,
                       lowPct: quota?.lowPct == 10 ? nil : quota?.lowPct, exclude: l(quota?.exclude))
    c.quota = qo == QuotaOpts() ? nil : qo
    let wo = WorkerOpts(keepAwake: worker?.keepAwake == true ? true : nil, disableSleep: worker?.disableSleep)   // K25: the user's choice is always written, so a later default change keeps it
    c.worker = wo == WorkerOpts() ? nil : wo
    let uo = UpdateOpts(auto: update?.auto == false ? false : nil, syncWorkers: update?.syncWorkers == false ? false : nil)   // defaults not written
    c.update = uo == UpdateOpts() ? nil : uo
    c.workers = workers?.map { w in
      var w = w
      w.name = t(w.name) ?? ""; w.lan = t(w.lan) ?? ""; w.kind = t(w.kind); w.tags = l(w.tags); w.cable = t(w.cable); w.vpn = t(w.vpn)
      if w.maxJobs == 2 { w.maxJobs = nil }   // the default is not written (BSD 9.1)
      return w
    }
    return c
  }
  /// K25 on by default since v1.3.1 (same default as the CLI); no key = the default.
  var sleepOff: Bool { worker?.disableSleep ?? true }
  func encoded() throws -> Data {
    let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try e.encode(cleaned())
  }
  /// encoded(), plus every key of the saved file the app does not edit (telegram, files, parity, tools.versions…),
  /// so saving Settings never wipes what the CLI wrote.
  func encoded(keeping old: Data?) throws -> Data {
    guard let old, let o = try? JSONSerialization.jsonObject(with: old) as? [String: Any] else { return try encoded() }
    var n = try JSONSerialization.jsonObject(with: encoded()) as! [String: Any]
    let own: [String: Set<String>?] = ["version": nil, "role": nil, "dataRoot": nil, "share": nil, "forwardPorts": nil,
      "pollSeconds": nil, "syncExclude": nil, "workers": nil, "notify": ["longJobSeconds"], "tools": ["exclude"],
      "telegram": ["summaryTime", "lang"], "board": ["exclude", "bots", "staleDays"], "web": ["port", "login"], "queue": ["waitMinutes"],
      "quota": ["auto", "minutes", "lowPct", "exclude"], "worker": ["keepAwake", "disableSleep"], "update": ["auto", "syncWorkers"]]
    for (k, v) in o {
      guard let sub = own[k] else { n[k] = v; continue }
      guard let sub, let ov = v as? [String: Any] else { continue }
      var nv = n[k] as? [String: Any] ?? [:]
      for (sk, sv) in ov where !sub.contains(sk) { nv[sk] = sv }
      if !nv.isEmpty { n[k] = nv }
    }
    return try JSONSerialization.data(withJSONObject: n, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
  }
}

struct SSHResult: Codable, Equatable { var alias: String, ok: Bool, error: String? = nil, fix: String? = nil }
struct DoctorCheck: Codable, Identifiable, Hashable { var target: String, check: String, ok: Bool, fix: String?, warn: Bool? = nil; var id: String { target + "/" + check } }
struct Doctor: Codable { var checks: [DoctorCheck], ok: Bool }
struct ToolsReport: Codable {
  struct W: Codable, Identifiable { var name: String, state: String, missing: [String: [String]]?; var id: String { name } }
  var workers: [W]
}

/// The one problem worth showing first, with the single action that fixes it (DBD §5: one button, top problem only).
struct Problem: Equatable {
  enum Kind: Equatable { case setup, cli, unreachable, ssd, port }
  let kind: Kind, worker: String?, title: String, body: String, button: String, args: [String]?
  var key: String { "\(kind)-\(worker ?? "")" }
}

@MainActor @Observable final class Store {
  var status: Status?
  var cliError: String?
  var actionError: String?
  var checkedAt: Date?
  var history: [JobRecord] = []
  var pending: Set<String> = []          // actions the CLI is running now (key = args joined)
  var pollSeconds = 30
  var role: String?
  var sshResults: [String: SSHResult] = [:]
  var sshTesting: Set<String> = []
  var demoSynced: Set<String> = []
  var openSettings = 0                   // bumped by ⌘, (HIG, review T6 B-10)
  var settingsDraft: Config?             // S6 unsaved edits, kept across page switches (review T6 A-3)
  var setupRequested = 0                 // bumped to open the S7 window (the menu bar label view watches it)
  var longJobSeconds = 60
  var waitMinutes = 60                   // queue.waitMinutes (BSD 9.1); 0 = no queue
  var seenFailuresAt: Date
  var board: Board? {
    // B-22 (D-41b): once per new heavy-work name, in the store so it runs once per board read, not per drawn view;
    // the first read and number changes stay quiet
    didSet {
      guard let b = board, b.machinesAt != nil else { return }
      let now = b.cells.first(where: \.host)?.heavy ?? []
      if let old = heavySeen { for p in newHeavy(old, now) { AccessibilityNotification.Announcement(heavyNews(p)).post() } }
      heavySeen = now
    }
  }
  @ObservationIgnored private var heavySeen: [Board.M.H]?
  var boardError: String?
  var reportRunning = true               // `sidekick watch` alive: it writes board.json, Telegram and the web page
  var boardNote: Note?                   // D-15: result of the last card action, shown above the board
  var quota: Quota?                      // v1.3 S15
  var quotaReading = false
  var quotaError: String?
  var quotaAuto = true   // quota.* of this Mac's config (BSD 9.1)
  var quotaMinutes = 5
  var quotaLow = 10
  @ObservationIgnored private var quotaAt = Date.distantPast
  @ObservationIgnored private var caffeinate: [String: Process] = [:]
  /// U62: `caffeinate -s -w <app pid>` while worker.keepAwake is on; -w ends it with the app, -s only holds on power.
  /// v1.3.5 U95: plus `caffeinate -i -w <pid>` while on battery with a job (ac and jobs from `awake --json`).
  func holdAwake(_ flags: [String]) {
    for f in flags where caffeinate[f]?.isRunning != true {
      let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
      p.arguments = [f, "-w", String(ProcessInfo.processInfo.processIdentifier)]
      try? p.run(); caffeinate[f] = p
    }
    for (f, p) in caffeinate where !flags.contains(f) { p.terminate(); caffeinate[f] = nil }
  }
  var health: [String: Health] = [:]     // v1.3 S16, per worker name
  var stats: WorkerStats?
  var updates: Updates?
  var updatesPending: String?
  var cleanGB = 20                       // clean.thresholdGB, for "limit 20 GB" (C-6)
  var keepAwake = false                  // worker.keepAwake of this Mac (worker app, U62)
  var awake: Awake?                      // worker app: last `awake --json` (U77, BSD 9.6)
  var pushNote: Note?                    // S16: result of the last app push (T52)
  var update: UpdateInfo?                // v1.3.3 S20: state/update.json (BSD 10.3)
  var updateChecking = false
  var updateStage: String?               // A46: the install stage the CLI is in
  var updateNote: Note?                  // S20: result of the last check or install
  var updateAuto = true                  // update.auto of this Mac (BSD 10.2, on by default: PRD Q53)
  var showUpdate = false                 // S20 sheet over the main window
  var sync: [String: SyncW] = [:]        // state/update/sync.json per worker (S16 pending line)
  @ObservationIgnored var installer: Process?
  @ObservationIgnored var updateTriedAt = Date.distantPast
  @ObservationIgnored private var demoActed: Set<String> = []
  let demo = UserDefaults.standard.string(forKey: "demo")
  @ObservationIgnored private var lastLink: [String: Link] = [:]
  @ObservationIgnored private var firstSeen: [String: Date] = [:]
  @ObservationIgnored private var notified: Set<String> = []
  @ObservationIgnored private var seenEvents: Set<String>?
  @ObservationIgnored private var loop: Task<Void, Never>?

  init() {
    seenFailuresAt = demo == nil ? (UserDefaults.standard.object(forKey: "seenFailuresAt") as? Date ?? .distantPast) : Demo.seenFailuresAt
    if demo == nil { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in } }
    // R89 (TRD temuan 28): quitting the worker app releases disablesleep at once. A forced quit or crash cannot run
    // this; the next start (or the host going quiet for 10 min) releases it instead.
    if demo == nil {
      NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { if self?.role == "worker" { _ = try? runCLI(["awake", "off"], ok: [0, 1]) } }
      }
    }
    readInstallResult()   // A46: the CLI reopened this app after an install; say how it went
    loop = Task { [weak self] in
      while let self, !Task.isCancelled {
        await self.refresh()
        try? await Task.sleep(for: .seconds(self.pollSeconds))
      }
    }
  }

  var now: Date { demo == nil ? .now : Demo.now }
  var checking: Bool { status == nil && cliError == nil }
  var workers: [Worker] { status?.workers ?? [] }
  var jobCount: Int { status?.jobs.count ?? 0 }
  func title(_ machine: String?) -> String {
    if status?.isWorker == true { return hostTitle }   // worker: every job runs on this Mac
    guard let m = machine, m != "host" else { return String(localized: "Mac mini") }
    return status?.worker(m)?.title ?? m
  }
  var hostTitle: String { status?.host?.kind ?? String(localized: "Host") }

  func refresh(force: Bool = false) async {
    if let demo { if status == nil { status = Demo.status(demo) }; role = status?.role ?? "host"; history = Demo.history(demo); checkedAt = Demo.now; if quota == nil { await loadQuota() }; if health.isEmpty { await loadHealth() }; if update == nil { await loadUpdate() }; return }
    if let d = try? Data(contentsOf: Paths.config),
       let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
      if let s = o["pollSeconds"] as? Int { pollSeconds = min(max(s, 10), 300) }
      role = o["role"] as? String
      if let n = o["notify"] as? [String: Any], let s = n["longJobSeconds"] as? Int { longJobSeconds = s }
      waitMinutes = (o["queue"] as? [String: Any])?["waitMinutes"] as? Int ?? 60
      cleanGB = (o["clean"] as? [String: Any])?["thresholdGB"] as? Int ?? 20
      keepAwake = (o["worker"] as? [String: Any])?["keepAwake"] as? Bool ?? false
      let q = o["quota"] as? [String: Any]
      quotaAuto = q?["auto"] as? Bool ?? true; quotaMinutes = q?["minutes"] as? Int ?? 5; quotaLow = q?["lowPct"] as? Int ?? 10
      updateAuto = (o["update"] as? [String: Any])?["auto"] as? Bool ?? true
    }
    do { status = try Status.decode(try await cli(["status", "--json"])); cliError = nil }
    catch { cliError = error.localizedDescription }
    checkedAt = .now
    history = JobRecord.parse((try? String(contentsOf: Paths.jobs, encoding: .utf8)) ?? "")
    for w in workers { if let l = w.link { lastLink[w.name] = l } }
    notify()
    await loadBoard(direct: force, fresh: force)
    // A25: the worker app reads its own quota every quota.minutes, which also writes ~/.sidekick/quota.json for the host
    if role != "worker" { await loadHealth() }   // state/health/*.json, written by watch; small files
    // U77: every poll the worker app lets the CLI decide disablesleep; the first one also clears a crash leftover (R90)
    if role == "worker" { await loadAwake() }
    holdAwake(role == "worker" ? awakeHolds(keepAwake: keepAwake, ac: awake?.ac, jobs: awake?.jobs) : [])
    if force || (role == "worker" ? now.timeIntervalSince(quotaAt) >= Double(quotaMinutes * 60) : board?.quota != nil) {
      quotaAt = now; await loadQuota()
    }
    await loadUpdate()   // A44: the file every poll; the app's own check at most hourly, the CLI's gate once a day
  }

  /// board.json from `watch` when it runs; otherwise (R34) the CLI directly, but only when the Board tab asks (`direct`).
  func loadBoard(direct: Bool, fresh: Bool = false) async {
    // S22 (U113-U115): a worker only ever shows the host's filtered copy, never its own harnesses; no copy = empty
    if role == "worker" {
      if demo != nil { board = Demo.workerBoard(); return }
      board = Board.workerCopy(try? Data(contentsOf: Paths.workerBoard)); boardError = nil; return
    }
    if demo != nil {   // review: `-demoBoard stopped` = background report off, `-demoBoard empty` = every column empty
      let k = UserDefaults.standard.string(forKey: "demoBoard")
      board = Demo.board(); reportRunning = k != "stopped"
      if k == "empty" { board?.cards = []; for i in board?.sources.indices ?? 0..<0 { board?.sources[i].ok = true } }
      board?.cards.removeAll { demoActed.contains($0.id) }
      return
    }
    let pid = (try? FileManager.default.destinationOfSymbolicLink(atPath: Paths.watchPid.path)).flatMap { Int32($0) }
    reportRunning = pid.map { kill($0, 0) == 0 } ?? false
    // fresh: right after an action board.json is up to a poll old, so ask the CLI
    if reportRunning, !fresh, let d = try? Data(contentsOf: Paths.board), let b = try? Board.decode(d) { board = b; boardError = nil; return }
    guard direct || board != nil else { return }
    do {
      var b = try Board.decode(try await cli(["board", "--json"]))
      // usage: none without 9router, "not available" on a failed read (AC17)
      if FileManager.default.fileExists(atPath: FileManager.default.homeDirectoryForCurrentUser.appending(path: ".9router/db/data.sqlite").path) {
        b.usage = (try? JSONDecoder.iso.decode(Board.Usage.self, from: try await cli(["usage", "--json"]))) ?? Board.Usage(since: nil, rows: nil)
      }
      board = b; boardError = nil
    } catch { boardError = error.localizedDescription }
  }
  /// R50/R54 (PRD Q18: no password in the app, it runs as the signed-in Mac account). Returns the CLI's result word,
  /// or "error:<message>" when the CLI refused before acting (bad id, empty answer).
  func act(_ a: String, _ c: Board.Card, text: String?) async -> String {
    if demo != nil {
      try? await Task.sleep(for: .milliseconds(600)); demoActed.insert(c.id)
      await loadBoard(direct: true); return a == "close" ? "closed" : "ready"
    }
    let r: String
    do {
      let d = try await cli(["board", a, c.id, "--json"], input: text.map { Data($0.utf8) }, ok: [0, 1, 4])
      r = ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["result"] as? String ?? "failed"
    } catch { r = "error:" + error.localizedDescription }
    await loadBoard(direct: true, fresh: true)
    return r
  }
  var decideCount: Int { board?.cards.filter { $0.state == "decide" }.count ?? 0 }

  /// S15 (AFD A24, A25): board.json.quota when `watch` runs on the host; else, while the page is open (or on a worker,
  /// every quota.minutes), `quota --json`. The CLI keeps its own cache, so a call under quota.minutes sends no request.
  func loadQuota(keychain: Bool = false) async {
    if demo != nil {
      if keychain { quotaReading = true; try? await Task.sleep(for: .milliseconds(900)); quotaReading = false; Demo.keychainAllowed = true }
      quota = Demo.quota(worker: role == "worker"); quotaAuto = UserDefaults.standard.string(forKey: "demoQuota") != "off"
      // review shot `-demoQuota out`: one window used up (0% left) on the MacBook
      if UserDefaults.standard.string(forKey: "demoQuota") == "out", role != "worker" { quota?.machines[1].sources[0].windows?[0].usedPct = 100 }
      // review shots `-demoLow 0 -demoMinutes 60`: the Quota head sentence at its longest and with the icon off
      if let v = UserDefaults.standard.object(forKey: "demoLow") as? Int { quota?.lowPct = v }
      if let v = UserDefaults.standard.object(forKey: "demoMinutes") as? Int { quota?.minutes = v }
      return
    }
    if !keychain, role != "worker", reportRunning, let q = board?.quota { quota = q; quotaError = nil; return }
    guard quotaAuto || keychain else { return }
    quotaReading = true; defer { quotaReading = false }
    do { quota = try Quota.decode(try await cli(keychain ? ["quota", "--json", "--keychain"] : ["quota", "--json"])); quotaError = nil }
    catch { quotaError = error.localizedDescription }
  }
  /// Sources that need a look (D-20 sidebar count): low, out, login, permit, error.
  var quotaProblems: Int {
    guard let q = quota else { return 0 }
    let h = q.machines.first { $0.name == "host" }
    return q.machines.filter { $0.state != "off" && !$0.same(as: h) }.flatMap(\.sources).filter { [.low, .out, .login, .permit, .error].contains($0.state(low: q.lowPct ?? quotaLow, stale: false, reading: false)) }.count
  }

  var hasConfig: Bool { FileManager.default.fileExists(atPath: Paths.config.path) }
  func loadConfig() -> Config? {
    if demo != nil {
      if role == "worker" { var c = Config(role: "worker"); c.worker = .init(keepAwake: true); return c }   // S6 worker (mockup)
      return Demo.config(workers.map(\.name))
    }
    return (try? Data(contentsOf: Paths.config)).flatMap { try? decode(Config.self, $0) }
  }
  /// Saves through the CLI (validate, `.bak`, atomic replace), then reads status again.
  func save(_ c: Config) async throws {
    if demo != nil { try await Task.sleep(for: .milliseconds(600)); return }
    // A41: moving the setting to off releases first; with the setting off `awake` never touches it again
    if c.role == "worker", !c.sleepOff, loadConfig()?.sleepOff == true {
      _ = try? await cli(["awake", "off"], ok: [0, 1])
    }
    _ = try await cli(["config", "set"], input: try c.encoded(keeping: try? Data(contentsOf: Paths.config)))
    await refresh()
  }
  /// `sidekick doctor --json`; with a draft, the CLI reads the draft instead of the saved file (S7 before saving).
  func doctor(_ draft: Config? = nil) async throws -> Doctor {
    if demo != nil { try await Task.sleep(for: .milliseconds(800)); return Demo.doctor(draft ?? loadConfig()) }
    var env: [String: String] = [:]
    if let draft {
      let f = FileManager.default.temporaryDirectory.appending(path: "sidekick-draft-\(UUID().uuidString).json")
      try draft.encoded().write(to: f)
      env["SIDEKICK_CONFIG"] = f.path
      defer { try? FileManager.default.removeItem(at: f) }
      return try decode(Doctor.self, try await cli(["doctor", "--json"], env: env, ok: [0, 1]))
    }
    return try decode(Doctor.self, try await cli(["doctor", "--json"], ok: [0, 1]))
  }
  func sshTest(_ alias: String) async {
    let a = alias.trimmingCharacters(in: .whitespaces)
    guard !a.isEmpty, !sshTesting.contains(a) else { return }
    sshTesting.insert(a); defer { sshTesting.remove(a) }
    if demo != nil {
      try? await Task.sleep(for: .milliseconds(700))
      sshResults[a] = a.hasSuffix("-vpn") && a.hasPrefix("air")
        ? SSHResult(alias: a, ok: false, error: "ssh: connect to host air-vpn port 22: Operation timed out", fix: "(user) on air: System Settings > General > Sharing > Remote Login on")
        : SSHResult(alias: a, ok: true)
      return
    }
    do { sshResults[a] = try decode(SSHResult.self, try await cli(["ssh-test", a], ok: [0, 1])) }
    catch { sshResults[a] = SSHResult(alias: a, ok: false, error: error.localizedDescription, fix: nil) }
  }
  func tools() async throws -> ToolsReport {
    if demo != nil { try await Task.sleep(for: .milliseconds(900)); return Demo.tools(status, synced: demoSynced) }
    return try decode(ToolsReport.self, try await cli(["tools", "--json"]))
  }

  func link(_ w: Worker) -> Link { w.link ?? lastLink[w.name] ?? .lan }

  /// Runs one CLI action; the control shows progress while `pending` holds it (review #7).
  func act(_ args: [String]) {
    let key = args.joined(separator: " ")
    guard !pending.contains(key) else { return }
    pending.insert(key); actionError = nil
    Task {
      if demo != nil {
        try? await Task.sleep(for: .milliseconds(1500))  // long enough to see the button progress state
        status = Demo.apply(args, to: status)
      } else {
        do { _ = try await cli(args) } catch { actionError = error.localizedDescription }
        await refresh()
      }
      pending.remove(key)
      announce(args)
    }
  }
  /// VoiceOver: the state changes without focus moving, so say what happened (review v3 L-2, HIG).
  private func announce(_ args: [String]) {
    let w = args.count > 1 ? title(args[1]) : ""
    let msg: String
    if let e = actionError { msg = e }
    else {
      switch args.first {
      case "switch": msg = args.last == "off" ? String(localized: "\(w) released") : String(localized: "\(w) is a worker again")
      case "remount": msg = String(localized: "Shared SSD connected again")
      case "check": msg = status?.worker(args[1])?.up == .up ? String(localized: "\(w) reachable again") : String(localized: "\(w) still unreachable")
      default: return
      }
    }
    AccessibilityNotification.Announcement(msg).post()
  }
  func setWorker(_ w: Worker, on: Bool) { act(["switch", w.name, on ? "on" : "off"]) }
  func isPending(_ args: [String]) -> Bool { pending.contains(args.joined(separator: " ")) }

  /// First time a problem was seen, so the UI can say "since 14:30" without the CLI storing it.
  private func since(_ key: String) -> Date { if let d = firstSeen[key] { return d }; firstSeen[key] = now; return now }

  var problems: [Problem] {
    var out: [Problem] = []
    if demo == nil && !hasConfig {
      return [Problem(kind: .setup, worker: nil, title: String(localized: "Sidekick is not set up yet"),
                      body: String(localized: "Answer a few questions so Sidekick knows your workers and data folder."),
                      button: String(localized: "Set up Sidekick"), args: nil)]
    }
    if let e = cliError {
      out.append(Problem(kind: .cli, worker: nil, title: String(localized: "The sidekick CLI is not answering"), body: e,
                         button: String(localized: "Refresh"), args: nil))
    }
    guard let s = status else { return out }
    let others = s.workers.filter { $0.up == .up }.count > 0
    for w in s.workers where w.up == .down && !w.locked {   // locked has its own line in the Overview list (T51)
      out.append(Problem(kind: .unreachable, worker: w.name, title: String(localized: "\(w.title) unreachable"),
                         body: others ? String(localized: "New jobs go to the other workers.") : String(localized: "New jobs run on this Mac."),
                         button: String(localized: "Try again"), args: ["check", w.name]))
    }
    for w in s.workers where w.up == .up && w.ssd == false && w.path != "vpn" {   // K32 U108: run uses rsync over vpn, no mount
      out.append(Problem(kind: .ssd, worker: w.name, title: String(localized: "Shared SSD disconnected"),
                         body: String(localized: "\(w.title) cannot open files on the shared drive until it is back."),
                         button: String(localized: "Reconnect SSD"), args: ["remount", w.name]))
    }
    for w in s.workers where w.up == .up {
      for (p, ok) in (w.ports ?? [:]).sorted(by: { $0.key < $1.key }) where !ok {
        out.append(Problem(kind: .port, worker: w.name, title: String(localized: "Model proxy down on \(w.title)"),
                           body: String(localized: "Port \(p) is not forwarded, so jobs there cannot reach the proxy on the host."),
                           button: String(localized: "Refresh"), args: nil))
      }
    }
    return out
  }
  var top: Problem? { problems.first }
  /// "a, b and c" in EN (mockup), "a, b, dan c" in ID (PUEBI comma before dan, review D B-8).
  static func andList(_ l: [String]) -> String {
    guard l.count > 1 else { return l.first ?? "" }
    let sep = l.count > 2 ? String(localized: "list.and3", defaultValue: " and ") : String(localized: " and ")
    return l.dropLast().joined(separator: ", ") + sep + l.last!
  }

  /// S3 v1.3 (D-26): warn lines under the headline, each symbol + sentence + hint; the menu bar icon is unchanged (K23).
  struct LookAt: Identifiable, Equatable { var sym: String, title: String, hint: String; var id: String { title } }
  var lookAt: [LookAt] {
    var out: [LookAt] = []
    if let q = quota {
      let low = q.lowPct ?? quotaLow
      let h = q.machines.first { $0.name == "host" }
      for m in q.machines where m.state != "off" && !m.same(as: h) {
        let on = m.name == "local" || m.name == "host" ? hostTitle : title(m.name)
        for s in m.sources {
          switch s.state(low: low, stale: false, reading: false) {
          case .low, .out:
            guard let w = s.wins.min(by: { $0.usedPct > $1.usedPct }) else { continue }
            let left = max(0, Int((100 - w.usedPct).rounded()))
            out.append(LookAt(sym: left == 0 ? "xmark.octagon.fill" : "exclamationmark.triangle.fill",
                              title: String(localized: "\(sourceTitle(s.name)) on \(on): \(left)% left in the \(windowAdj(w.name)) window"),
                              hint: w.resetAt.map { String(localized: "Resets \(hm($0)).") } ?? ""))
          case .login:
            out.append(LookAt(sym: "person.crop.circle.badge.exclamationmark", title: String(localized: "\(sourceTitle(s.name)) on \(on) needs login"),
                              hint: String(localized: "Open \(sourceTitle(s.name)) CLI once on \(on).")))
          default: break
          }
        }
      }
    }
    for w in workers where !w.locked && w.up == .up {
      guard let h = health[w.name], lookCount(h.warns.count, sync[w.name]) > 0 else { continue }   // B-10
      let names: [String: String] = ["thermal": String(localized: "heat"), "disk": String(localized: "disk"), "autoUpdate": String(localized: "automatic macOS updates"),
                                     "app": String(localized: "an older app"), "battery": String(localized: "battery"), "rebooted": String(localized: "a restart"),
                                     "sleepDisabled": String(localized: "a sleep setting")]
      let list = h.warns.map { names[$0] ?? $0 } + (sync[w.name]?.state == "failed" ? [String(localized: "an app update")] : [])
      let joined = Store.andList(list)
      out.append(LookAt(sym: "exclamationmark.triangle",
                        title: list.count == 1 ? String(localized: "\(w.title): 1 item to look at") : String(localized: "\(w.title): \(list.count) items to look at"),
                        hint: String(localized: "\(joined.prefix(1).uppercased() + joined.dropFirst()). See Workers.")))
    }
    for w in workers where w.locked {
      out.append(LookAt(sym: "lock", title: String(localized: "\(w.title) has been at its password screen since \(w.since.map(hm) ?? "?")"),
                        hint: String(localized: "Type the password on the \(w.title). Sidekick reconnects by itself.")))
    }
    return out
  }
  func ssdSince(_ w: Worker) -> Date { demo != nil ? Demo.ssdLost : since("ssd-\(w.name)") }
  func run(_ p: Problem) {
    if p.kind == .setup { setupRequested += 1 } else if let a = p.args { act(a) } else { Task { await refresh() } }
  }

  var unseenFailures: Int { history.filter { $0.isProblem && $0.start > seenFailuresAt }.count }
  func markFailuresSeen() {
    seenFailuresAt = now
    if demo == nil { UserDefaults.standard.set(seenFailuresAt, forKey: "seenFailuresAt") }
  }

  /// R9 / AC5: one notification when a problem appears, not one per poll; jobs follow R25 (R27). A worker posts nothing (U11).
  private func notify() {
    guard role != "worker" else { return }
    let keys = Set(problems.map(\.key))
    for p in problems where !notified.contains(p.key) { post(p.key, p.title, p.body) }
    notified = notified.intersection(keys).union(keys)
    firstSeen = firstSeen.filter { keys.contains($0.key) }
    if let seen = seenEvents {   // first read: every job already in the file counts as sent, like `watch`
      for (r, n) in JobRecord.notices(history, seen: seen, long: longJobSeconds) {
        let m = title(r.machine), d = r.durationMs.map { fmtDur($0 / 1000) }
        switch n {
        case .start: post(r.id + " s", String(localized: "Job started: \(r.name)"), m)
        case .done: post(r.id + " e", String(localized: "Job finished: \(r.name)"), [m, d].compactMap { $0 }.joined(separator: " · "))
        case .failed where r.outcome == .expired:
          post(r.id + " e", String(localized: "Job expired: \(r.name)"), String(localized: "Not run: waited \(fmtWaited(r.waitMs))"))
        case .failed: post(r.id + " e", String(localized: "Job failed: \(r.name)"), [m, r.exit.map { String(localized: "Exit \($0)") }, d].compactMap { $0 }.joined(separator: " · "))
        }
      }
    }
    seenEvents = JobRecord.events(history)
  }
  private func post(_ id: String, _ title: String, _ body: String) {
    let c = UNMutableNotificationContent(); c.title = title; c.body = body
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }
}

extension JSONDecoder { static var iso: JSONDecoder { let j = JSONDecoder(); j.dateDecodingStrategy = .iso8601; return j } }

/// U95: the caffeinate holds of worker.keepAwake: -s always (it only holds on power), -i on battery while a job runs.
func awakeHolds(keepAwake: Bool, ac: Bool?, jobs: Int?) -> [String] {
  guard keepAwake else { return [] }
  return ac == false && (jobs ?? 0) > 0 ? ["-s", "-i"] : ["-s"]
}

enum SelfCheck {
  @MainActor static func run() {
    let l = """
    {"id":"a","event":"start","ts":"2026-11-27T13:00:00+08:00","cmd":"make","dir":"/w","machine":"macbook","fallback":false}
    {"id":"b","event":"start","ts":"2026-11-27T13:05:00+08:00","cmd":"x","dir":"/w","machine":"host","fallback":true}
    {"id":"a","event":"end","ts":"2026-11-27T13:01:00+08:00","exit":1,"durationMs":60000,"status":"failed"}
    {"id":"b","event":"end","ts":"2026-11-27T13:06:00+08:00","exit":0,"durationMs":1000,"status":"ok"}
    {"id":"c","event":"end","ts":"2026-11-27T13:10:00+08:00","cmd":"y","machine":null,"exit":3,"durationMs":0,"status":"rejected"}
    {"id":"d","event":"start","ts":"2026-11-27T13:20:00+08:00","cmd":"z"}
    {"id":"e","event":"sta
    """
    let r = JobRecord.parse(l)
    precondition(r.map(\.id) == ["d", "c", "b", "a"], "order/merge: \(r.map(\.id))")
    precondition(r.map(\.outcome) == [.running, .rejected, .onHost, .failed])
    precondition(r[3].cmd == "make" && r[3].durationMs == 60000 && r[3].machine == "macbook")
    precondition(JobRecord.parse(l, keep: 2).count == 2)
    let s = try! Status.decode(Data(#"""
    {"ts":"2026-11-27T13:45:00+08:00","role":"host","dataRoot":"/Volumes/W","dataFreeBytes":1000,
     "host":{"kind":"Mac mini","ssd":true,"ports":{"20128":true},"load":1,"memFreePct":50,"diskFree":"1Gi","cpuPct":40,"memFreeBytes":5,"diskFreeBytes":6,"iface":null},
     "workers":[{"name":"a","kind":"MacBook Air","switch":"off","reason":"unreachable","since":"2026-11-27T13:40:00+08:00","path":null,"latencyMs":null,"ssd":null,"ports":{},"busy":false},
                {"name":"b","kind":null,"switch":"off","reason":"manual","since":null,"path":null,"busy":false},
                {"name":"c","switch":"on","reason":null,"path":"lan","iface":"Wi-Fi","latencyMs":4.2,"ssd":false,"ports":{"20128":false},"busy":true}],
     "jobs":[{"id":"j","cmd":"x","dir":"/Volumes/W/p","startedAt":"2026-11-27T13:44:00+08:00","machine":"host","pid":1}]}
    """#.utf8))
    precondition(s.workers.map(\.up) == [.down, .off, .up] && s.workers.map(\.wanted) == [true, false, true])
    precondition(s.workers[2].link == .wifi && s.usedElsewhere(s.workers[2]) && !s.usedElsewhere(s.workers[0]))
    precondition(shortDir("/Volumes/W/p/q", root: "/Volumes/W") == "p/q")
    // 3 significant digits, max 1 decimal (review v3 S3-b); the decimal mark follows the locale, so compare without it
    let b: [(Int64, String)] = [(12_440_000_000, "12.4 GB"), (318_200_000_000, "318 GB"), (1_210_000_000_000, "1.2 TB"), (999_700_000_000, "1 TB"),
                                (99_970_000_000, "100 GB"), (5, "5 B")]
    for (v, s) in b { precondition(fmtBytes(v)?.replacingOccurrences(of: ",", with: ".") == s, "\(v) → \(fmtBytes(v) ?? "nil")") }
    for k in Demo.scenes.dropFirst() { precondition(Demo.status(k) != nil, k) }
    precondition(Demo.apply(["switch", "macbook", "off"], to: Demo.status("1w-normal"))?.workers[0].up == .off)
    // config round trip: fields the app does not edit survive, empty optionals are dropped (S6 writes the user's file)
    let raw = #"{"version":1,"role":"host","dataRoot":" /Volumes/W ","pollSeconds":30,"notify":{"longJobSeconds":60},"tools":{"exclude":[]},"share":{"url":""},"workers":[{"name":"mb","lan":"mb-lan","cable":"","tags":["a"," "],"cableHostOverride":"x"}]}"#
    let c = try! JSONDecoder().decode(Config.self, from: Data(raw.utf8))
    let o = try! JSONSerialization.jsonObject(with: try! c.encoded()) as! [String: Any]
    let w0 = (o["workers"] as! [[String: Any]])[0]
    precondition(o["dataRoot"] as? String == "/Volumes/W" && o["share"] == nil && o["tools"] == nil, "\(o)")
    precondition(w0["cable"] == nil && w0["tags"] as? [String] == ["a"] && w0["cableHostOverride"] as? String == "x" && w0["id"] == nil, "\(w0)")
    let old = #"{"telegram":{"chatId":"42"},"files":[{"path":"~/a"}],"tools":{"exclude":["z"],"versions":[{"check":"c"}]},"share":{"url":"smb://x"}}"#
    let m = try! JSONSerialization.jsonObject(with: try! c.encoded(keeping: Data(old.utf8))) as! [String: Any]
    let mt = m["tools"] as? [String: Any]
    precondition((m["telegram"] as? [String: Any])?["chatId"] as? String == "42" && m["files"] != nil && m["share"] == nil, "\(m)")
    precondition(mt?["versions"] != nil && mt?["exclude"] == nil && m["dataRoot"] as? String == "/Volumes/W", "\(m)")
    // T18 Settings: summaryTime, lang, web.port and board.exclude are the app's; chatId stays the CLI's
    var c2 = c; c2.telegram = .init(summaryTime: " 07:30 ", lang: nil); c2.web = .init(port: 8765); c2.board = .init(exclude: [" x ", ""])
    let m2 = try! JSONSerialization.jsonObject(with: try! c2.encoded(keeping: Data(#"{"telegram":{"chatId":"42","lang":"id"},"web":{"port":1}}"#.utf8))) as! [String: Any]
    precondition(m2["telegram"] as? [String: String] == ["chatId": "42", "summaryTime": "07:30"], "\(m2)")
    precondition((m2["web"] as? [String: Int])?["port"] == 8765 && (m2["board"] as? [String: [String]])?["exclude"] == ["x"], "\(m2)")
    var c3 = c2; c3.web = nil; c3.board = nil; c3.telegram = nil
    let m3 = try! JSONSerialization.jsonObject(with: try! c3.encoded(keeping: Data(#"{"telegram":{"chatId":"42"},"web":{"port":1},"board":{"exclude":["y"]}}"#.utf8))) as! [String: Any]
    precondition(m3["web"] == nil && m3["board"] == nil && m3["telegram"] as? [String: String] == ["chatId": "42"], "\(m3)")
    precondition(strings(" a, ,b ") == ["a", "b"] && ports("20128, x, 70000") == [20128] && validName("mac-1") && !validName("Mac"))
    // menu bar glyph v4 mapping: worker c is Wi-Fi up, a is unreachable, b is off
    precondition(menuBarState([s.workers[2]]) == (.other, 1) && menuBarState([s.workers[0]]) == (.down, 1) && menuBarState([s.workers[1]]) == (.off, 1))
    var tb = s.workers[2]; tb.path = "cable"
    precondition(menuBarState([tb]) == (.tb, 1) && menuBarState([s.workers[2], tb]) == (.tb, 2) && menuBarState(s.workers) == (.down, 3))
    precondition(menuBarState([s.workers[1], s.workers[1]]) == (.off, 2) && menuBarState([]) == (.tb, 1))
    // T17: label/kind/quiet from jobs.jsonl (BSD §6.1)
    let lj = JobRecord.parse(#"{"id":"q","event":"start","ts":"2026-11-27T13:00:00+08:00","cmd":"c","label":"render promo","kind":"external","quiet":true}"#)[0]
    precondition(lj.label == "render promo" && lj.kind == "external" && lj.quiet && lj.name == "render promo" && r[0].name == "z" && r[0].label == nil)
    // R25 U1 U2: rules of `watch`, applied to the app's notifications (R27)
    func rec(_ id: String, _ st: String?, _ sec: Int, q: Bool = false) -> JobRecord { JobRecord(id: id, exit: st == "ok" ? 0 : 1, durationMs: st == nil ? nil : sec * 1000, status: st, quiet: q) }
    let h = [rec("run", nil, 0), rec("fast", "ok", 3), rec("long", "ok", 90), rec("qok", "ok", 90, q: true), rec("qbad", "failed", 2, q: true), rec("rej", "rejected", 0)]
    func ns(_ long: Int, _ seen: Set<String> = []) -> [String] { JobRecord.notices(h, seen: seen, long: long).map { "\($0.0.id):\($0.1)" } }
    precondition(ns(0) == ["run:start", "fast:done", "long:done", "qbad:failed"], "\(ns(0))")
    precondition(ns(60) == ["long:done", "qbad:failed"], "\(ns(60))")
    precondition(ns(0, ["long s", "fast s", "fast e"]) == ["run:start", "long:done", "qbad:failed"] && ns(0, JobRecord.events(h)).isEmpty)
    // worker status (BSD §6.7): running.json jobs carry since and label; the ps fallback only elapsed
    let ws = try! Status.decode(Data(#"""
    {"ts":"2026-11-29T13:00:00+08:00","role":"worker","cpuPct":12,"memFreeBytes":5,"diskFreeBytes":6,"ssd":true,"ports":{},
     "jobs":[{"id":"j","label":"render promo","cmd":"npx x","since":"2026-11-29T12:57:00+08:00"},{"cmd":"make","elapsed":"1-01:02:03"}]}
    """#.utf8))
    precondition(ws.isWorker && ws.workers.isEmpty && ws.host?.ssd == true && ws.jobs[0].label == "render promo" && ws.jobs[0].startedAt == Demo.d("29T12:57:00"))
    precondition(ws.ts.timeIntervalSince(ws.jobs[1].startedAt) == 90123 && RunningJob.seconds("05:07") == 307 && !s.isWorker)
    // R22: tail reads the end of a large log only, \r progress counts as a line
    let lf = FileManager.default.temporaryDirectory.appending(path: "sidekick-selftest-\(UUID().uuidString).log")
    try! Data(((1...20000).map { "line \($0)" }.joined(separator: "\n") + "\nx\ry\n").utf8).write(to: lf)
    precondition(tail(lf, 5) == ["line 19998", "line 19999", "line 20000", "x", "y"], "\(tail(lf, 5))")
    try! Data("a\n\n\u{1B}[32mb\u{1B}[0m".utf8).write(to: lf)
    precondition(tail(lf, 5) == ["a", "b"] && tail(lf.appending(path: "none"), 5).isEmpty)
    try? FileManager.default.removeItem(at: lf)
    let g = menuBarImage(.tb, count: 2, dim: false, problem: false, label: "x")
    precondition(g.isTemplate && g.size == NSSize(width: 22, height: 16) && g.representations.map(\.pixelsWide) == [22, 44])
    // T18 board: design data decodes, column order, Stuck reasons, sources read, compact token numbers
    let bd = Demo.board()!
    precondition(Board.states.map { bd.cards($0).count } == [2, 5, 12, 3] && bd.sourcesRead == 8, "\(Board.states.map { bd.cards($0).count })")
    precondition(bd.cards("decide").map(\.agent) == ["reviewer", "frontend"] && bd.cards("done").first?.agent == "reviewer")
    precondition(bd.cards("stuck").first?.exit == 1 && bd.title("host") == "Mac mini" && bd.title("mac-studio") == "Mac Studio" && bd.off("macbook-air"))
    precondition(bd.dev("macbook-pro") == .laptop && bd.dev("host") == .mini && bd.usage?.rows?.count == 3)
    precondition(fmtWait(3 * 3600 + 10 * 60) == String(localized: "\(3) h \(10) min") && fmtWait(24 * 60) == String(localized: "\(24) min"))
    precondition(fmtTokens(1_240_000).hasPrefix("1") && fmtTokens(0) == "0")
    let bad = try? Board.decode(Data(#"{"ts":"2026-11-29T14:32:00+08:00","sources":[],"cards":[],"usage":{"since":null,"rows":null,"error":"x"}}"#.utf8))
    precondition(bad?.usage?.rows == nil && bad?.usage != nil && bad?.workers == nil)
    // T38: v1.2 card fields, one main action, only t.me links open, D-15 result words, config keys kept
    let ca = bd.cards.first { $0.id == "hermes-kanban:t_ex01" }!, cs = bd.cards.first { $0.id == "hermes-kanban:t_ex04" }!
    precondition(ca.main == "answer" && ca.chatURL != nil && ca.stale == false && cs.main == "resume" && cs.stale == true && bd.staleDays == 7)
    var cx = ca; cx.chat = "file:///etc/passwd"; precondition(cx.chatURL == nil && bd.cards("working").allSatisfy { $0.main == nil && $0.acts.isEmpty })
    precondition(actionNote("ready", "answer", agent: "x").tone == .ok && actionNote("partial", "answer", agent: "x").tone == .warn)
    precondition(actionNote("children", "close", agent: "x").tone == .fail && actionNote("error:boom", "close", agent: "x").text == "boom")
    precondition(fmtDays(9 * 86400 + 5) == String(localized: "\(9) days") && fmtDays(10) == String(localized: "1 day"))
    var c4 = c2; c4.board = .init(exclude: nil, bots: ["infra": "PerumBot"], staleDays: 9); c4.web = .init(port: 8765, login: false)
    let m4 = try! JSONSerialization.jsonObject(with: try! c4.encoded(keeping: Data(#"{"web":{"port":1,"login":true,"sessionMinutes":60}}"#.utf8))) as! [String: Any]
    let w4 = m4["web"] as! [String: Any], b4 = m4["board"] as! [String: Any]
    precondition(w4["login"] == nil && w4["sessionMinutes"] as? Int == 60 && b4["staleDays"] as? Int == 9 && (b4["bots"] as? [String: String]) == ["infra": "PerumBot"], "\(m4)")
    precondition(bots(" infra = PerumBot , x, perumnet=@Atlas_bot ") == ["infra": "PerumBot", "perumnet": "Atlas_bot"] && bots("") == nil)
    // T57: queue[], running/maxJobs/waiting, locked, expired with waitMs (BSD 9.3, 9.6)
    let qs = try! Status.decode(Data(#"""
    {"ts":"2026-12-02T14:32:00+08:00","role":"host","workers":[{"name":"a","switch":"on","running":2,"maxJobs":2,"waiting":3},
     {"name":"b","switch":"off","reason":"locked","since":"2026-12-02T13:58:00+08:00"},{"name":"c","switch":"on","running":1,"maxJobs":2,"waiting":0}],
     "queue":[{"id":"q1","kind":"run","label":null,"cmd":"make","workers":["a","c"],"since":"2026-12-02T14:05:00+08:00","pos":1}],"jobs":[]}
    """#.utf8))
    precondition(qs.queue.map(\.pos) == [1] && qs.queue[0].workers == ["a", "c"] && qs.workers.map(\.full) == [true, false, false])
    precondition(qs.workers[1].locked && qs.workers[1].up == .down && qs.workers[1].wanted && !s.workers[0].locked)
    let ex = JobRecord.parse(#"{"id":"x","event":"end","ts":"2026-12-02T12:47:00+08:00","cmd":"ffmpeg","machine":null,"exit":null,"durationMs":0,"status":"expired","waitMs":3600000,"workers":["a"]}"#)[0]
    precondition(ex.outcome == .expired && ex.isProblem && ex.failed && ex.waitMs == 3_600_000 && ex.workers == ["a"])
    var c5 = c2; c5.queue = .init(waitMinutes: 0)
    let m5 = try! JSONSerialization.jsonObject(with: try! c5.encoded(keeping: Data(#"{"queue":{"waitMinutes":30}}"#.utf8))) as! [String: Any]
    precondition((m5["queue"] as? [String: Int]) == ["waitMinutes": 0], "\(m5)")
    c5.queue = .init(waitMinutes: 60)
    precondition((try! JSONSerialization.jsonObject(with: try! c5.encoded(keeping: Data(#"{"queue":{"waitMinutes":30}}"#.utf8))) as! [String: Any])["queue"] == nil)
    // T46: BSD 9.2 decodes; D-22 states from used %; C-4 fold only on identical numbers
    let qd = Demo.quota(worker: false)!
    precondition(qd.machines.map(\.name) == ["host", "macbook", "studio", "air"] && qd.lowPct == 10)
    let qh = qd.machines[0]
    precondition(qh.sources.map { $0.state(low: 10, stale: false, reading: false) } == [.low, .ok, .ok], "\(qh.sources.map { $0.state(low: 10, stale: false, reading: false) })")
    precondition(qd.machines[1].same(as: qh) && !qd.machines[2].same(as: qh) && !qh.same(as: qh))
    precondition(qd.machines[2].sources[1].state(low: 10, stale: false, reading: false) == .login && qh.sources[0].state(low: 0, stale: false, reading: false) == .ok)
    var full = qh.sources[0]; full.windows![0].usedPct = 100
    precondition(full.state(low: 10, stale: false, reading: false) == .out && qh.sources[1].state(low: 10, stale: true, reading: false) == .stale)
    var mb = qd.machines[1]; mb.sources[0].windows![0].usedPct = 90; precondition(!mb.same(as: qh))
    precondition(windowTitle("7d opus") == String(localized: "7 days") + " · Opus" && sourceTitle("openrouter") == "OpenRouter")
    let rl = resetLines(Demo.d13("15:10:00"), now: Demo.d13("14:32:00"))
    precondition(rl.1 == String(localized: "in \(fmtWait(38 * 60))"), rl.1)
    // T46: quota.* round trip keeps quota.keychain (CLI-owned), defaults are not written
    var c6 = Config(); c6.quota = .init(auto: true, minutes: 15, lowPct: 10, exclude: [" openrouter "])
    let m6 = try! JSONSerialization.jsonObject(with: try! c6.encoded(keeping: Data(#"{"quota":{"keychain":true,"lowPct":20}}"#.utf8))) as! [String: Any]
    let q6 = m6["quota"] as! [String: Any]
    precondition(q6["keychain"] as? Bool == true && q6["minutes"] as? Int == 15 && q6["lowPct"] == nil && q6["auto"] == nil
                 && q6["exclude"] as? [String] == ["openrouter"], "\(q6)")
    // T51: BSD 9.4/9.5 decode, card order (B1), maxJobs 2 / keepAwake false not written, installer rule
    let hd = Demo.health
    precondition(hd["studio"]?.warns == ["thermal", "disk", "autoUpdate", "app"] && hd["macbook"]?.cores == 10 && hd["air"]?.state == "locked")
    precondition(Demo.stats?.workers.map(\.seconds) == [36000, 81600, 11160])
    precondition([HCardState.healthy, .locked, .off, .problems].sorted() == [.locked, .problems, .healthy, .off])
    var c7 = Config(); c7.workers = [.init(name: "a", lan: "a", maxJobs: 2), .init(name: "b", lan: "b", maxJobs: 3)]; c7.worker = .init(keepAwake: false)
    let m7 = try! JSONSerialization.jsonObject(with: try! c7.encoded()) as! [String: Any]
    precondition((m7["workers"] as! [[String: Any]]).map { $0["maxJobs"] as? Int } == [nil, 3] && m7["worker"] == nil, "\(m7)")
    let si = suhuInstaller(user: "me")
    precondition(si.contains(suhuRule(user: "me")) && si.contains("visudo -cf") && suhuRule(user: "me") == #"me ALL=(root) NOPASSWD: /usr/local/sbin/sidekick-suhu """#)
    // K25: on by default (v1.3.1); the user's choice is written either way so a later default change keeps it, no key = default.
    // root's pattern check takes the exact line and refuses a one-letter change or a name instead of the id (TRD §15.4 butir 12).
    func w8(_ c: Config) -> [String: Bool]? { (try! JSONSerialization.jsonObject(with: try! c.encoded()) as! [String: Any])["worker"] as? [String: Bool] }
    var c8 = Config(role: "worker"); precondition(w8(c8) == nil && c8.sleepOff)
    c8.worker = .init(keepAwake: nil, disableSleep: false); precondition(w8(c8) == ["disableSleep": false] && !c8.sleepOff)
    c8.worker = .init(keepAwake: nil, disableSleep: true); precondition(w8(c8) == ["disableSleep": true] && c8.sleepOff)
    func rootCheck(_ l: String) -> Int32 {
      let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", "set -eu; l=\"$1\"; " + awakeCheck, "sh", l]
      try! p.run(); p.waitUntilExit(); return p.terminationStatus
    }
    let good = "#501" + awakeTail
    precondition(rootCheck(good) == 0 && rootCheck(good.replacingOccurrences(of: "disablesleep 1", with: "disablesleep 2")) == 3
                 && rootCheck("me" + awakeTail) == 3 && rootCheck("#5x1" + awakeTail) == 3 && rootCheck(good + ", /bin/sh") == 3)
    let ai = awakeInstaller(line: good)
    precondition(ai.contains("visudo -cf") && ai.contains("/var/root/") && ai.contains("-m 440") && ai.contains("rm -f /etc/sudoers.d/sidekick-awake"))
    // U65: the root-only check passes system folders, refuses a folder this account owns or a group-writable one,
    // skips a missing path; both installers run it before they write. Runs /bin/sh on stat only.
    func ro(_ ps: String...) -> Int32 {
      let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", rootOnly + "; ro \"$@\"", "sh"] + ps
      p.standardError = FileHandle.nullDevice; try! p.run(); p.waitUntilExit(); return p.terminationStatus
    }
    let mine = NSTemporaryDirectory() + "sk-u65-\(getpid())"
    try! FileManager.default.createDirectory(atPath: mine, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(atPath: mine) }
    precondition(ro("/usr/bin", "/etc", mine + "/none") == 0 && ro("/usr/bin", mine) == 5 && ro("/private/tmp") == 5)
    precondition(si.contains("ro /usr/local /usr/local/sbin /usr/local/sbin/sidekick-suhu /etc/sudoers.d") && ai.contains("ro /var/root /etc/sudoers.d"))
    precondition(si.range(of: "ro /usr/local")!.lowerBound < si.range(of: "install -o root")!.lowerBound && ai.range(of: "ro /var/root")!.lowerBound < ai.range(of: "mktemp")!.lowerBound)
    // review D: B-4 adjective window, B-5 one bar scale, B-6 break drops the "·", B-8 list joining
    precondition(windowAdj("5h") == String(localized: "5-hour") && windowAdj("7d opus") == String(localized: "7-day") + " · Opus")
    let sw = Demo.stats!.workers, dd = Array(Set(sw.flatMap { $0.days.map(\.day) }))
    let peak = sw.flatMap(\.days).map { Double($0.seconds) / 3600 }.max()!
    precondition(Bars.top(dd, sw) == max(1, peak) && Bars.top(dd, []) == 1)
    precondition(wrapAtLastDot("2 of 2 jobs · full · 3 waiting") == "2 of 2 jobs · full\n3 waiting" && wrapAtLastDot("No jobs") == "No jobs")
    precondition(Store.andList(["a"]) == "a" && Store.andList(["a", "b"]) == "a" + String(localized: " and ") + "b"
                 && Store.andList(["a", "b", "c"]) == "a, b" + String(localized: "list.and3", defaultValue: " and ") + "c")
    // v1.3.3 T65: BSD 10.3 decodes, the demo states, update.* round trip (defaults not written, other keys kept)
    let ui = try! UpdateInfo.decode(Data(#"{"checkedAt":"2026-12-04T09:00:00+08:00","okAt":null,"error":null,"current":"1.3.2","cli":"1.3.2","latest":"1.3.3","available":true,"publishedAt":"2026-12-05T02:00:00Z","url":"https://x","notes":"a","digest":null,"blocked":null,"devCli":true}"#.utf8))
    precondition(ui.newer && ui.devCli == true && ui.latest == "1.3.3" && ui.publishedAt != nil)
    precondition(Demo.update("available", worker: false)?.newer == true && Demo.update("latest", worker: false)?.newer == false && Demo.update("failed", worker: false)?.error == "timeout")
    var c9 = Config(); c9.update = .init(auto: false, syncWorkers: true)
    let m9 = try! JSONSerialization.jsonObject(with: try! c9.encoded(keeping: Data(#"{"update":{"auto":true,"future":1}}"#.utf8))) as! [String: Any]
    precondition((m9["update"] as? [String: Int]) == ["auto": 0, "future": 1], "\(m9)")
    c9.update = .init(auto: true, syncWorkers: nil); precondition((try! JSONSerialization.jsonObject(with: try! c9.encoded()) as! [String: Any])["update"] == nil)
    // design review B-3: known install stages are mapped (no "job(s)", no --force); unknown lines pass through
    precondition(Store.stageText("downloading Sidekick 1.3.3") == String(localized: "Downloading Sidekick \("1.3.3")…"))
    precondition(Store.stageText("waiting for 2 running or queued job(s) to finish (sidekick update --force skips this)") == String(localized: "Waiting for \(2) jobs to finish. Installing starts by itself after that."))
    precondition(!Store.stageText("waiting for 1 running or queued job(s) to finish (sidekick update --force skips this)").contains("--force"))
    precondition(Store.stageText("sha256 matches") == String(localized: "Download is intact.") && Store.stageText("bundle checked") == String(localized: "App checked.") && Store.stageText("x y") == "x y")
    // K30 T70 (AC75, AC78): band from the shown (rounded) left; every band token >= 4.5:1 on surface, canvas, raised; bar fill cautionFill >= 3:1
    precondition([100, 71].allSatisfy { band(Double($0)) == .ok } && [70, 30].allSatisfy { band(Double($0)) == .caution } && [29, 1, 0].allSatisfy { band(Double($0)) == .fail })
    precondition(band(70.4) == .caution && band(29.5) == .caution && band(70.6) == .ok)
    for dark in [false, true] {
      let t = T(dark ? .dark : .light)
      for (n, c) in [("ok", t.ok), ("caution", t.caution), ("fail", t.fail)] { for (b, bg) in [("surface", t.surface), ("canvas", t.canvas), ("raised", t.raised)] {
        precondition(contrast(c, bg) >= 4.5, "\(n) on \(b) dark=\(dark): \(contrast(c, bg))") } }
      for (b, bg) in [("surface", t.surface), ("canvas", t.canvas), ("raised", t.raised)] {
        precondition(contrast(t.cautionFill, bg) >= 3, "cautionFill on \(b) dark=\(dark): \(contrast(t.cautionFill, bg))") }
    }
    // v1.3.5 T75 (AC82; TRD U95, U96, U107, U108): second hold, Awake cell per reason, may-be-asleep hint, SSD row on vpn
    precondition(awakeHolds(keepAwake: true, ac: true, jobs: 1) == ["-s"] && awakeHolds(keepAwake: true, ac: false, jobs: 1) == ["-s", "-i"]
                 && awakeHolds(keepAwake: true, ac: false, jobs: 0) == ["-s"] && awakeHolds(keepAwake: false, ac: false, jobs: 2).isEmpty)
    let aw = try! JSONDecoder().decode(Awake.self, from: Data(#"{"want":1,"reason":"job","ac":false,"jobs":2}"#.utf8))
    precondition(aw.ac == false && aw.jobs == 2)
    func hh(_ j: String) -> Health { try! Health.decode(Data((#"{"name":"m","state":"ok","battery":{"pct":80,"ac":false},"keepAwake":true,"#  + j + "}").utf8)) }
    precondition(awakeText(hh(#""sleepDisabled":true,"sleepAuto":true,"sleepReason":"on""#), running: 0) == (String(localized: "Stays awake, lid closed too"), String(localized: "by Sidekick, plugged in")))
    precondition(awakeText(hh(#""sleepDisabled":true,"sleepAuto":true,"sleepReason":"job""#), running: 1).1 == String(localized: "by Sidekick, job on battery"))
    precondition(awakeText(hh(#""sleepDisabled":false,"sleepReason":"on-battery""#), running: 0) == (String(localized: "Sleeps as usual"), String(localized: "on battery, no job")))
    precondition(awakeText(hh(#""sleepDisabled":false"#), running: 1) == (String(localized: "Awake while the job runs"), String(localized: "may sleep if the lid closes")))
    precondition(awakeText(hh(#""sleepDisabled":false"#), running: 0) == (String(localized: "Sleeps when the lid closes"), String(localized: "on battery")))
    precondition(lostHint(hh(#""sleepReason":"on-battery""#)) == String(localized: "Last seen on battery with no job, so it may be asleep.") + " " + String(localized: "New jobs go to the other workers.")
                 && lostHint(hh(#""sleepReason":"on""#)) == String(localized: "New jobs go to the other workers.") && lostHint(nil) == String(localized: "New jobs go to the other workers."))
    var vs = s; vs.workers[2].path = "vpn"
    precondition(Services(s: vs, t: T(.light), compact: false).lost.isEmpty && Services(s: vs, t: T(.light), compact: false).unmounted.map(\.name) == ["c"]
                 && Services(s: s, t: T(.light), compact: false).lost.map(\.name) == ["c"] && Services(s: s, t: T(.light), compact: false).unmounted.isEmpty)
    // v1.3.5 T79 (AC90, TRD U103): the Quota head sentence explains the colours; the icon part follows quota.lowPct
    precondition(quotaHead(10) == String(localized: "Left of each window: green above 70%, yellow 30 to 70%, red below 30%.") + " " + String(localized: "Warning icon below \(10)%."))
    precondition(quotaHead(0).hasSuffix(String(localized: "Warning icon off.")) && !quotaHead(0).contains("10%"))
    // v1.3.5 T80 B-10: a pending app update is not counted and is text2; a failed one is fail and counted
    precondition(lookCount(4, SyncW(name: "s", app: nil, state: "pending", reason: "busy", since: nil)) == 4)
    precondition(lookCount(4, SyncW(name: "s", app: nil, state: "failed", reason: nil, since: nil)) == 5 && lookCount(0, nil) == 0)
    precondition(fixTint("clock.arrow.circlepath", T(.light)) == T(.light).text2 && fixTint("network.slash", T(.light)) == T(.light).fail
                 && fixTint("internaldrive", T(.light)) == T(.light).warn)
    // v1.4 T92/T94 (AC97, AC98; BSD 12.2-12.3): machines[] states, cores, worker copy only when readOnly, actions dropped again
    let b14 = #"""
    {"ts":"2026-12-07T14:32:00+08:00","sources":[],"readOnly":true,"truncated":true,"machinesAt":"2026-12-07T14:32:00+08:00",
     "cards":[{"id":"hermes-kanban:t_1","source":"hermes-kanban","harness":"Hermes","state":"decide","open":["hermes"],"actions":["answer"],"ask":"?","chat":"https://t.me/x"}],
     "machines":[{"name":"host","role":"host","load":4.1,"cpuPct":41,"memFreePct":38,"heavy":[{"name":"node","cpuPct":180}]},
      {"name":"a","role":"worker","up":"off","switch":"on","reason":"locked","path":"wifi"},{"name":"b","role":"worker","up":"off","switch":"off","reason":"manual"},
      {"name":"c","role":"worker","up":"down","switch":"on","reason":"unreachable","path":"lan","iface":"Wi-Fi"},{"name":"d","role":"worker","up":"up","switch":"on","path":"cable"}]}
    """#
    let wc = Board.workerCopy(Data(b14.utf8))!
    precondition(wc.cards[0].open == nil && wc.cards[0].acts.isEmpty && wc.cards[0].ask == nil && wc.cards[0].chatURL == nil && wc.truncated == true)
    precondition(wc.cells.map(\.st) == [.up, .locked, .off, .down, .up] && wc.cells.map(\.wanted) == [true, true, false, true, true])
    precondition(wc.cells[1].link == .wifi && wc.cells[3].link == .wifi && wc.cells[4].link == .cable && wc.cells[0].host && !wc.cells[4].host)
    precondition(Board.workerCopy(Data(b14.replacingOccurrences(of: #""readOnly":true,"#, with: "").utf8)) == nil && Board.workerCopy(nil) == nil && Board.workerCopy(Data("{".utf8)) == nil)
    precondition(fmtCores(180).replacingOccurrences(of: ",", with: ".") == "1.8" && fmtPct(38.6) == "39" && fmtLoad(nil) == nil)
    let old14 = try! Board.decode(Data(#"{"ts":"2026-12-07T14:32:00+08:00","sources":[],"cards":[],"host":{"title":"Mac mini"},"workers":[{"name":"w","up":"up"}]}"#.utf8))
    precondition(old14.cells.map(\.name) == ["host", "w"] && old14.machinesAt == nil)
    let w21 = try! Board.decode(Data(#"{"ts":"2026-12-07T14:32:00+08:00","sources":[],"cards":[],"workers":[{"name":"a","up":"off","switch":"on","reason":"locked","path":"wifi"}]}"#.utf8)).cells[1]
    precondition(w21.st == .locked && w21.wanted && w21.link == .wifi)   // B-21: fallback cell keeps switch/reason/path   // 1.3 board: cells without numbers, "Reading machines…"
    let hA = Board.M.H(name: "node", cpuPct: 180, since: nil, pgid: 1), hB = Board.M.H(name: "ffmpeg", cpuPct: 120, since: nil, pgid: 2)
    precondition(newHeavy([hA], [Board.M.H(name: "node", cpuPct: 250, since: nil, pgid: 1), hB, Board.M.H(name: "ffmpeg", cpuPct: 110, since: nil, pgid: 3)]) == [hB] && newHeavy([hA, hB], [hA]).isEmpty)   // B-22: new names only
    // T104 U126: `web url --json` decodes; the QR made for the sheet reads back as the same address (D-45c).
    let pp = try! decode(PhonePage.self, Data(#"{"state":"ready","url":"https://m.tail-x.ts.net:8765","port":8765,"command":"tailscale serve --bg --https=8765 http://127.0.0.1:8765"}"#.utf8))
    precondition(pp.state == .ready && pp.url == "https://m.tail-x.ts.net:8765")
    precondition(try! decode(PhonePage.self, Data(#"{"state":"off","url":null,"port":8765,"command":"c"}"#.utf8)).state == .off)
    precondition(qrRead(qrImage(pp.url!)!) == pp.url, "QR does not read back")
    // T105 U128: sessions[] decodes; an old board without it still decodes; no action fields come with a row.
    let sb = try! Board.decode(Data(#"{"ts":"2026-12-07T14:32:00+08:00","sources":[],"cards":[],"sessions":[{"profile":"yupus","title":"Grup uji","messages":412,"link":null,"since":"2026-12-07T14:00:00+08:00"},{"profile":"default","title":"","messages":301,"link":"https://t.me/grup_uji/77"}]}"#.utf8))
    precondition(sb.sessions?.count == 2 && sb.sessions?[0].profile == "yupus" && sb.sessions?[0].link == nil
                 && sb.sessions?[1].title == "" && sb.sessions?[1].link == "https://t.me/grup_uji/77")
    precondition(old14.sessions == nil)
    // U128b: alias and chat decode; an old row without them still decodes and reads as the bare profile.
    let sx = try! Board.decode(Data(#"{"ts":"2026-12-07T14:32:00+08:00","sources":[],"cards":[],"sessions":[{"profile":"enterprise","alias":"Nova","chat":"PerumNet Enterprise Agents","kind":"group","title":"Kanban","messages":336,"link":null},{"profile":"infra","alias":"Bruno","chat":"Budi Prabhawa","kind":"dm","title":"","messages":302,"link":null},{"profile":"yupus","title":"","messages":301,"link":null}]}"#.utf8))
    // Locale-free on purpose: the labels are looked up the same way the code looks them up, so this holds in id too.
    precondition(Board.sessionWho(sx.sessions![0]) == "Nova (enterprise) · " + String(localized: "Group") + ": PerumNet Enterprise Agents")
    let m336 = 336, m302 = 302   // via a variable: the key stays "%lld messages", not a literal number
    precondition(Board.sessionWhat(sx.sessions![0]) == "Kanban · " + String(localized: "\(m336) messages"))
    precondition(Board.sessionWho(sx.sessions![1]) == "Bruno (infra) · " + String(localized: "Private chat")
                 && Board.sessionWhat(sx.sessions![1]) == String(localized: "\(m302) messages"))
    precondition(Board.sessionWho(sx.sessions![2]) == "yupus")
    // T-56.15: only a proven https t.me chat URL is a link; no guessed host, scheme, userinfo, port, query or bare host.
    precondition(Board.tgLink("https://t.me/grup_uji/77") != nil && Board.tgLink("https://t.me/perumnet_labs") != nil)
    for bad in ["http://t.me/x", "https://t.me.evil.com/x", "https://user@t.me/x", "https://t.me:8443/x", "https://t.me/",
                "https://evil.com/t.me/x", "https://t.me/grup_uji/77?x=1", "https://t.me/grup uji", "t.me/x", ""] {
      precondition(Board.tgLink(bad) == nil, "tgLink accepted \(bad)")
    }
    print("selftest ok")
  }
}
