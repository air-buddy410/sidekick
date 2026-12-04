import SwiftUI
import AppKit

// MARK: S15 Quota (R84, BRIEF-DESAIN-v1.3 D-20..D-27). Data = BSD 9.2; read only, the one button is Allow Keychain (A28).

func sourceTitle(_ n: String) -> String { ["codex": "Codex", "claude": "Claude", "openrouter": "OpenRouter"][n] ?? n }
/// R120 (AFD §23): the colour bands of R106, then the icon threshold quota.lowPct; 0 = no icon.
func quotaHead(_ low: Int) -> String {
  String(localized: "Left of each provider window. Above 70% green, 30 to 70% yellow, below 30% red.") + " "
    + (low > 0 ? String(localized: "Warning icon below \(low)%.") : String(localized: "No warning icon: the threshold is off."))
}
/// "5h" → 5 hours, "7d" → 7 days, "7d opus" → 7 days · Opus (D-30).
func windowTitle(_ n: String) -> String {
  if n == "5h" { return String(localized: "5 hours") }
  if n == "7d" { return String(localized: "7 days") }
  if n.hasPrefix("7d ") { return String(localized: "7 days") + " · " + n.dropFirst(3).capitalized }
  if n.hasSuffix("h"), let h = Int(n.dropLast()) { return String(localized: "\(h) hours") }
  return n
}
/// The adjective form inside a sentence: "in the 5-hour window" (review D B-4); the row label keeps "5 hours".
func windowAdj(_ n: String) -> String {
  if n == "5h" { return String(localized: "5-hour") }
  if n == "7d" { return String(localized: "7-day") }
  if n.hasPrefix("7d ") { return String(localized: "7-day") + " · " + n.dropFirst(3).capitalized }
  if n.hasSuffix("h"), let h = Int(n.dropLast()) { return String(localized: "\(h)-hour") }
  return n
}
/// D-23: reset as two lines, the time (with the day when it is not today) and a countdown; today = h min, later = days h.
func resetLines(_ r: Date, now: Date) -> (String, String) {
  let today = Calendar.current.isDate(r, inSameDayAs: now)
  let f = DateFormatter(); f.dateFormat = "EEE d MMM"   // D-23 "Sat 5 Dec 09:00", no commas; names follow the locale
  let at = today ? hm(r) : f.string(from: r) + " " + hm(r)
  let s = max(0, Int(r.timeIntervalSince(now)))
  let left: String
  if today { left = fmtWait(Double(s)) } else {
    let d = s / 86400, h = s / 3600 % 24
    left = d == 0 ? String(localized: "\(h) h") : h == 0 ? String(localized: "\(d) d") : String(localized: "\(d) d \(h) h")
  }
  return (String(localized: "resets \(at)"), String(localized: "in \(left)"))
}

struct QuotaPage: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    let t = T(scheme)
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 12) {
          Text("Quota").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
          Spacer()
          if store.role == "worker" {
            Text("This Mac is a worker · \(store.hostTitle)").font(.system(size: 14)).foregroundStyle(t.text2)
          } else if store.quotaProblems > 0 {
            Label { Text(store.quotaProblems == 1 ? String(localized: "1 source to look at") : String(localized: "\(store.quotaProblems) sources to look at")) }
              icon: { Image(systemName: "exclamationmark.triangle.fill") }
              .font(.system(size: 14, weight: .medium)).foregroundStyle(t.warn)
          }
        }
        .frame(minHeight: 32)
        Panel(t: t) { QuotaPanel(t: t) }
        if let e = store.quotaError { NoteLine(n: Note(text: e, tone: .fail), t: t) }
      }
      .padding(24)
    }
    .background(t.canvas)
    // A24: without `watch` the page asks the CLI while it is on screen; the CLI's cache keeps it to one GET per quota.minutes
    .task { while !Task.isCancelled { await store.loadQuota(); try? await Task.sleep(for: .seconds(60)) } }
    .toolbar { Button { Task { await store.loadQuota() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }.keyboardShortcut("r").disabled(store.quotaReading) }
  }
}

struct QuotaPanel: View {
  @Environment(Store.self) private var store
  let t: T
  var body: some View {
    let q = store.quota, low = q?.lowPct ?? store.quotaLow, mins = q?.minutes ?? store.quotaMinutes
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Model quota").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        Text(verbatim: quotaHead(low))
          .font(.system(size: 13)).foregroundStyle(t.text2)
        Spacer()
        Text("Read every \(mins) min").font(.system(size: 12)).foregroundStyle(t.text2)
      }
      .padding(.horizontal, 20).frame(height: 44)
      .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      if let q, !q.machines.isEmpty {
        let host = q.machines.first { $0.name == "host" || $0.name == "local" }
        ForEach(q.machines) { m in
          Rectangle().fill(t.line).frame(height: 1)
          MachineBand(m: m, t: t)
          if m.sources.isEmpty {
            empty(m.state == "none" || m.state == "off" ? String(localized: "No quota data yet. The first read runs within \(mins) min.")
                  : isLocal(m) ? String(localized: "Log in to Claude Code or Codex on this Mac and its quota shows up here.")
                  : String(localized: "Log in to Claude Code or Codex on \(name(m)) and its quota shows up here."))
          } else if m.same(as: host) {
            // D-25 / C-4: a worker with the host's login and the very same numbers is one line
            HStack(alignment: .top, spacing: 20) {
              Text(verbatim: m.sources.map { sourceTitle($0.name) }.joined(separator: " · ")).font(.system(size: 14, weight: .semibold)).foregroundStyle(t.text)
                .frame(width: 110, alignment: .leading)
              Text("Same numbers as \(name(host!)), see above.").font(.system(size: 13)).foregroundStyle(t.text2)
              Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).padding(.vertical, 12).accessibilityElement(children: .combine)
          } else {
            ForEach(Array(m.sources.enumerated()), id: \.element.id) { i, s in
              if i > 0 { Hair(t: t) }
              SourceRow(m: m, s: s, t: t, low: low, minutes: mins, local: isLocal(m))
            }
          }
        }
      } else {
        Rectangle().fill(t.line).frame(height: 1)
        empty(!store.quotaAuto ? String(localized: "Quota reading is off. Turn it on in Settings.") : String(localized: "No quota data yet. The first read runs within \(mins) min."))
      }
      Rectangle().fill(t.line).frame(height: 1)
      Text("Read only. Not the same as 9router usage on the Board, which counts today's requests.")
        .font(.system(size: 12)).foregroundStyle(t.text2).padding(.horizontal, 20).frame(minHeight: 36, alignment: .leading)
    }
  }
  private func isLocal(_ m: Quota.Machine) -> Bool { m.name == "local" || m.name == "host" }
  private func name(_ m: Quota.Machine) -> String { m.name == "local" ? String(localized: "This Mac") : store.title(m.name) }
  private func empty(_ s: String) -> some View {
    Text(verbatim: s).font(.system(size: 13)).foregroundStyle(t.text2).padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// D-25 band: device, name, read time; a worker that is off says why (locked = warn).
struct MachineBand: View {
  @Environment(Store.self) private var store
  let m: Quota.Machine, t: T
  var body: some View {
    let w = store.status?.worker(m.name), off = m.state == "off"
    let kind = m.name == "local" || m.name == "host" ? store.status?.host?.kind : w?.kind
    HStack(spacing: 8) {
      DevIcon(d: Dev(kind ?? "mini"), t: t, dim: off).frame(width: 22, height: 14)
      (Text(verbatim: m.name == "local" ? String(localized: "This Mac") : store.title(m.name)).foregroundColor(off ? t.text2 : t.text)
        + Text(verbatim: m.name == "host" ? " · Host" : "").foregroundColor(t.text2)).font(.system(size: 13, weight: .semibold))
      Spacer()
      HStack(spacing: 5) {
        if w?.locked == true { Image(systemName: "lock").font(.system(size: 11, weight: .medium)).accessibilityHidden(true) }
        Text(verbatim: head(w))
      }
      .font(.system(size: 12)).foregroundStyle(w?.locked == true ? t.warn : t.text2)
    }
    .padding(.horizontal, 20).frame(height: 34).background(t.raised.opacity(t.dark ? 0.35 : 0.45))
    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
  private func head(_ w: Worker?) -> String {
    if let w, w.locked { return String(localized: "Locked since \(w.since.map(hm) ?? "?")") }
    if m.state == "off", let w { return workerSub(w, store, store.status!) }
    return m.ts.map { String(localized: "read \(hm($0))") } ?? ""
  }
}

struct SourceRow: View {
  @Environment(Store.self) private var store
  let m: Quota.Machine, s: Quota.Source, t: T, low: Int, minutes: Int, local: Bool
  var body: some View {
    let ts = s.okAt ?? m.ts
    // AFD §17: data older than 2 × quota.minutes, or from a worker that is off, is old data
    let stale = m.state == "off" || ts.map { store.now.timeIntervalSince($0) > Double(2 * minutes * 60) } == true
    let st = s.state(low: low, stale: stale, reading: store.quotaReading && local)
    let dim = st == .error || st == .stale
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .top, spacing: 20) {
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: sourceTitle(s.name)).font(.system(size: 14, weight: .semibold)).foregroundStyle(t.text)
          if let p = s.plan { Text(verbatim: p).font(.system(size: 12)).foregroundStyle(t.text2) }
        }
        .frame(width: 110, alignment: .leading)
        if !s.wins.isEmpty {
          HStack(alignment: .top, spacing: 22) { ForEach(s.wins, id: \.name) { WindowCell(w: $0, t: t, low: low, dim: dim) } }
        } else if let b = s.credits?.balance {
          Text("Credit balance \(b.formatted(.number.precision(.fractionLength(2))))").font(.system(size: 13).monospacedDigit()).foregroundStyle(t.text).padding(.top, 1)
        } else if let n = note(st) {
          Text(verbatim: n).font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true).padding(.top, 1)
        }
        Spacer(minLength: 0)
        stateLine(st, ts: ts).padding(.top, 1)
      }
      if !s.wins.isEmpty, let n = note(st) {
        Text(verbatim: n).font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true).padding(.leading, 130)
      }
      if st == .permit && local {
        Button { Task { await store.loadQuota(keychain: true) } } label: { Label("Allow Keychain…", systemImage: "key") }
          .disabled(store.quotaReading).padding(.leading, 130)
      }
    }
    .padding(.horizontal, 20).padding(.vertical, 12)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text(verbatim: a11y(st)))
  }

  private var who: String { m.name == "local" || m.name == "host" ? String(localized: "this Mac") : store.title(m.name) }
  /// D-24 text per state; nil = nothing to add.
  private func note(_ st: QState) -> String? {
    switch st {
    case .out:
      let r = s.wins.first { $0.usedPct >= 100 }?.resetAt ?? s.wins.first?.resetAt
      return r.map { String(localized: "\(sourceTitle(s.name)) cannot be used until \(hm($0)).") }
    case .login: return String(localized: "Open \(sourceTitle(s.name)) CLI once on \(who). Sidekick reads again by itself within \(minutes) min.")
    case .permit: return local ? String(localized: "The Claude Code login on this Mac is in the Keychain. macOS asks once; Sidekick only reads the quota.")
                               : String(localized: "The login is in the Keychain of \(who). Allow it from Sidekick on that Mac.")
    case .error:
      let why = switch s.error ?? "" {
        case "timeout": String(localized: "Timed out.")
        case "network": String(localized: "Network.")
        case "shape": String(localized: "Answer shape changed.")
        case let e: e.replacingOccurrences(of: "http", with: "HTTP") + "."
      }
      let next = s.retryAt ?? s.checkedAt?.addingTimeInterval(Double(minutes * 60))
      return [why, s.okAt.map { String(localized: "Numbers from \(hm($0)).") }, next.map { String(localized: "Trying again \(hm($0)).") }].compactMap { $0 }.joined(separator: " ")
    default: return nil
    }
  }
  @ViewBuilder private func stateLine(_ st: QState, ts: Date?) -> some View {
    let v: (String, Color, String)? = switch st {
      case .ok: nil
      case .low: ("exclamationmark.triangle.fill", t.warn, String(localized: "Almost used up"))
      case .out: ("xmark.octagon.fill", t.fail, String(localized: "Used up"))
      case .login: ("person.crop.circle.badge.exclamationmark", t.warn, String(localized: "Needs login"))
      case .permit: ("key", t.warn, String(localized: "Needs Keychain access"))
      case .error: ("exclamationmark.circle", t.fail, String(localized: "Read failed \(s.checkedAt.map(hm) ?? "?")"))
      case .stale: ("clock", t.text2, String(localized: "Old data · \(ts.map(hm) ?? "?")"))
      case .reading: ("arrow.triangle.2.circlepath", t.text2, String(localized: "Reading…"))
    }
    if let v {
      HStack(spacing: 5) {
        Image(systemName: v.0).font(.system(size: 12, weight: .medium)).accessibilityHidden(true)
        Text(verbatim: v.2).font(.system(size: 12, weight: st == .stale || st == .reading ? .regular : .medium))
      }
      .foregroundStyle(v.1).lineLimit(1)
    }
  }
  /// One VoiceOver element per source: machine, source, each window with left and reset, state (brief D-24).
  private func a11y(_ st: QState) -> String {
    var p = [m.name == "local" ? String(localized: "This Mac") : store.title(m.name), sourceTitle(s.name)]
    for w in s.wins {
      let left = max(0, Int((100 - w.usedPct).rounded()))
      p.append(windowTitle(w.name)); p.append(left == 0 ? String(localized: "Used up") : String(localized: "\(left) percent left"))
      if let r = w.resetAt { let l = resetLines(r, now: store.now); p += [l.0, l.1] }
    }
    if let b = s.credits?.balance { p.append(String(localized: "Credit balance \(b.formatted(.number.precision(.fractionLength(2))))")) }
    switch st {
    case .low: p.append(String(localized: "Almost used up"))
    case .out: p.append(String(localized: "Used up"))
    case .login: p.append(String(localized: "Needs login"))
    case .permit: p.append(String(localized: "Needs Keychain access"))
    case .error: p.append(String(localized: "Read failed \(s.checkedAt.map(hm) ?? "?")"))
    case .stale: p.append(String(localized: "Old data · \((s.okAt ?? m.ts).map(hm) ?? "?")"))
    case .reading: p.append(String(localized: "Reading…"))
    case .ok: break
    }
    if let n = note(st) { p.append(n) }
    return p.joined(separator: ", ")
  }
}

/// D-22: label + "n% left", a 6 pt bar filled by what is left (like a battery), reset time and countdown.
struct WindowCell: View {
  @Environment(Store.self) private var store
  let w: Quota.Window, t: T, low: Int
  var dim = false
  var body: some View {
    let left = max(0, min(100, 100 - w.usedPct)), out = left <= 0, isLow = !out && low > 0 && left < Double(low)
    // K30 U92: number and bar fill follow the band; dim (old data, read failed) stays text2; the icon (shown below quota.lowPct) takes the number's colour (B-2)
    let col: Color = dim ? t.text2 : t.color(band(left))
    VStack(alignment: .leading, spacing: 5) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(verbatim: windowTitle(w.name)).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1)
        Spacer(minLength: 4)
        if isLow && !dim { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(col) }
        if out && !dim { Image(systemName: "xmark.octagon.fill").font(.system(size: 11)).foregroundStyle(t.fail) }
        Text(verbatim: out ? String(localized: "Used up") : String(localized: "\(Int(left.rounded()))% left"))
          .font(.system(size: 14, weight: .semibold).monospacedDigit()).foregroundStyle(col)
      }
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(t.raised)
          if out { Capsule().strokeBorder(t.fail, lineWidth: 1) }
          Capsule().fill(dim ? t.text2.opacity(0.55) : band(left) == .caution ? t.cautionFill : col).frame(width: max(0, g.size.width * left / 100))
        }
      }
      .frame(height: 6)
      if let r = w.resetAt {
        let l = resetLines(r, now: store.now)
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: l.0).foregroundStyle(t.text2)
          Text(verbatim: l.1).foregroundStyle(out && !dim ? t.fail : t.text2)
        }
        .font(.system(size: 12).monospacedDigit()).lineLimit(1)
      }
    }
    .frame(width: 200)
  }
}
