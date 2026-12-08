import SwiftUI

// MARK: v1.4 S21 Machines block (DBD §21 D-40, D-41): one panel above the four columns, cell i over column i.
extension Board {
  /// machines[] (BSD 12.2): host first, then workers in config order; numbers null when not read.
  struct M: Decodable, Hashable {
    struct J: Decodable, Hashable { var id: String?, label: String?, cmd: String?, since: Date?, auto: Bool? }
    struct H: Decodable, Hashable { var name: String, cpuPct: Double?, since: Date?, pgid: Int? }
    var name: String, title: String? = nil, kind: String? = nil, role: String? = nil, up: String? = nil, `switch`: String? = nil, reason: String? = nil
    var path: String? = nil, latencyMs: Double? = nil, iface: String? = nil, since: Date? = nil
    var load: Double? = nil, cpuPct: Double? = nil, memFreePct: Double? = nil, running: Int? = nil, maxJobs: Int? = nil, waiting: Int? = nil
    var jobs: [J]? = nil, heavy: [H]? = nil

    enum St { case up, off, down, locked }
    var host: Bool { role == "host" || name == "host" }
    var st: St { host ? .up : reason == "locked" ? .locked : up == "up" ? .up : up == "off" ? .off : .down }
    /// The switch shows the owner's wish: locked or unreachable stays on (D-40c).
    var wanted: Bool { !(`switch` == "off" && reason == "manual") }
    var link: Link? {
      switch path {
      case "cable": .cable
      case "lan": (iface ?? "").localizedCaseInsensitiveContains("wi-fi") ? .wifi : .lan
      case "wifi": .wifi
      case "vpn": .vpn
      default: nil
      }
    }
  }
  /// A board without machines[] (older CLI, first cycle) = host + workers[] with no numbers.
  var cells: [M] {
    if let m = machines, !m.isEmpty { return m }
    return [M(name: "host", title: host?.title, kind: host?.kind, role: "host")]
      + (workers ?? []).map { M(name: $0.name, title: $0.title, kind: $0.kind, role: "worker", up: $0.up, switch: $0.switch, reason: $0.reason, path: $0.path) }
  }
  /// v1.4 U113: the host's filtered copy on a worker. Not readOnly = not a copy; what a copy may not carry is dropped again.
  static func workerCopy(_ d: Data?) -> Board? {
    guard let d, var b = try? decode(d), b.readOnly == true else { return nil }
    b.cards = b.cards.map { var c = $0; c.open = nil; c.actions = nil; c.chat = nil; c.ask = nil; return c }
    b.usage = nil; b.quota = nil
    return b
  }
}

func fmtLoad(_ v: Double?) -> String? { v.map { $0.formatted(.number.precision(.fractionLength(1))) } }
func fmtPct(_ v: Double?) -> String? { v.map { "\(Int($0.rounded()))" } }
/// D-41a: a program's CPU in cores (180% = 1.8), so it is not read as the machine's CPU percent.
func fmtCores(_ pct: Double?) -> String { ((pct ?? 0) / 100).formatted(.number.precision(.fractionLength(1))) }
/// Marks whose name was not there in the last cycle, one per name (two process groups can share a name; numbers do not count).
func newHeavy(_ old: [Board.M.H], _ new: [Board.M.H]) -> [Board.M.H] {
  var seen = Set(old.map(\.name)); return new.filter { seen.insert($0.name).inserted }
}
func heavyNews(_ p: Board.M.H) -> String { String(localized: "Heavy work on the main Mac: \(p.name), \(fmtCores(p.cpuPct)) cores, not through Sidekick.") }

struct MachinesBlock: View {
  @Environment(Store.self) private var store
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let b: Board, t: T, width: CGFloat, readOnly: Bool
  let toggle: (Board.M, Bool) -> Void

  var body: some View {
    let n = width >= 900 ? 4 : width >= 560 ? 2 : 1   // same grid as the columns below
    let colW = (width - 12 * CGFloat(n - 1)) / CGFloat(n), cells = b.cells
    let rows = stride(from: 0, to: cells.count, by: n).map { Array(cells[$0..<min($0 + n, cells.count)]) }
    let k = CGFloat(rows.first?.count ?? 1)
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text("Machines").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 12)
        head
      }
      VStack(spacing: 0) {
        ForEach(rows.indices, id: \.self) { r in
          if r > 0 { Rectangle().fill(t.line).frame(height: 1) }
          HStack(alignment: .top, spacing: 0) {
            ForEach(Array(rows[r].enumerated()), id: \.element.name) { i, m in
              if i > 0 { Rectangle().fill(t.line).frame(width: 1).frame(width: 12).frame(maxHeight: .infinity).accessibilityHidden(true) }
              MachineCell(m: m, b: b, t: t, width: colW, readOnly: readOnly, toggle: toggle)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
        }
      }
      .background(t.surface).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.line, lineWidth: 1))
      .frame(width: k * colW + (k - 1) * 12, alignment: .leading)
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: cells.map { "\($0.name)\($0.st)\($0.running ?? 0)" })
    }
  }

  @ViewBuilder private var head: some View {
    if b.machinesAt == nil {
      HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Reading machines…").font(.system(size: 13)).foregroundStyle(t.text2) }
    } else if let at = b.machinesAt, store.now.timeIntervalSince(at) > 180,
              !(readOnly && abs(b.ts.timeIntervalSince(at)) < 60) {   // S22: the page head already says the board is old
      Label { Text("Machine data from \(hm(at)) · \(Int(store.now.timeIntervalSince(at)) / 60) min ago") } icon: { Image(systemName: "clock") }
        .font(.system(size: 13, weight: .medium)).foregroundStyle(t.warn)
    }
  }
}

struct MachineCell: View {
  @Environment(Store.self) private var store
  let m: Board.M, b: Board, t: T, width: CGFloat, readOnly: Bool
  let toggle: (Board.M, Bool) -> Void
  private var dim: Bool { m.st != .up }
  private var title: String { m.host ? b.host?.title ?? String(localized: "Host") : m.title ?? m.name }
  /// Host: agent cards working on this Mac (the Working column's group), not Sidekick jobs.
  private var agents: Int { b.cards.filter { $0.state == "working" && ($0.machine ?? "host") == "host" && $0.source != "sidekick" }.count }
  private var jobs: [Board.M.J] { m.jobs ?? [] }
  private var ref: Date { b.machinesAt ?? b.ts }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      pic.frame(height: 24)
      Text(verbatim: title).font(.system(size: 14, weight: .semibold)).foregroundStyle(dim ? t.text2 : t.text)
        .lineLimit(1).truncationMode(.tail).padding(.top, 8)
      role.padding(.top, 2)
      HStack(alignment: .top, spacing: 0) {
        stat(fmtLoad(m.load), "", String(localized: "Load")).frame(width: 62, alignment: .leading)
        stat(fmtPct(m.cpuPct), "%", "CPU").frame(width: 58, alignment: .leading)
        stat(fmtPct(m.memFreePct), "%", String(localized: "Memory free"))
        Spacer(minLength: 0)
      }
      .padding(.top, 12)
      if !m.host { slot.padding(.top, 12).frame(minHeight: 53, alignment: .top) }
      else { hostWork.padding(.top, 12).frame(minHeight: 53, alignment: .top) }
      // B-20: before machines are read (machinesAt nil) there is no job or mark data, so neither part is drawn
      if b.machinesAt != nil && m.st == .up && (!m.host || !jobs.isEmpty) { sect { jobList } }
      if m.host && b.machinesAt != nil { sect { marks } }
    }
    .padding(12).frame(width: width, alignment: .topLeading).frame(maxHeight: .infinity, alignment: .top)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "\(title), \(roleText)"))
    .accessibilityValue(Text(verbatim: axValue))
    // the switch stays its own control outside the cell element (DBD §20): cell, then its switch
    .overlay(alignment: .topTrailing) { if !m.host && !readOnly { switchControl.padding(12) } }
  }

  private var pic: some View {
    Canvas { g, _ in
      let d = Dev(m.host ? b.host?.kind ?? m.kind : m.kind ?? m.title)
      if m.host { drawDev(&g, d, CGRect(x: 0, y: 0, width: 36, height: 24), t, lit: true, dim: false, lw: 1.5); return }
      let r = CGRect(x: 20, y: 0, width: 36, height: 24), e = inAnchor(d, r), lw: CGFloat = 2
      if let l = m.link ?? (m.st == .up ? nil : .lan) {   // style = path, colour = state, gap = not connected (DBD §3)
        let col: Color = m.st == .down ? t.fail : m.st == .locked ? t.warn : m.st == .up ? t.accent : t.text2
        var s = StrokeStyle(lineWidth: lw, lineCap: .butt)
        switch l {
        case .cable: break
        case .lan: s.dash = [lw * 3.2, lw * 1.6]
        case .wifi: s.lineCap = .round; s.dash = [0.01, lw * 2.1]
        case .vpn: s.dash = [lw * 4.5, lw * 1.6, lw * 0.9, lw * 1.6]
        }
        var p = Path(); p.move(to: CGPoint(x: 0, y: e.y)); p.addLine(to: e)
        if m.st == .down || m.st == .locked {
          g.stroke(p.trimmedPath(from: 0, to: 0.26), with: .color(col), style: s); g.stroke(p.trimmedPath(from: 0.64, to: 1), with: .color(col), style: s)
        } else { g.stroke(p, with: .color(col), style: s) }
        g.fill(rr(CGRect(x: e.x - lw * 1.76, y: e.y - lw * 1.7, width: lw * 2.2, height: lw * 3.4), lw * 0.6), with: .color(col))
      }
      drawDev(&g, d, r, t, lit: !dim, dim: dim, lw: 1.5)
    }
    .frame(width: m.host ? 36 : 56, height: 24).accessibilityHidden(true)
  }

  private var roleText: String {
    if m.host { return String(localized: "main Mac") }
    switch m.st {
    case .up:
      let base = "worker" + (m.link.map { " · " + linkName($0) } ?? "")
      return m.latencyMs.map { base + " · " + $0.formatted(.number.precision(.fractionLength($0 < 10 ? 1 : 0))) + " ms" } ?? base
    case .off: return String(localized: "worker · switched off")
    case .down: return m.since.map { String(localized: "Unreachable since \(hm($0))") } ?? String(localized: "Unreachable")
    case .locked: return String(localized: "Locked · waiting for password")
    }
  }
  @ViewBuilder private var role: some View {
    switch m.st {
    case _ where m.host: Text(verbatim: roleText).font(.system(size: 12)).foregroundStyle(t.text2)
    case .up:
      let base = "worker" + (m.link.map { " · " + linkName($0) } ?? "")
      ViewThatFits(in: .horizontal) {   // without the latency when it does not fit, then cut the end
        Text(verbatim: roleText).fixedSize()
        Text(verbatim: base).lineLimit(1).truncationMode(.tail)
      }
      .font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text2)
    case .off: Text(verbatim: roleText).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1)
    case .down: Text(verbatim: roleText).font(.system(size: 12, weight: .medium)).foregroundStyle(t.fail).lineLimit(1)
    case .locked:
      HStack(spacing: 4) {
        Image(systemName: "lock").font(.system(size: 11, weight: .medium))
        Text(verbatim: roleText).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.tail)
      }
      .foregroundStyle(t.warn)
    }
  }
  /// \"–\" keeps the number columns aligned between cells (D-40c).
  private func stat(_ v: String?, _ unit: String, _ label: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      (Text(verbatim: v ?? "–").font(.system(size: 15, weight: .semibold).monospacedDigit()).foregroundColor(v == nil ? t.text2 : t.text)
        + Text(verbatim: v == nil ? "" : unit).font(.system(size: 13, weight: .medium)).foregroundColor(t.text2)).lineLimit(1)
      Text(verbatim: label).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1)
    }
  }
  private var hostWork: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(verbatim: agents == 0 ? String(localized: "No agent working") : agents == 1 ? String(localized: "1 agent working") : String(localized: "\(agents) agents working"))
        .font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text2)
      if jobs.isEmpty && b.machinesAt != nil { Text("No Sidekick jobs").font(.system(size: 12)).foregroundStyle(t.text2) }
    }
  }
  private var slotText: (String, String?) {
    let k = m.running ?? jobs.count, mx = m.maxJobs ?? 0, full = mx > 0 && k >= mx
    return (String(localized: "\(k) of \(mx) jobs") + (full ? " · " + String(localized: "full") : ""), (m.waiting ?? 0) > 0 ? String(localized: "\(m.waiting ?? 0) waiting") : nil)
  }
  @ViewBuilder private var slot: some View {
    switch m.st {
    case .up where m.maxJobs != nil:
      let k = m.running ?? jobs.count, mx = m.maxJobs ?? 0, full = k >= mx, (a, w) = slotText
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 3) {
          ForEach(0..<min(mx, 8), id: \.self) { i in
            RoundedRectangle(cornerRadius: 2).fill(i < k ? t.accent : .clear)
              .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(i < k ? .clear : t.text2, lineWidth: 1)).frame(maxWidth: 18).frame(height: 4)
          }
        }
        .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) {   // wrapAtLastDot: "2 of 2 jobs · full" / "3 waiting"
          Text(verbatim: a).font(.system(size: 12, weight: full ? .medium : .regular).monospacedDigit()).foregroundStyle(full ? t.text : t.text2)
          if let w { Text(verbatim: w).font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text2) }
        }
      }
    case .off, .locked: Text("Not taking jobs").font(.system(size: 12)).foregroundStyle(t.text2)
    default: Text(verbatim: "–").font(.system(size: 12)).foregroundStyle(t.text2)
    }
  }
  private func sect<V: View>(@ViewBuilder _ v: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 0) { Rectangle().fill(t.line).frame(height: 1); v().padding(.top, 10) }.padding(.top, 12)
  }
  private func dur(_ j: Board.M.J) -> String { fmtDur(max(0, Int(ref.timeIntervalSince(j.since ?? ref)))) + (j.auto == true ? String(localized: " · auto") : "") }
  @ViewBuilder private var jobList: some View {
    if jobs.isEmpty { Text("No jobs").font(.system(size: 12)).foregroundStyle(t.text2) }
    else {
      VStack(alignment: .leading, spacing: 8) {
        ForEach(Array(jobs.prefix(3).enumerated()), id: \.offset) { _, j in
          VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: j.label ?? j.cmd ?? "").font(.system(size: 13, weight: .medium)).foregroundStyle(t.text).lineLimit(1).truncationMode(.tail)
            Text(verbatim: dur(j)).font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text2).lineLimit(1)
          }
        }
        if jobs.count > 3 {   // text, not a button (D-40d)
          Text(verbatim: jobs.count == 4 ? String(localized: "+1 more job in the Working column") : String(localized: "+\(jobs.count - 3) more jobs in the Working column"))
            .font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }
  private var heavy: [Board.M.H] { (m.heavy ?? []).sorted { ($0.cpuPct ?? 0) > ($1.cpuPct ?? 0) } }
  /// D-41: not an error, no button; biggest CPU first, 3 shown, the rest named on one line.
  @ViewBuilder private var marks: some View {
    if !store.reportRunning && !readOnly {
      Text("Background report stopped: heavy work is not marked.").font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
    } else if heavy.isEmpty {
      Text("No heavy work outside Sidekick.").font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
    } else {
      let shown = Array(heavy.prefix(3)), rest = Array(heavy.dropFirst(3))
      VStack(alignment: .leading, spacing: 6) {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
          Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: 12))
          Text("Heavy work outside Sidekick").font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(t.warn).lineLimit(1)
        ViewThatFits(in: .horizontal) {   // one line per program when it fits, else the numbers under the name
          VStack(alignment: .leading, spacing: 4) { ForEach(shown, id: \.self) { p in HStack(spacing: 6) { pname(p); pdet(p) }.fixedSize() } }
          VStack(alignment: .leading, spacing: 6) { ForEach(shown, id: \.self) { p in VStack(alignment: .leading, spacing: 1) { pname(p).lineLimit(1).truncationMode(.tail); pdet(p) } } }
        }
        if !rest.isEmpty {
          let names = rest.map(\.name).joined(separator: ", ")
          Text(verbatim: rest.count == 1 ? String(localized: "and 1 other program: \(names)") : String(localized: "and \(rest.count) other programs: \(names)"))
            .font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1).truncationMode(.tail)
        }
      }
    }
  }
  private func pname(_ p: Board.M.H) -> Text { Text(verbatim: p.name).font(mono(12)).foregroundColor(t.text) }
  private func pdet(_ p: Board.M.H) -> Text {
    Text(verbatim: String(localized: "\(fmtCores(p.cpuPct)) cores · since \(p.since.map(hm) ?? "–")")).font(.system(size: 12).monospacedDigit()).foregroundColor(t.text2)
  }
  /// VoiceOver reads everything the cell shows, all marks too (D-41b); empty numbers read as such.
  private var axValue: String {
    var v: [String] = []
    if m.load == nil && m.cpuPct == nil && m.memFreePct == nil { v.append(String(localized: "no numbers")) }
    else { v.append("\(String(localized: "Load")) \(fmtLoad(m.load) ?? "–"), CPU \(fmtPct(m.cpuPct).map { $0 + "%" } ?? "–"), \(String(localized: "Memory free")) \(fmtPct(m.memFreePct).map { $0 + "%" } ?? "–")") }
    if m.host { v.append(agents == 1 ? String(localized: "1 agent working") : String(localized: "\(agents) agents working")) }
    else if m.st == .up, m.maxJobs != nil { let (a, w) = slotText; v.append(a); if let w { v.append(w) } }
    else if m.st == .off || m.st == .locked { v.append(String(localized: "Not taking jobs")) }
    v += jobs.map { ($0.label ?? $0.cmd ?? "") + ", " + dur($0) }
    if m.host { v += heavy.map { "\(String(localized: "Heavy work outside Sidekick")): \($0.name), \(String(localized: "\(fmtCores($0.cpuPct)) cores · since \($0.since.map(hm) ?? "–")"))" } }
    return v.joined(separator: ", ")
  }
  private var switchControl: some View {
    let busy = store.isPending(["switch", m.name, m.wanted ? "off" : "on"])
    return ZStack {
      Toggle(isOn: Binding(get: { m.wanted }, set: { toggle(m, $0) })) { Text("\(title) as worker") }
        .toggleStyle(Switch(t: t, big: true)).labelsHidden().disabled(busy).opacity(busy ? 0 : 1)
      if busy { ProgressView().controlSize(.small) }
    }
  }
}
