import SwiftUI
import AppKit

// MARK: S8 Board (R34 R36 R37, DBD §8). Data = `state/board.json` (BSD §6.4) or `sidekick board --json` without `watch`.
struct Board: Decodable {
  struct Host: Decodable { var title: String?, kind: String? }
  struct Source: Decodable { var name: String, ok: Bool, error: String?, since: Date? }
  struct Card: Decodable, Identifiable, Hashable {
    var id: String, source: String, harness: String, agent: String?, machine: String?, title: String?, state: String
    var since: Date?, reason: String?, exit: Int?, open: [String]?
  }
  struct W: Decodable { var name: String, title: String?, kind: String?, up: String? }
  struct Usage: Decodable {
    struct Row: Decodable, Hashable { var provider: String?, model: String?, requests: Int?, input: Int?, cached: Int?, output: Int? }
    var since: Date?, rows: [Row]?   // rows null = read failed (AC17)
  }
  var ts: Date
  var host: Host?
  var sources: [Source]
  var cards: [Card]
  var workers: [W]?
  var usage: Usage?

  static func decode(_ d: Data) throws -> Board {
    let j = JSONDecoder(); j.dateDecodingStrategy = .iso8601
    return try j.decode(Board.self, from: d)
  }
  static let states = ["decide", "working", "done", "stuck"]
  /// decide oldest first (U9), the rest newest first; the CLI already sorts, the app does not rely on it.
  func cards(_ s: String) -> [Card] {
    let c = cards.filter { $0.state == s }
    return c.sorted { s == "decide" ? ($0.since ?? ts) < ($1.since ?? ts) : ($0.since ?? ts) > ($1.since ?? ts) }
  }
  func title(_ m: String?) -> String {
    guard let m, m != "host" else { return host?.title ?? String(localized: "Host") }
    let w = workers?.first { $0.name == m }
    return w?.title ?? m
  }
  func dev(_ m: String?) -> Dev { Dev(m == nil || m == "host" ? host?.kind ?? "mini" : workers?.first { $0.name == m }?.kind ?? m) }
  func off(_ m: String?) -> Bool { workers?.first { $0.name == m }?.up == "off" }
  /// Sources = adaptors that read fine (DBD §8); 9router is not a source.
  var sourcesRead: Int { sources.filter(\.ok).count }
}

/// "3 h 10 min" / "24 min": waiting time on decide cards.
func fmtWait(_ sec: TimeInterval) -> String {
  let m = max(0, Int(sec) / 60), h = m / 60
  if h == 0 { return String(localized: "\(m) min") }
  return m % 60 == 0 ? String(localized: "\(h) h") : String(localized: "\(h) h \(m % 60) min")
}
/// EN "1.24M" "610K", ID "1,24 jt" "610 rb" (Foundation compact names follow the app language).
func fmtTokens(_ n: Int?) -> String { (n ?? 0).formatted(.number.notation(.compactName).precision(.significantDigits(1...3))) }

/// Runs a card's `open` argv straight, never through a shell (AC15); the first word must be a program on PATH.
func openCard(_ argv: [String]) {
  guard let exe = argv.first, !exe.isEmpty, !exe.contains("/") else { return }
  let h = FileManager.default.homeDirectoryForCurrentUser.path
  let dirs = ["\(h)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
  guard let path = dirs.map({ "\($0)/\(exe)" }).first(where: FileManager.default.isExecutableFile) else { return }
  let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = Array(argv.dropFirst())
  p.environment = ProcessInfo.processInfo.environment.merging(["PATH": dirs.joined(separator: ":")]) { $1 }
  p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
  try? p.run()
}

struct BoardPage: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @FocusState private var focus: String?
  @State private var showAllDone = false
  @State private var installing = false

  var body: some View {
    let t = T(scheme)
    GeometryReader { geo in
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          header(t)
          if let b = store.board {
            columns(b, t, width: geo.size.width - 48)
            if let u = b.usage { Panel(t: t) { UsagePanel(u: u, t: t) } }
            Text(verbatim: "\(String(localized: "\(b.sourcesRead) sources read")) · \(String(localized: "omp, Codex and Antigravity outside Orca can only report working or done."))")
              .font(.system(size: 12)).foregroundStyle(t.text2)
          } else if let e = store.boardError {
            ContentUnavailableView { Label("The board could not be read", systemImage: "exclamationmark.triangle") } description: { Text(verbatim: e) }
          } else {
            HStack { ProgressView().controlSize(.small); Text("Loading the board…").foregroundStyle(t.text2) }.frame(maxWidth: .infinity, minHeight: 150)
          }
        }
        .padding(24)
      }
    }
    .background(t.canvas)
    // R34: without `watch` the app asks the CLI itself, only while this tab is on screen; redrawn every 60 s (TRD)
    .task { while !Task.isCancelled { await store.loadBoard(direct: true); try? await Task.sleep(for: .seconds(60)) } }
    .toolbar { Button { Task { await store.loadBoard(direct: true) } } label: { Label("Refresh", systemImage: "arrow.clockwise") }.keyboardShortcut("r") }
  }

  @ViewBuilder private func header(_ t: T) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 12) {
        Text("Board").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
        Spacer()
        if !store.reportRunning {
          Image(systemName: "exclamationmark.triangle").foregroundStyle(t.warn).accessibilityHidden(true)
          Text("Background report stopped.").font(.system(size: 14, weight: .medium)).foregroundStyle(t.warn)
          Button("Install background report") {
            installing = true
            Task { _ = try? await cli(["watch", "install"]); await store.loadBoard(direct: false); installing = false }
          }.buttonStyle(.borderedProminent).disabled(installing || store.demo != nil)
        } else if let b = store.board {
          Text("Updated \(hm(b.ts))").font(.system(size: 14)).foregroundStyle(t.text)
        }
      }
      .frame(minHeight: 32)
      if !store.reportRunning {
        Text("The board loads directly while this tab is open. Telegram and the web page stop until the background report runs again.")
          .font(.system(size: 13)).foregroundStyle(t.text2)
      }
    }
  }

  private func columns(_ b: Board, _ t: T, width: CGFloat) -> some View {
    let n = width >= 900 ? 4 : width >= 560 ? 2 : 1   // DESAIN S8: narrow 2×2, very narrow one stack
    let cols = Board.states.map { b.cards($0) }
    let order = cols.flatMap { $0.map(\.id) }   // focus order = reading order
    return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: n), alignment: .leading, spacing: 24) {
      ForEach(Array(Board.states.enumerated()), id: \.offset) { i, s in
        column(s, cols[i], b, t)
      }
    }
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: order)
    // keyboard (DESAIN S8): Tab = next column, ↑/↓ inside a column, Return/Space opens
    .onKeyPress(.tab) { jumpColumn(cols, 1) }
    .onKeyPress(.downArrow) { step(cols, 1) }
    .onKeyPress(.upArrow) { step(cols, -1) }
    .onKeyPress(.return) { activate(b) }
    .onKeyPress(.space) { activate(b) }
  }

  private func visible(_ s: String, _ cs: [Board.Card]) -> [Board.Card] { s == "done" && !showAllDone ? Array(cs.prefix(5)) : cs }
  private func jumpColumn(_ cols: [[Board.Card]], _ d: Int) -> KeyPress.Result {
    guard let f = focus, let i = cols.firstIndex(where: { $0.contains { $0.id == f } }) else { return .ignored }
    for k in 1...4 { let j = (i + d * k + 4) % 4; if let c = visible(Board.states[j], cols[j]).first { focus = c.id; return .handled } }
    return .handled
  }
  private func step(_ cols: [[Board.Card]], _ d: Int) -> KeyPress.Result {
    guard let f = focus, let i = cols.firstIndex(where: { $0.contains { $0.id == f } }) else { return .ignored }
    let v = visible(Board.states[i], cols[i])
    guard let k = v.firstIndex(where: { $0.id == f }), v.indices.contains(k + d) else { return .handled }
    focus = v[k + d].id; return .handled
  }
  private func activate(_ b: Board) -> KeyPress.Result {
    guard let f = focus, let c = b.cards.first(where: { $0.id == f }), let o = c.open else { return .ignored }
    if store.demo == nil { openCard(o) }
    return .handled
  }

  private static let sym = ["decide": "questionmark.circle", "done": "checkmark.circle", "stuck": "exclamationmark.triangle"]
  private func name(_ s: String) -> String {
    switch s {
    case "decide": String(localized: "Needs your decision")
    case "working": String(localized: "Working")
    case "done": String(localized: "Done today")
    default: String(localized: "Stuck or missed")
    }
  }
  private func symColor(_ s: String, _ t: T) -> Color { ["decide": t.warn, "working": t.accent, "done": t.text2][s] ?? t.fail }

  @ViewBuilder private func column(_ s: String, _ cs: [Board.Card], _ b: Board, _ t: T) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        if s == "working" { WorkingDots(c: t.accent) } else {
          Image(systemName: Self.sym[s]!).font(.system(size: 13, weight: .medium)).foregroundStyle(symColor(s, t)).accessibilityHidden(true)
        }
        Text(verbatim: name(s)).font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text).lineLimit(1)
        Text(cs.count, format: .number).font(.system(size: 13).monospacedDigit()).foregroundStyle(t.text2)
      }
      .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      Rectangle().fill(t.line).frame(height: 1).padding(.bottom, 4)
      if s == "stuck" {
        ForEach(b.sources.filter { !$0.ok }, id: \.name) { src in
          let n = src.name == "hermes-chat" ? String(localized: "Hermes chat") : b.cards.first { $0.source == src.name }?.harness ?? src.name
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle").accessibilityHidden(true)
            Text(verbatim: src.since.map { String(localized: "\(n) not readable since \(hm($0))") } ?? String(localized: "\(n) not readable"))
              .fixedSize(horizontal: false, vertical: true)
          }
          .font(.system(size: 12)).foregroundStyle(t.warn).padding(.bottom, 4)
        }
      }
      if cs.isEmpty {
        Text(verbatim: empty(s)).font(.system(size: 13)).foregroundStyle(t.text2)
      } else if s == "working" {
        // grouped per machine: host first, then workers in config order; a machine without cards is not shown
        let ms = (["host"] + (b.workers ?? []).map(\.name) + cs.compactMap(\.machine)).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        ForEach(ms.filter { m in cs.contains { ($0.machine ?? "host") == m } }, id: \.self) { m in
          let g = cs.filter { ($0.machine ?? "host") == m }
          HStack(spacing: 6) {
            DevIcon(d: b.dev(m), t: t, dim: b.off(m)).frame(width: 22, height: 14)
            Text(verbatim: b.title(m)).font(.system(size: 12, weight: .semibold))
            Text(g.count, format: .number).font(.system(size: 12).monospacedDigit())
          }
          .foregroundStyle(t.text2).padding(.top, m == ms.first(where: { m in cs.contains { ($0.machine ?? "host") == m } }) ? 0 : 8)
          .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
          ForEach(g) { c in cardView(c, b, t, machine: false) }
        }
      } else {
        ForEach(visible(s, cs)) { c in cardView(c, b, t, machine: true) }
        if s == "done" && cs.count > 5 && !showAllDone {
          Button { showAllDone = true } label: { Text("Show \(cs.count - 5) more from today") }
            .buttonStyle(.link).font(.system(size: 13, weight: .medium)).foregroundStyle(t.accent).padding(.top, 4)
        }
      }
    }
  }
  private func empty(_ s: String) -> String {
    switch s {
    case "decide": String(localized: "Nothing is waiting for you.")
    case "working": String(localized: "No agent or job is working.")
    case "done": String(localized: "Nothing finished today yet.")
    default: String(localized: "Nothing is stuck.")
    }
  }

  private func when(_ c: Board.Card, _ b: Board) -> (String, Color?) {
    let t0 = c.since ?? b.ts, t = T(scheme)
    switch c.state {
    case "decide": return (String(localized: "waiting \(fmtWait(b.ts.timeIntervalSince(t0)))"), t.warn)
    case "working": return (String(localized: "since \(hm(t0))"), nil)
    case "done": return (String(localized: "done \(hm(t0))"), nil)
    default:
      switch c.reason {
      case "failed": return (String(localized: "Failed · exit \(c.exit ?? 1)"), t.fail)
      case "blocked": return (String(localized: "Blocked since \(hm(t0))"), t.fail)
      default: return (String(localized: "No news since \(hm(t0))"), t.fail)
      }
    }
  }

  private func cardView(_ c: Board.Card, _ b: Board, _ t: T, machine: Bool) -> some View {
    let (w, wc) = when(c, b), sk = c.source == "sidekick"
    let a11y = ([c.agent, c.harness, c.title] + (machine ? [b.title(c.machine)] : []) + [w]).compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    return CardBox(t: t, openable: c.open != nil, focused: focus == c.id) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(verbatim: c.agent ?? "").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text).layoutPriority(1)
          Text(verbatim: c.harness).font(.system(size: 12)).foregroundStyle(t.text2)
          Spacer(minLength: 0)
          if c.open != nil { Image(systemName: "arrow.up.forward.app").font(.system(size: 12)).foregroundStyle(t.text2).accessibilityHidden(true) }
        }
        .lineLimit(1)
        Text(verbatim: c.title ?? "").font(sk ? mono(13) : .system(size: 14)).foregroundStyle(t.text).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        // the time or reason is never cut (DESAIN S8): too narrow for one line = it moves under the machine
        let mc = HStack(spacing: 5) {
          DevIcon(d: b.dev(c.machine), t: t, dim: b.off(c.machine)).frame(width: 18, height: 12)
          Text(verbatim: b.title(c.machine)).foregroundStyle(t.text2)
        }
        let wt = Text(verbatim: w).foregroundStyle(wc ?? t.text2).fontWeight(wc == nil ? .regular : .medium)
        Group {
          if machine {
            ViewThatFits(in: .horizontal) {
              // fixedSize: a compressible row "fits" by truncating the machine name (B-4), so make it report its full width
              HStack(spacing: 5) { mc; Text(verbatim: "·").foregroundStyle(t.text2); wt }.fixedSize()
              VStack(alignment: .leading, spacing: 2) { mc; wt }
            }
          } else { wt }
        }
        .font(.system(size: 12)).lineLimit(1)
      }
    }
    .focusable().focused($focus, equals: c.id)
    .onTapGesture { if let o = c.open, store.demo == nil { openCard(o) } }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: a11y))
    .accessibilityAddTraits(c.open != nil ? .isButton : [])
    .accessibilityHint(c.open != nil ? Text("Open in \(c.harness)") : Text(verbatim: ""))
    .accessibilityAction { if let o = c.open, store.demo == nil { openCard(o) } }
    .transition(.opacity)
  }
}

/// Card frame: surface, 1 px line, radius 8, padding 12; hover fills raised only when the card opens something.
struct CardBox<C: View>: View {
  let t: T, openable: Bool, focused: Bool
  @ViewBuilder let content: C
  @State private var hover = false
  var body: some View {
    content.padding(12).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 8).fill(openable && hover ? t.raised : t.surface))
      .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(t.line, lineWidth: 1))
      .overlay(RoundedRectangle(cornerRadius: 9).stroke(t.accent, lineWidth: 2).padding(-1).opacity(focused ? 1 : 0))
      .contentShape(RoundedRectangle(cornerRadius: 8))
      .onHover { hover = $0 }
      .focusEffectDisabled()
  }
}

/// Working column symbol: eight 2×2 dots on whole pixels like the web `s-working`; circle.dotted at 13 pt reads as a plain ring at 1x (review T19 B-3).
struct WorkingDots: View {
  let c: Color
  var body: some View {
    Canvas { g, _ in
      for k in 0..<8 {
        let a = Double(k) * .pi / 4
        g.fill(Path(CGRect(x: (6 + 5 * cos(a)).rounded(), y: (6 + 5 * sin(a)).rounded(), width: 2, height: 2)), with: .color(c))
      }
    }
    .frame(width: 14, height: 14).accessibilityHidden(true)
  }
}

struct DevIcon: View {
  let d: Dev, t: T, dim: Bool
  var body: some View {
    Canvas { g, s in drawDev(&g, d, CGRect(origin: .zero, size: s), t, lit: !dim, dim: dim, lw: 1.2) }.accessibilityHidden(true)
  }
}

/// R36: today's 9router usage per model, under the board; no cost column; rows null = read failed.
struct UsagePanel: View {
  let u: Board.Usage, t: T
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("9router usage today").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        if let s = u.since { Text("since \(hm(s))").font(.system(size: 13)).foregroundStyle(t.text2) }
      }
      if let rows = u.rows {
        let sum = { (k: KeyPath<Board.Usage.Row, Int?>) in rows.reduce(0) { $0 + ($1[keyPath: k] ?? 0) } }
        Grid(alignment: .trailing, horizontalSpacing: 24, verticalSpacing: 8) {
          GridRow {
            Text("Model").gridColumnAlignment(.leading); Text("Provider").gridColumnAlignment(.leading)
            Text("Requests"); Text("Input"); Text("Cache"); Text("Output")
          }
          .font(.system(size: 13, weight: .medium)).foregroundStyle(t.text2)
          ForEach(rows, id: \.self) { r in
            Divider().overlay(t.line)
            GridRow {
              Text(verbatim: r.model ?? "").font(mono(13)).foregroundStyle(t.text)
              Text(verbatim: r.provider ?? "").foregroundStyle(t.text2)
              Text(r.requests ?? 0, format: .number); Text(verbatim: fmtTokens(r.input)); Text(verbatim: fmtTokens(r.cached)); Text(verbatim: fmtTokens(r.output))
            }
            .foregroundStyle(t.text)
          }
          Divider().overlay(t.line)
          GridRow {
            Text("Total").gridColumnAlignment(.leading); Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            Text(sum(\.requests), format: .number); Text(verbatim: fmtTokens(sum(\.input))); Text(verbatim: fmtTokens(sum(\.cached))); Text(verbatim: fmtTokens(sum(\.output)))
          }
          .font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text)
        }
        .font(.system(size: 13).monospacedDigit())
        .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        Text("Not available right now.").font(.system(size: 13)).foregroundStyle(t.text2)
      }
    }
    .padding(16)
  }
}
