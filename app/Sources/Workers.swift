import SwiftUI
import AppKit

// MARK: v1.3 S16 health cards + S17 statistics (R74-R80, BRIEF-DESAIN-v1.3 D-28, B1, B2, C-1..C-7).
// Data: state/health/<worker>.json (BSD 9.4, written by `watch` every 5 min) and `stats --json` (BSD 9.5). Read only;
// the buttons are Check macOS updates (list only, Q33), Update app (T52, on click after a confirmation) and Try again.

struct Health: Decodable, Equatable {
  struct Thermal: Decodable, Equatable { var source: String?, level: String?, cpuW: Double? }
  struct Battery: Decodable, Equatable { var pct: Int?, ac: Bool? }
  var name: String, state: String, checkedAt: Date?
  var thermal: Thermal?, battery: Battery?, diskFreeBytes: Int64?, load: Double?, cores: Int?
  var bootAt: Date?, macos: String?, app: String?, autoUpdate: Bool?, fileVault: Bool?, keepAwake: Bool?
  var sleepDisabled: Bool?, sleepAuto: Bool?, sleepReason: String?   // R90, U79; v1.3.5 U96
  var warn: [String]?
  var warns: [String] { warn ?? [] }
  static func decode(_ d: Data) throws -> Health { try JSONDecoder.iso.decode(Health.self, from: d) }
}
struct WorkerStats: Decodable, Equatable {
  struct Day: Decodable, Equatable { var day: String, jobs: Int, seconds: Int, failed: Int }
  struct Longest: Decodable, Equatable { var label: String?, seconds: Int?, day: String? }
  struct W: Decodable, Equatable { var name: String, jobs: Int, ok: Int, failed: Int, seconds: Int, longest: Longest?, days: [Day] }
  var since: Date?, until: Date?
  var workers: [W]
}

/// The card state of B1 (+ healthy / problems / locked); order = B1 sort order.
enum HCardState: Int, Comparable { case locked, lost, failed, problems, healthy, none, off
  static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}
/// v1.3.5 B-10 (DBD §19): items to look at = health warns + a failed app update; a pending one resolves by itself.
func lookCount(_ warns: Int, _ s: SyncW?) -> Int { warns + (s?.state == "failed" ? 1 : 0) }
/// B-10: pending update text2, unreachable/failed fail, the rest warn.
func fixTint(_ sym: String, _ t: T) -> Color {
  sym == "clock.arrow.circlepath" ? t.text2 : sym == "network.slash" || sym == "exclamationmark.circle" ? t.fail : t.warn
}
extension Store {
  func cardState(_ w: Worker) -> HCardState {
    if w.locked { return .locked }
    if w.up == .down { return .lost }
    if w.up == .off { return .off }
    guard let h = health[w.name] else { return .none }
    if h.state == "failed" { return .failed }
    return lookCount(h.warns.count, sync[w.name]) == 0 ? .healthy : .problems
  }
  /// Cards that count in the sidebar and the page head (B1: locked, lost, failed, over a limit).
  var workerProblems: Int { workers.filter { cardState($0) < .healthy }.count }

  /// S16 data: the files `watch` writes; demo = brief data. Stats from the CLI, at most once a minute.
  struct Updates: Equatable { var worker: String, items: [String], error: String? }
  /// R75 / Q33: `health updates <w>` = `softwareupdate -l` there, nothing installed. Only "*" lines are updates.
  func checkUpdates(_ w: Worker) async {
    updatesPending = w.name; defer { updatesPending = nil }
    if demo != nil {
      try? await Task.sleep(for: .milliseconds(900))
      updates = Updates(worker: w.name, items: ["macOS Tahoe 27.2.2 · " + String(localized: "needs restart") + " · 1.9 GB", "Safari 27.2 · 180 MB"], error: nil); return
    }
    do {
      let out = String(decoding: try await cli(["health", "updates", w.name]), as: UTF8.self)
      let items = out.split(separator: "\n").filter { $0.contains("Title:") }.map { l in
        let f = l.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let v = { (k: String) in f.first { $0.hasPrefix(k) }?.dropFirst(k.count).trimmingCharacters(in: .whitespaces) }
        let size = v("Size:").flatMap { Int64($0.filter(\.isNumber)) }.flatMap { fmtBytes($0 * 1024) }
        return [v("* Title:") ?? v("Title:"), l.contains("Action: restart") ? String(localized: "needs restart") : nil, size].compactMap { $0 }.joined(separator: " · ")
      }
      updates = Updates(worker: w.name, items: items, error: nil)
    } catch { updates = Updates(worker: w.name, items: [], error: error.localizedDescription) }
  }
  /// R75 Q33: `health settings <w>` opens the Software Update pane on the worker's screen over ssh (TRD T-29).
  func openUpdateSettings(_ worker: String) async {
    if demo != nil { return }
    do { _ = try await cli(["health", "settings", worker]) } catch { updates?.error = error.localizedDescription }
  }
  /// R81 A36: `app push <w>` only on click, after the confirmation; exit 4 = busy, locked or off (the CLI's text).
  func pushApp(_ w: Worker) async {
    updatesPending = w.name; defer { updatesPending = nil }
    if demo != nil { try? await Task.sleep(for: .milliseconds(900)); pushNote = Note(text: String(localized: "Sidekick app on \(w.title) updated to \(appVersion)."), tone: .ok); return }
    do { _ = try await cli(["app", "push", w.name]); pushNote = Note(text: String(localized: "Sidekick app on \(w.title) updated to \(appVersion)."), tone: .ok) }
    catch { pushNote = Note(text: error.localizedDescription, tone: .fail) }
    await loadHealth()
  }

  func loadHealth(stats withStats: Bool = false) async {
    if demo != nil { health = Demo.health; stats = Demo.stats; return }
    var h: [String: Health] = [:]
    for w in workers { if let d = try? Data(contentsOf: Paths.home.appending(path: "state/health/\(w.name).json")), let x = try? Health.decode(d) { h[w.name] = x } }
    if h != health { health = h }
    if withStats, let d = try? await cli(["stats", "--json"]) { stats = try? JSONDecoder.iso.decode(WorkerStats.self, from: d) }
  }
}

// MARK: worker app (U62, R82): keep awake, temperature reader

/// The reader of TRD §15 butir 12: one powermetrics sample, no arguments; sudoers allows exactly that, nothing else.
let suhuPath = ProcessInfo.processInfo.environment["SIDEKICK_SUHU"] ?? "/usr/local/sbin/sidekick-suhu"
/// Installer run once as root via the macOS admin dialog. The sudoers text is checked with `visudo -c` before it is
/// moved in, so a bad file can never lock sudo. Undo: `sudo rm /usr/local/sbin/sidekick-suhu /etc/sudoers.d/sidekick-suhu`.
/// TRD §15.4 butir 7 U65: a file behind a NOPASSWD rule that a user can replace = root without a password. So both
/// installers refuse (exit 5) when a path they write into, or the file there, is not root's or is writable by group
/// or others. stat -L: a root-owned symlink to a user folder does not pass. A missing path is created by root later.
let rootOnly = #"ro() { for p in "$@"; do [ -e "$p" ] || continue; s=$(stat -L -f '%u %Lp' "$p"); m=${s#* }; if [ "${s%% *}" != 0 ] || [ $((0$m & 022)) != 0 ]; then echo "$p is writable by an account other than root; nothing installed" >&2; exit 5; fi; done; }"#
func suhuRule(user: String) -> String { "\(user) ALL=(root) NOPASSWD: /usr/local/sbin/sidekick-suhu \"\"" }   // "" = no arguments allowed
func suhuInstaller(user: String) -> String {
  """
  set -eu
  t=$(mktemp -d)
  printf '%s\\n' '#!/bin/sh' 'exec /usr/bin/powermetrics -n 1 -i 1000 --samplers thermal,cpu_power' > "$t/suhu"
  printf '%s\\n' '\(suhuRule(user: user))' > "$t/sudoers"
  /usr/sbin/visudo -cf "$t/sudoers" >/dev/null
  \(rootOnly)
  ro /usr/local /usr/local/sbin /usr/local/sbin/sidekick-suhu /etc/sudoers.d
  mkdir -p /usr/local/sbin
  install -o root -g wheel -m 755 "$t/suhu" /usr/local/sbin/sidekick-suhu
  install -o root -g wheel -m 440 "$t/sudoers" /etc/sudoers.d/sidekick-suhu
  rm -rf "$t"
  """
}
extension Store {
  var suhuInstalled: Bool { demo != nil ? Demo.suhuOn : FileManager.default.isExecutableFile(atPath: suhuPath) }
  /// Only on click (AC53): macOS asks for an admin password; nothing runs without it.
  func installSuhu() async -> String? {
    if demo != nil { try? await Task.sleep(for: .milliseconds(900)); Demo.suhuOn = true; return nil }
    let user = NSUserName()
    guard user.range(of: #"^[A-Za-z_][A-Za-z0-9_.-]*$"#, options: .regularExpression) != nil else { return String(localized: "This account name cannot go in a sudo rule.") }
    let sh = suhuInstaller(user: user).replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", "do shell script \"\(sh)\" with administrator privileges"]
    let e = Pipe(); p.standardError = e; p.standardOutput = FileHandle.nullDevice
    do { try p.run() } catch { return error.localizedDescription }
    await Task.detached { p.waitUntilExit() }.value
    if p.terminationStatus == 0 { return nil }
    let msg = String(decoding: e.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    return msg.contains("-128") ? nil : msg.trimmingCharacters(in: .whitespacesAndNewlines)   // -128 = Cancel
  }
}

// MARK: worker sleep (R89-R91, TRD U77, §15.4 butir 12)

struct Awake: Decodable, Equatable { var want: Int?, sleepDisabled: Bool?, rule: Bool?, reason: String?, ac: Bool? = nil, jobs: Int? = nil }   // ac, jobs: v1.3.5 U94
let awakeTail = " ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
/// Root's own check of the one line that crosses over: "#", digits only, then `awakeTail` letter for letter. So no
/// free text reaches sudoers (visudo -c only checks syntax). Exit 3 = refused.
let awakeCheck = "u=${l%% *}; u=${u#\\#}; case $u in ''|*[!0-9]*) exit 3 ;; esac; [ \"$l\" = \"#$u" + awakeTail + "\" ] || exit 3"
/// Installer run once as root via the macOS admin dialog. The temp file lives in root's own folder, so it cannot be
/// swapped between check and install; a rule `sudo -n` does not honour for the account is removed again.
/// Undo (IPD): `sudo rm /etc/sudoers.d/sidekick-awake`, then `sudo pmset -a disablesleep 0` if it is still 1.
func awakeInstaller(line: String) -> String {
  """
  set -eu
  l='\(line)'
  \(awakeCheck)
  \(rootOnly)
  ro /var/root /etc/sudoers.d
  t=$(mktemp -d /var/root/sidekick-awake.XXXXXX)
  printf '%s\\n' "$l" > "$t/rule"
  /usr/sbin/visudo -cf "$t/rule" >/dev/null
  install -o root -g wheel -m 440 "$t/rule" /etc/sudoers.d/sidekick-awake
  rm -rf "$t"
  v=$(pmset -g | awk '$1 == "SleepDisabled" {print $2; exit}'); [ "$v" = 1 ] || v=0
  sudo -u "#$u" sudo -n /usr/bin/pmset -a disablesleep "$v" || { rm -f /etc/sudoers.d/sidekick-awake; exit 4; }
  """
}
extension Store {
  /// U77: one `awake` per poll in the worker app; the CLI decides and writes awake.json (BSD 9.6).
  func loadAwake() async {
    if demo != nil { awake = Demo.awake; return }
    if let d = try? await cli(["awake", "--json"], ok: [0, 1]) { awake = try? JSONDecoder().decode(Awake.self, from: d) }
  }
  /// R91 A43: only on click; macOS asks for an admin password. Cancel = no file and no message.
  func installAwake() async -> String? {
    if demo != nil { try? await Task.sleep(for: .milliseconds(900)); Demo.awake.rule = true; Demo.awake.reason = "on"; Demo.awake.sleepDisabled = true; await loadAwake(); return nil }
    guard let d = try? await cli(["awake", "rule"]), case let line = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .newlines),
          line.range(of: "^#[0-9]+" + NSRegularExpression.escapedPattern(for: awakeTail) + "$", options: .regularExpression) != nil
    else { return String(localized: "Sidekick could not read the sudo rule for this account.") }
    let sh = awakeInstaller(line: line).replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", "do shell script \"\(sh)\" with administrator privileges"]
    let e = Pipe(); p.standardError = e; p.standardOutput = FileHandle.nullDevice
    do { try p.run() } catch { return error.localizedDescription }
    await Task.detached { p.waitUntilExit() }.value
    await loadAwake()
    if p.terminationStatus == 0 { return nil }
    let msg = String(decoding: e.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    return msg.contains("-128") ? nil : msg.trimmingCharacters(in: .whitespacesAndNewlines)   // -128 = Cancel
  }
}

/// B2: battery Macs sleep with the lid closed whatever keepAwake says; the text picks itself from keepAwake and battery.
/// v1.3.5 (AFD §23): Sidekick's hold names its reason; on battery with a job the second hold of U95 keeps it awake.
func awakeText(_ h: Health, running: Int) -> (String, String?) {
  if h.sleepDisabled == true {
    guard h.sleepAuto == true else { return (String(localized: "Stays awake, lid closed too"), String(localized: "outside Sidekick")) }
    let why: String = switch h.sleepReason {
      case "on": String(localized: "by Sidekick, plugged in")
      case "job": String(localized: "by Sidekick, job on battery")
      default: String(localized: "by Sidekick") }
    return (String(localized: "Stays awake, lid closed too"), why)
  }
  if h.sleepReason == "on-battery" { return (String(localized: "Sleeps as usual"), String(localized: "on battery, no job")) }
  guard let k = h.keepAwake else { return ("–", nil) }
  if let b = h.battery {
    if k && b.ac == true { return (String(localized: "Stays awake on power"), nil) }
    // shortcut: a guess until TRD T-43 measures caffeinate -i with the lid closed
    if k && running > 0 { return (String(localized: "Awake while the job runs"), String(localized: "may sleep if the lid closes")) }
    if k { return (String(localized: "Sleeps when the lid closes"), String(localized: "on battery")) }
    return (String(localized: "Sleeps when the lid closes"), String(localized: "setting off or app closed"))
  }
  return k ? (String(localized: "Stays awake"), nil) : (String(localized: "May sleep"), String(localized: "sleeps when idle"))
}
/// K32 U107: an unreachable worker whose last reading was on battery with no job may just be asleep.
func lostHint(_ h: Health?) -> String {
  let base = String(localized: "New jobs go to the other workers.")
  return h?.sleepReason == "on-battery" ? String(localized: "Last seen on battery with no job, so it may be asleep.") + " " + base : base
}

struct WorkersPage: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    let t = T(scheme)
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack {
          Text("Workers").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
          Spacer()
          let n = store.workerProblems
          if n > 0 {
            Label { Text(n == 1 ? String(localized: "1 worker to look at") : String(localized: "\(n) workers to look at")) } icon: { Image(systemName: "exclamationmark.triangle") }
              .font(.system(size: 14, weight: .medium)).foregroundStyle(t.warn)
          }
        }
        .frame(height: 32)
        if store.workers.isEmpty {
          Text("No workers yet. Add one in Settings.").font(.system(size: 14)).foregroundStyle(t.text2)
        }
        ForEach(store.workers.sorted { store.cardState($0) < store.cardState($1) }) { HealthCard(w: $0, t: t) }
        if !store.workers.isEmpty { Panel(t: t) { StatsPanel(t: t) } }
        if let u = store.updates { UpdatesPanel(u: u, t: t) }
      }
      .padding(24)
    }
    .background(t.canvas)
    // U139: health files every 5 s (a file read); `stats` runs the CLI, so only every 12th pass (60 s)
    .task { var n = 0; while !Task.isCancelled { await store.loadHealth(stats: n % 12 == 0); n += 1; try? await Task.sleep(for: .seconds(5)) } }
  }
}

struct HealthCard: View {
  @Environment(Store.self) private var store
  let w: Worker, t: T
  @State private var confirmPush = false
  var body: some View {
    let st = store.cardState(w), h = store.health[w.name]
    let dim = st == .locked || st == .off || st == .lost || (st == .failed)
    Panel(t: t) {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 10) {
          DevIcon(d: Dev(w.kind), t: t, dim: st == .off || st == .locked).frame(width: 30, height: 20).accessibilityHidden(true)
          Text(verbatim: w.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(st == .locked || st == .off ? t.text2 : t.text)
          head(st, h)
          Spacer()
          Text(verbatim: right(st, h)).font(.system(size: 12)).foregroundStyle(t.text2)
        }
        .padding(.horizontal, 20).frame(height: 48)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        let fx = fixes(st, h) + syncLine()
        if !fx.isEmpty {
          Hair(t: t)
          VStack(alignment: .leading, spacing: 10) { ForEach(fx) { LookAtRow(l: $0, t: t, tint: fixTint($0.sym, t)) } }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        Hair(t: t)
        if let h {
          let items = cells(h, st)
          VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) { ForEach(items.prefix(5)) { HCell(c: $0, t: t, dim: dim) } }
            HStack(alignment: .top, spacing: 16) { ForEach(items.dropFirst(5)) { HCell(c: $0, t: t, dim: dim) } }
          }
          .padding(.horizontal, 20).padding(.vertical, 14)
        } else {
          Text("No health data yet. The first check runs within 5 min.").font(.system(size: 13)).foregroundStyle(t.text2)
            .padding(.horizontal, 20).padding(.vertical, 14)
        }
        Hair(t: t)
        actions(st)
          .padding(.horizontal, 20).frame(minHeight: 48)
      }
    }
  }

  @ViewBuilder private func head(_ st: HCardState, _ h: Health?) -> some View {
    let v: (String, String, Color)? = switch st {
      case .healthy: ("checkmark.circle", String(localized: "Healthy"), t.text2)
      case .problems: ("exclamationmark.triangle", { let n = lookCount(h!.warns.count, store.sync[w.name]); return n == 1 ? String(localized: "1 item to look at") : String(localized: "\(n) items to look at") }(), t.warn)
      case .locked: ("lock", String(localized: "Waiting for its password"), t.warn)
      case .lost: ("network.slash", String(localized: "Lost \(w.since.map(hm) ?? "?")"), t.fail)
      case .failed: ("exclamationmark.circle", String(localized: "Read failed \(h?.checkedAt.map(hm) ?? "?")"), t.fail)
      case .off: ("power", w.since.map { String(localized: "Off since \(hm($0))") } ?? String(localized: "Off"), t.text2)
      case .none: nil
    }
    if let v {
      HStack(spacing: 5) { Image(systemName: v.0).font(.system(size: 12, weight: .medium)).accessibilityHidden(true); Text(verbatim: v.1).font(.system(size: 13, weight: .medium)) }
        .foregroundStyle(v.2)
    }
  }
  private func right(_ st: HCardState, _ h: Health?) -> String {
    guard let c = h?.checkedAt else { return "" }
    // B1: old values say where they are from; failed = the last good reading (BSD 9.4 keeps the old fields)
    return st == .healthy || st == .problems ? String(localized: "checked \(hm(c))") : String(localized: "data from \(hm(c))")
  }

  /// FixLine rows: one per warn[] item (C-1 words, no start time), or the B1/C-2 line for locked/lost/failed.
  private func fixes(_ st: HCardState, _ h: Health?) -> [Store.LookAt] {
    let n = w.title
    switch st {
    case .locked:
      return [.init(sym: "lock", title: String(localized: "Waiting at the password screen since \(w.since.map(hm) ?? "?")"),
                    hint: String(localized: "Type the password on the \(n). Until then new jobs go to other workers."))]
    case .lost:
      return [.init(sym: "network.slash", title: String(localized: "Not reachable since \(w.since.map(hm) ?? "?")"), hint: lostHint(h))]
    case .failed:
      return [.init(sym: "exclamationmark.circle", title: String(localized: "Health check failed"), hint: String(localized: "Tried again within 5 min."))]
    case .problems:
      return h!.warns.map { k in warnLine(k, h!, n) }
    default: return []
    }
  }
  /// v1.3.3 R99 (AFD §21): app update pending or failed, from state/update/sync.json
  private func syncLine() -> [Store.LookAt] {
    guard let s = store.sync[w.name] else { return [] }
    let since = s.since.map(hm) ?? "?"
    switch (s.state, s.reason) {
    case ("pending", "busy"): return [.init(sym: "clock.arrow.circlepath", title: String(localized: "App update to \(appVersion) waiting since \(since): worker busy"), hint: String(localized: "Copied by itself once the worker has no job."))]
    case ("pending", _): return [.init(sym: "clock.arrow.circlepath", title: String(localized: "App update to \(appVersion) waiting since \(since): worker off or locked"), hint: String(localized: "Copied by itself when it is back."))]
    case ("failed", _): return [.init(sym: "exclamationmark.circle", title: String(localized: "Automatic app update to \(appVersion) failed"), hint: String(localized: "Tried again on the next round, or use Update app."))]
    default: return []
    }
  }
  private func warnLine(_ k: String, _ h: Health, _ n: String) -> Store.LookAt {
    switch k {
    case "thermal":
      let script = h.thermal?.source == "script"
      return .init(sym: "thermometer.medium", title: String(localized: "Heat: macOS is slowing the CPU"),
                   hint: script ? String(localized: "Read from the temperature reader. Give it room to cool or move heavy jobs elsewhere.")
                                : String(localized: "Read from the macOS slowdown signal, not a temperature reader. Turn the reader on in Sidekick on \(n)."))
    case "disk":
      return .init(sym: "internaldrive", title: String(localized: "Disk: \(gb(h.diskFreeBytes)) free, limit \(store.cleanGB) GB"), hint: String(localized: "Clean runs by itself once the worker has no job."))
    case "autoUpdate":
      return .init(sym: "arrow.triangle.2.circlepath", title: String(localized: "Automatic macOS updates are on"),
                   hint: String(localized: "macOS can restart by itself and stop at the FileVault password. Turn it off in System Settings on \(n)."))
    case "battery":
      return .init(sym: "battery.25", title: String(localized: "Battery: \(h.battery?.pct ?? 0)%, not plugged in"), hint: String(localized: "Plug in \(n) or new jobs may stop when it sleeps."))
    case "rebooted":
      return .init(sym: "restart", title: String(localized: "Restarted at \(h.bootAt.map(hm) ?? "?"), connected again"), hint: String(localized: "Check History for cut-off jobs."))
    case "sleepDisabled":
      // A41/A42: held by Sidekick (sleepAuto) vs set outside it; D-36 open, working words
      return h.sleepAuto == true
        ? .init(sym: "moon.zzz", title: String(localized: "Sleep turned off by Sidekick while it is a worker"), hint: String(localized: "Back on when you switch \(n) off, when Sidekick quits there, or below 20% battery."))
        : .init(sym: "moon.zzz", title: String(localized: "A macOS setting keeps this Mac awake (SleepDisabled 1)"), hint: String(localized: "Turn it off on \(n): sudo pmset -a disablesleep 0"))
    case "app":
      return .init(sym: "arrow.down.app", title: String(localized: "Sidekick app \(h.app ?? "?"), host has \(appVersion)"), hint: String(localized: "Update the app once the worker has no job."))
    default:
      return .init(sym: "exclamationmark.triangle", title: k, hint: "")
    }
  }

  /// The 10 cells of BSD 9.4 in the mockup order; a cell over its limit is warn (C-1), dim when the data is old.
  private func cells(_ h: Health, _ st: HCardState) -> [HCell.C] {
    let wn = Set(h.warns), na = "–"
    let heat: String = {
      guard let th = h.thermal, let l = th.level else { return na }
      let slow = wn.contains("thermal")
      let word = slow ? String(localized: "Slowed down") : th.source == "script" && l != "Nominal" ? l : String(localized: "Normal")
      return th.cpuW.map { word + " · " + $0.formatted(.number.precision(.fractionLength(1))) + " W" } ?? word
    }()
    let batt = h.battery.map { b in b.pct.map { "\($0)% · " + (b.ac == true ? String(localized: "plugged in") : String(localized: "on battery")) } ?? na }
      ?? (h.state == "ok" ? String(localized: "No battery") : na)
    let lockedBoot = st == .locked
    let appV = h.app.map { $0 == appVersion ? String(localized: "\($0) · same as host") : String(localized: "\($0) · host \(appVersion)") } ?? String(localized: "Not installed")
    let awake = awakeText(h, running: w.running ?? (w.busy == true ? 1 : 0))
    return [
      .init(k: String(localized: "Heat"), v: heat, warn: wn.contains("thermal"),
            sub: h.thermal?.source == "script" ? String(localized: "source: temperature reader") : String(localized: "source: macOS signal")),
      .init(k: String(localized: "Battery"), v: batt, warn: wn.contains("battery")),
      .init(k: String(localized: "Disk free"), v: gb(h.diskFreeBytes), warn: wn.contains("disk"), sub: wn.contains("disk") ? String(localized: "limit \(store.cleanGB) GB") : nil),
      .init(k: String(localized: "Load"), v: h.load.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? na,
            sub: h.cores.map { String(localized: "\($0) cores") }),   // C-5: without `cores` the sub line goes
      .init(k: String(localized: "Last restart"), v: lockedBoot ? na : h.bootAt.map(dayTime) ?? na, warn: wn.contains("rebooted"),
            sub: lockedBoot ? String(localized: "read after the password") : nil),
      .init(k: "macOS", v: h.macos ?? na),
      .init(k: String(localized: "Sidekick app"), v: appV, warn: wn.contains("app") || (h.app != nil && h.app != appVersion)),
      .init(k: String(localized: "Automatic updates"), v: h.autoUpdate.map { $0 ? String(localized: "On") : String(localized: "setting.off", defaultValue: "Off") } ?? na, warn: wn.contains("autoUpdate")),
      .init(k: "FileVault", v: h.fileVault.map { $0 ? String(localized: "On") : String(localized: "setting.off", defaultValue: "Off") } ?? na),
      .init(k: String(localized: "Awake"), v: awake.0, sub: awake.1),
    ]
  }
  @ViewBuilder private func actions(_ st: HCardState) -> some View {
    let busy = w.running ?? (w.busy == true ? 1 : 0)
    let args = ["health", "updates", w.name]
    let older = store.health[w.name]?.app.map { $0 != appVersion } ?? false   // A36: only when the versions differ
    let why: String? = switch st {
      case .locked: String(localized: "Unavailable: the worker is locked.")
      case .off: String(localized: "Unavailable: the worker is off.")
      case .lost: String(localized: "Unavailable: the worker is lost.")
      case .none: String(localized: "Unavailable: no health data yet.")
      default: busy > 0 ? (busy == 1 ? String(localized: "Works while the worker has no job. Now 1 job running.") : String(localized: "Works while the worker has no job. Now \(busy) jobs running.")) : nil
    }
    HStack(spacing: 10) {
      if st == .lost {
        Button("Try again") { store.act(["check", w.name]) }.disabled(store.isPending(["check", w.name]))
          .accessibilityLabel(Text("Try again to reach \(w.title)"))
      }
      Button { Task { await store.checkUpdates(w) } } label: {
        if store.updatesPending == w.name { ProgressView().controlSize(.small) } else { Text("Check macOS updates") }
      }
      .disabled(why != nil || store.updatesPending != nil)
      .accessibilityLabel(Text("Check macOS updates on \(w.title)"))
      .accessibilityHint(why.map { Text(verbatim: $0) } ?? Text("Lists macOS updates. Sidekick installs nothing."))
      if older {
        Button("Update app to \(appVersion)…") { confirmPush = true }
          .disabled(why != nil || store.updatesPending != nil)
          .accessibilityHint(why.map { Text(verbatim: $0) } ?? Text("Copies the Sidekick app from this Mac to \(w.title). The old app is kept next to it."))
      }
      if let why { Text(verbatim: why).font(.system(size: 12)).foregroundStyle(t.text2) }
      else if let n = store.pushNote { NoteLine(n: n, t: t) }
      Spacer()
    }
    .id(args.joined())
    // brief D-30: Cancel is the default button
    .alert(Text("Update the Sidekick app on \(w.title)?"), isPresented: $confirmPush) {
      Button("Cancel", role: .cancel) {}
      Button("Update app") { Task { await store.pushApp(w) } }
    } message: {
      Text("Version \(store.health[w.name]?.app ?? "?") is replaced by \(appVersion) from this Mac. The old app is kept next to it, so you can go back.")
    }
  }
  private func gb(_ b: Int64?) -> String { b.flatMap { fmtBytes($0) } ?? "–" }
  private func dayTime(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "EEE d MMM"; return f.string(from: d) + " " + hm(d) }
}

/// The host's app version; the demo uses the brief's 1.3.0 until the release raises Info.plist (rilis = izin pemilik).
let appVersion = Demo.v13 ? "1.3.0" : Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"

struct HCell: View {
  struct C: Identifiable { var k: String, v: String; var warn = false; var sub: String? = nil; var id: String { k } }
  let c: C, t: T, dim: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(verbatim: c.k).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1)
      HStack(spacing: 4) {
        if c.warn && !dim { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(t.warn).accessibilityHidden(true) }
        Text(verbatim: c.v).font(.system(size: 13, weight: c.warn && !dim ? .semibold : .regular).monospacedDigit())
          .foregroundStyle(dim ? t.text2 : c.warn ? t.warn : t.text).lineLimit(1).minimumScaleFactor(0.85)
      }
      if let s = c.sub { Text(verbatim: s).font(.system(size: 11)).foregroundStyle(t.text2).lineLimit(1) }
    }
    .frame(maxWidth: .infinity, alignment: .topLeading)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: [c.k, c.v, c.sub, c.warn && !dim ? String(localized: "over the limit") : nil].compactMap { $0 }.joined(separator: ", ")))
  }
}

/// S17: "Job time on worker" (Q39), never "saved". Expired jobs are not counted: they never ran on a worker (B4).
struct StatsPanel: View {
  @Environment(Store.self) private var store
  let t: T
  var body: some View {
    let s = store.stats
    let days = dayList(s)
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Worker statistics").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        if let a = s?.since { Text(verbatim: range(a, s?.until ?? store.now)).font(.system(size: 13)).foregroundStyle(t.text2) }
        Spacer()
      }
      .padding(.horizontal, 20).frame(height: 44)
      Hair(t: t)
      HStack(spacing: 16) {
        Text("Worker").frame(width: 120, alignment: .leading)
        Text("Jobs").frame(width: 44, alignment: .trailing)
        Text(String(localized: "stats.ok", defaultValue: "OK")).frame(width: 60, alignment: .trailing)   // ID "Berhasil", not the "Lulus" of doctor
        Text("Failed").frame(width: 44, alignment: .trailing)
        Text("Job time on worker").frame(width: 140, alignment: .trailing)
        Text("Longest job").frame(maxWidth: .infinity, alignment: .leading)
        Text("Hours per day").frame(width: 140, alignment: .leading)
      }
      .font(.system(size: 12, weight: .semibold)).foregroundStyle(t.text).padding(.horizontal, 20).frame(height: 32)
      .accessibilityElement(children: .combine)
      let rows = store.workers.compactMap { w in s?.workers.first { $0.name == w.name }.map { (w, $0) } }
      let top = Bars.top(days, rows.map(\.1))
      if rows.isEmpty {
        Hair(t: t)
        Text("No jobs on this worker in that range yet.").font(.system(size: 13)).foregroundStyle(t.text2).padding(.horizontal, 20).padding(.vertical, 12)
      }
      ForEach(rows, id: \.0.id) { w, r in
        Hair(t: t)
        HStack(spacing: 16) {
          Text(verbatim: w.title).font(.system(size: 13, weight: .medium)).frame(width: 120, alignment: .leading)
          Text(verbatim: "\(r.jobs)").frame(width: 44, alignment: .trailing)
          Text(verbatim: "\(r.ok)").frame(width: 60, alignment: .trailing)
          HStack(spacing: 3) {
            if r.failed > 0 { Image(systemName: "xmark.circle").font(.system(size: 11)).foregroundStyle(t.fail).accessibilityHidden(true) }
            Text(verbatim: "\(r.failed)").foregroundStyle(r.failed > 0 ? t.fail : t.text)
          }
          .frame(width: 44, alignment: .trailing)
          Text(verbatim: fmtWait(Double(r.seconds))).font(.system(size: 13, weight: .semibold).monospacedDigit()).frame(width: 140, alignment: .trailing)
          Text(verbatim: longest(r.longest)).foregroundStyle(t.text2).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
          Bars(days: days, r: r, t: t, top: top).frame(width: 140, alignment: .leading)
        }
        .font(.system(size: 13).monospacedDigit()).foregroundStyle(t.text).padding(.horizontal, 20).padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(w.title), " + String(localized: "\(r.jobs) jobs, \(r.ok) OK, \(r.failed) failed, job time on worker \(fmtWait(Double(r.seconds)))") + ", " + longest(r.longest)))
      }
      Hair(t: t)
      Text("Job time on worker = total run time of jobs that ran on that worker. Waiting in the queue is not counted.")
        .font(.system(size: 12)).foregroundStyle(t.text2).padding(.horizontal, 20).frame(minHeight: 36, alignment: .leading)
    }
  }
  /// The last 8 days up to `until` (mockup: 25 … 2), so every row has the same columns.
  private func dayList(_ s: WorkerStats?) -> [String] {
    let end = s?.until ?? store.now
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    return (0..<8).reversed().map { f.string(from: end.addingTimeInterval(Double(-$0) * 86400)) }
  }
  private func range(_ a: Date, _ b: Date) -> String {
    let f = DateFormatter(); f.dateFormat = "d MMM"
    let end = Calendar.current.isDateInToday(b) || Calendar.current.isDate(b, inSameDayAs: store.now) ? String(localized: "today \(hm(b))") : f.string(from: b) + " " + hm(b)
    return f.string(from: a) + " " + hm(a) + " – " + end + " · " + String(localized: "as far back as the history goes")
  }
  private func longest(_ l: WorkerStats.Longest?) -> String {
    guard let l, let s = l.seconds else { return "–" }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
    let d = l.day.flatMap { f.date(from: $0) }.map { let g = DateFormatter(); g.dateFormat = "d MMM"; return g.string(from: $0) }
    return [l.label, fmtWait(Double(s)), d].compactMap { $0 }.joined(separator: " · ")
  }
}

struct Bars: View {
  let days: [String], r: WorkerStats.W, t: T, top: Double
  /// One scale for every row (review D B-5): the most hours of any worker on any shown day, at least 1 h.
  static func top(_ days: [String], _ rs: [WorkerStats.W]) -> Double {
    max(1, rs.flatMap { r in days.map { d in hours(r, d) } }.max() ?? 0)
  }
  static func hours(_ r: WorkerStats.W, _ d: String) -> Double { Double(r.days.first { $0.day == d }?.seconds ?? 0) / 3600 }
  var body: some View {
    let h = days.map { Bars.hours(r, $0) }
    HStack(alignment: .bottom, spacing: 4) {
      ForEach(Array(days.enumerated()), id: \.offset) { i, d in
        VStack(spacing: 2) {
          ZStack(alignment: .bottom) {
            Color.clear.frame(width: 14, height: 36)
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(h[i] == 0 ? t.line : t.text2).frame(width: 14, height: h[i] == 0 ? 2 : max(3, 36 * h[i] / top))
          }
          Text(verbatim: String(Int(d.suffix(2)) ?? 0)).font(.system(size: 10).monospacedDigit()).foregroundStyle(t.text2)
        }
      }
    }
    .accessibilityHidden(true)
  }
}

/// Q33: the update list and a button that opens System Settings there; Sidekick installs nothing.
struct UpdatesPanel: View {
  @Environment(Store.self) private var store
  let u: Store.Updates, t: T
  var body: some View {
    Panel(t: t) {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Text("Updates for \(store.title(u.worker))").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
          Spacer()
          Button { store.updates = nil } label: { Image(systemName: "xmark") }.buttonStyle(.borderless).foregroundStyle(t.text2)
            .accessibilityLabel(Text("Close the update list"))
        }
        .padding(.horizontal, 20).frame(height: 44)
        Hair(t: t)
        if let e = u.error { NoteLine(n: Note(text: e, tone: .fail), t: t).padding(.horizontal, 20).padding(.vertical, 10) }
        else if u.items.isEmpty { Text("No updates.").font(.system(size: 13)).foregroundStyle(t.text2).padding(.horizontal, 20).padding(.vertical, 12) }
        ForEach(u.items, id: \.self) { i in
          Text(verbatim: i).font(.system(size: 13)).foregroundStyle(t.text).padding(.horizontal, 20).padding(.vertical, 6)
        }
        Hair(t: t)
        VStack(alignment: .leading, spacing: 8) {
          Text("Sidekick does not install updates. Install them on \(store.title(u.worker)); a restart stops at the FileVault password there.")
            .font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
          Button { Task { await store.openUpdateSettings(u.worker) } } label: {
            Label("Open System Settings on \(store.title(u.worker))", systemImage: "arrow.up.forward.app")
          }
          .accessibilityHint(Text("Opens Software Update in System Settings on that Mac's screen."))
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
      }
    }
  }
}
