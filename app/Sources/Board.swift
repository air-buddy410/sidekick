import SwiftUI
import AppKit

// MARK: S8 Board (R34 R36 R37, DBD §8). Data = `state/board.json` (BSD §6.4) or `sidekick board --json` without `watch`.
struct Board: Decodable {
  struct Host: Decodable { var title: String?, kind: String? }
  struct Source: Decodable { var name: String, ok: Bool, error: String?, since: Date? }
  struct Card: Decodable, Identifiable, Hashable {
    var id: String, source: String, harness: String, agent: String?, machine: String?, title: String?, state: String
    var since: Date?, reason: String?, exit: Int?, open: [String]?
    var ask: String?, answered: Bool?, actions: [String]?, stale: Bool?, chat: String?   // v1.2 BSD 8.2, Hermes Kanban only
    var subs: Int?   // U141 (BSD 12.11): busy sub-agents of a Hermes chat
    var acts: [String] { actions ?? [] }
    /// Answer or Resume, never both (BSD 8.2).
    var main: String? { acts.contains("answer") ? "answer" : acts.contains("resume") ? "resume" : nil }
    /// Only a t.me link opens: board.json is a file on disk, not trusted (R52).
    var chatURL: URL? { chat.flatMap { $0.hasPrefix("https://t.me/") ? URL(string: $0) : nil } }
  }
  struct W: Decodable { var name: String, title: String?, kind: String?, up: String?, `switch`: String?, reason: String?, path: String? }   // B-21: switch/reason/path for the first-cycle cells
  /// v1.4 U128: a long open Telegram session. Counts only; link is null unless the chat handle is public.
  /// U128b: alias (bot name) and chat (name + dm/group) come from the profile file and the session row.
  struct HS: Decodable { var profile: String, alias: String?, chat: String?, kind: String?, title: String?, messages: Int?, link: String? }
  /// U128b: who and where, e.g. "Nova (enterprise) · Group: PerumNet Enterprise Agents" or "Bruno (infra) · Private chat".
  static func sessionWho(_ s: HS) -> String {
    let name = (s.alias?.isEmpty == false) ? s.alias! : s.profile
    var who = name == s.profile ? name : name + " (" + s.profile + ")"
    if s.kind == "group" {
      who += " · " + String(localized: "Group")
      if let c = s.chat, !c.isEmpty { who += ": " + c }
    } else if s.kind == "dm" {
      who += " · " + String(localized: "Private chat")
    }
    return who
  }
  /// U128b: the session itself, e.g. "Konfirmasi model dan kuota Claude habis · 508 messages".
  static func sessionWhat(_ s: HS) -> String? {
    let parts = [s.title ?? "", String(localized: "\(s.messages ?? 0) messages")].filter { !$0.isEmpty }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
  /// U128/BSD 12.7: only a proven https t.me chat URL becomes a link: exact host, no userinfo, no port, handle or topic path.
  static func tgLink(_ s: String?) -> URL? {
    guard let s, let u = URLComponents(string: s), u.scheme == "https", u.host == "t.me", u.user == nil,
          u.password == nil, u.port == nil, u.query == nil, u.fragment == nil,
          u.path.range(of: #"^/[A-Za-z0-9_]{5,}(/[0-9]{1,20})?$"#, options: .regularExpression) != nil
    else { return nil }
    return u.url
  }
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
  var quota: Quota?   // v1.3 BSD 9.3, written by watch
  var staleDays: Int?, hermes: Bool?, waitMinutes: Int?
  var machines: [M]?, machinesAt: Date?, queue: [Queued]?   // v1.4 BSD 12.2
  var readOnly: Bool?, truncated: Bool?                      // v1.4 BSD 12.3: the copy on a worker
  var sessions: [HS]?                                        // v1.4 BSD 12.5: host only, never on a worker copy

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

/// "9 days": waiting time on stale cards, at least 1.
func fmtDays(_ sec: TimeInterval) -> String {
  let d = max(1, Int(sec) / 86400)
  return d == 1 ? String(localized: "1 day") : String(localized: "\(d) days")
}

enum Tone { case ok, warn, fail }
struct Note: Equatable { var text: String, tone: Tone }
/// D-15: what one `sidekick board <action>` result means to the owner (R51).
func actionNote(_ r: String, _ a: String, agent: String) -> Note {
  switch r {
  case "ready": Note(text: a == "answer" ? String(localized: "Answer sent. \(agent) can continue.") : String(localized: "Resumed. \(agent) can continue."), tone: .ok)
  case "todo": Note(text: String(localized: "Answer saved. The task waits for its parent."), tone: .ok)
  case "closed": Note(text: String(localized: "Card closed. The task is archived in Hermes."), tone: .ok)
  case "partial": Note(text: String(localized: "Answer saved, task still blocked. Press Resume."), tone: .warn)
  case "changed": Note(text: String(localized: "This task changed elsewhere. Board refreshed."), tone: .warn)
  case "children": Note(text: String(localized: "Can't close: child tasks still wait."), tone: .fail)
  case "no-hermes": Note(text: String(localized: "Actions off: Hermes CLI not found."), tone: .fail)
  case _ where r.hasPrefix("error:"): Note(text: String(r.dropFirst(6)), tone: .fail)
  default: Note(text: a == "answer" ? String(localized: "Not sent · exit 1. Your answer is still here.") : String(localized: "Failed · exit \(1)"), tone: .fail)
  }
}
/// Symbol + text, never colour alone; ok stays quiet (text2).
struct NoteLine: View {
  let n: Note, t: T
  var body: some View {
    let (sym, c) = n.tone == .ok ? ("checkmark.circle", t.text2) : n.tone == .warn ? ("exclamationmark.triangle", t.warn) : ("xmark.octagon", t.fail)
    Label { Text(verbatim: n.text).foregroundStyle(n.tone == .ok ? t.text : c).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: sym).foregroundStyle(c) }
      .font(.system(size: 13, weight: .medium))
  }
}
func announce(_ n: Note) { AccessibilityNotification.Announcement(n.text).post() }

/// "3 h 10 min" / "24 min": waiting time on decide cards.
func fmtWait(_ sec: TimeInterval) -> String {
  let m = max(0, Int(sec) / 60), h = m / 60
  if h == 0 { return String(localized: "\(m) min") }
  return m % 60 == 0 ? String(localized: "\(h) h") : String(localized: "\(h) h \(m % 60) min")
}
/// Time in the queue, whole minutes (brief C-6: "60 min", not "1 h"); the limit is at most 1440.
func fmtWaited(_ ms: Int?) -> String { String(localized: "\((ms ?? 0) / 60_000) min") }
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
  @State private var showStale = false
  @State private var answering: Board.Card?
  @State private var closing: Board.Card?
  @State private var reason = ""
  @State private var releasing: Worker?
  @FocusState private var rfocus: Int?
  /// S22 (D-42): a worker shows the host's copy, read only.
  private var ro: Bool { store.role == "worker" }

  var body: some View {
    let t = T(scheme)
    GeometryReader { geo in
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          header(t)
          if ro, b == nil { workerEmpty(t) }
          else if let b = store.board {
            if let n = store.boardNote { NoteLine(n: n, t: t) }
            if !ro, let ss = b.sessions, !ss.isEmpty { sessionRows(ss, t) }
            if showStale { stalePage(b, t) } else {
            MachinesBlock(b: b, t: t, width: geo.size.width - 48, readOnly: ro, toggle: toggleWorker).padding(.bottom, 8)   // 16 + 8 = 24 to the columns (D-40a)
            if let w = releasing {
              ReleaseConfirm(w: w, t: t, focus: $rfocus, cancel: { releasing = nil }, release: { store.setWorker(w, on: false); releasing = nil })
            }
            columns(b, t, width: geo.size.width - 48)
            if ro { Panel(t: t) { VStack(spacing: 0) { QueueTable(queue: b.queue ?? [], title: b.title, t: t, limit: b.waitMinutes, now: b.ts) } } }   // D-42b
            if !ro, let u = b.usage { Panel(t: t) { UsagePanel(u: u, t: t) } }
            Text(verbatim: "\(String(localized: "\(b.sourcesRead) sources read")) · \(String(localized: "omp, Codex and Antigravity outside Orca can only report working or done."))")
              .font(.system(size: 12)).foregroundStyle(t.text2)
            }
          } else if let e = store.boardError {
            ContentUnavailableView { Label("The board could not be read", systemImage: "exclamationmark.triangle") } description: { Text(verbatim: e) }
          } else {
            HStack { ProgressView().controlSize(.small); Text("Loading the board…").foregroundStyle(t.text2) }.frame(maxWidth: .infinity, minHeight: 150)
          }
        }
        .padding(24)
        // A = Answer/Resume, T = Telegram, Delete = Close on the focused card (AC40 keyboard only)
        .onKeyPress(characters: CharacterSet(charactersIn: "aAtT")) { k in keyAct(k.characters.lowercased()) }
        .onKeyPress(.delete) { keyAct("close") }
      }
    }
    .background(t.canvas)
    .sheet(item: $answering) { c in AnswerSheet(c: c, t: T(scheme)) }
    .alert("Close this card?", isPresented: Binding(get: { closing != nil }, set: { if !$0 { closing = nil } }), presenting: closing) { c in
      TextField("Reason (optional)", text: $reason)
      Button("Cancel", role: .cancel) { reason = "" }
      Button("Close card", role: .destructive) { let r = reason; reason = ""; run("close", c, r) }
    } message: { c in
      Text("\(c.agent ?? "") · \(c.title ?? "") · waiting \(fmtDays((store.board?.ts ?? .now).timeIntervalSince(c.since ?? .now))). The task is archived in Hermes. Sidekick can't undo this.")
    }
    // R34: without `watch` the app asks the CLI itself, only while this tab is on screen; redrawn every 60 s (TRD)
    // U139: with `watch` running this is a file read, so it follows board.json every 5 s; the CLI path stays at 60 s
    .task { while !Task.isCancelled { await store.loadBoard(direct: true); try? await Task.sleep(for: .seconds(store.reportRunning ? 5 : 60)) } }
    // U135: no second Refresh here; the window toolbar has the one button (board + quota in one go)
  }

  private var b: Board? { store.board }
  private func toggleWorker(_ m: Board.M, _ on: Bool) {
    guard let w = store.workers.first(where: { $0.name == m.name }) else { return }
    if on { store.setWorker(w, on: true) } else { releasing = w }   // same confirm as Overview and the menu
  }
  /// D-42c: no copy yet, or a broken one; no guessing at the host's version.
  private func workerEmpty(_ t: T) -> some View {
    VStack(spacing: 10) {
      Image(systemName: "tray").font(.system(size: 28)).foregroundStyle(t.text2).accessibilityHidden(true)
      Text("No board from the main Mac yet.").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
      (Text("The board arrives once the main Mac reaches this Mac. An older main Mac version or a ") + Text(verbatim: "board.toWorkers").font(mono(13))
        + Text(" setting that is off sends no board."))
        .font(.system(size: 13)).foregroundStyle(t.text2).multilineTextAlignment(.center).frame(maxWidth: 470).fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, minHeight: 380)
    .accessibilityElement(children: .combine)
  }

  /// U128: one line per long open session, same shape as the source note. No actions; a link only when the chat handle is public.
  /// U128b (owner, 10-12): bot alias and chat first, so two sessions of one profile in different chats read apart.
  private func sessionRows(_ ss: [Board.HS], _ t: T) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Long Hermes sessions").font(.system(size: 12, weight: .semibold)).foregroundStyle(t.text2)
      Text("Big by stored message count, not a measure of the model's context.").font(.system(size: 11)).foregroundStyle(t.text2)
      ForEach(Array(ss.enumerated()), id: \.offset) { _, s in
        HStack(spacing: 6) {
          Image(systemName: "clock").font(.system(size: 12)).foregroundStyle(t.warn).accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: Board.sessionWho(s)).font(.system(size: 13, weight: .medium)).foregroundStyle(t.text).lineLimit(1)
            if let rest = Board.sessionWhat(s) {
              Text(verbatim: rest).font(.system(size: 11)).foregroundStyle(t.text2).lineLimit(1)
            }
          }
          Spacer(minLength: 8)
          if let u = Board.tgLink(s.link) {
            Button("Telegram") { NSWorkspace.shared.open(u) }
              .buttonStyle(.borderless).font(.system(size: 12)).foregroundStyle(t.text)
          }
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  @ViewBuilder private func header(_ t: T) -> some View {
    if ro { roHeader(t) } else { hostHeader(t) }
  }
  /// D-42a/c: where the board came from and how old it is; one read-only line; the cut-short note.
  @ViewBuilder private func roHeader(_ t: T) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 12) {
        Text("Board").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
        Spacer()
        if let b {
          let ago = Int(store.now.timeIntervalSince(b.ts)) / 60
          if ago > 3 {
            Label { Text("Board from the main Mac at \(hm(b.ts)) · \(ago) min ago") } icon: { Image(systemName: "clock") }
              .font(.system(size: 14, weight: .medium)).foregroundStyle(t.warn)
          } else {
            Text("Board from the main Mac at \(hm(b.ts))").font(.system(size: 14)).foregroundStyle(t.text)
          }
        }
      }
      .frame(minHeight: 32)
      // host.title only comes with a copy; without one the sentence leaves the name out instead of guessing
      Label { (b?.host?.title.map { Text("Read only on this worker. Answer cards and switch workers on the main Mac (\($0)).") }
                ?? Text("Read only on this worker. Answer cards and switch workers on the main Mac.")).fixedSize(horizontal: false, vertical: true) }
        icon: { Image(systemName: "eye") }
        .font(.system(size: 13)).foregroundStyle(t.text2)
      if b?.truncated == true {
        Label { Text("This copy is cut short: some cards were not sent. Column counts only include cards that arrived; the full board is on the main Mac.").fixedSize(horizontal: false, vertical: true) }
          icon: { Image(systemName: "rectangle.stack.badge.minus") }
          .font(.system(size: 13, weight: .medium)).foregroundStyle(t.warn).padding(.top, 12)
      }
    }
  }
  @ViewBuilder private func hostHeader(_ t: T) -> some View {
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
      if store.board?.hermes == false {
        Text("Actions off: Hermes CLI not found.").font(.system(size: 12)).foregroundStyle(t.text2)
      }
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
  private func keyAct(_ k: String) -> KeyPress.Result {
    guard let f = focus, let c = store.board?.cards.first(where: { $0.id == f }) else { return .ignored }
    switch k {
    case "a": guard let m = c.main else { return .ignored }; mainAction(c, m)
    case "t": guard let u = c.chatURL else { return .ignored }; NSWorkspace.shared.open(u)
    default: guard c.acts.contains("close") else { return .ignored }; closing = c
    }
    return .handled
  }
  private func mainAction(_ c: Board.Card, _ m: String) { if m == "answer" { answering = c } else { run("resume", c, nil) } }
  private func run(_ a: String, _ c: Board.Card, _ text: String?) {
    store.boardNote = Note(text: String(localized: "Sending…"), tone: .ok)
    Task {
      let n = actionNote(await store.act(a, c, text: text), a, agent: c.agent ?? "")
      store.boardNote = n; announce(n)
    }
  }

  /// D-11 S13: replaces the board on the same page, oldest first, one card at a time.
  @ViewBuilder private func stalePage(_ b: Board, _ t: T) -> some View {
    let cs = b.cards.filter { $0.stale == true }.sorted { ($0.since ?? b.ts) < ($1.since ?? b.ts) }
    VStack(alignment: .leading, spacing: 12) {
      Button { showStale = false } label: { Text(verbatim: "‹ " + String(localized: "Board")) }
        .buttonStyle(.link).font(.system(size: 13, weight: .medium)).foregroundStyle(t.accent)
      VStack(alignment: .leading, spacing: 4) {
        Text("Stale cards · \(cs.count)").font(.system(size: 17, weight: .semibold)).foregroundStyle(t.text).accessibilityAddTraits(.isHeader)
        Text("Decide each card. Nothing is closed in bulk.").font(.system(size: 13)).foregroundStyle(t.text2)
      }
      if cs.isEmpty { Text("No stale cards.").font(.system(size: 13)).foregroundStyle(t.text2) }
      ForEach(cs) { c in cardView(c, b, t, machine: true, ask: true) }
    }
    .frame(maxWidth: 720, alignment: .leading)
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
      if s == "decide", !ro, case let n = b.cards.filter({ $0.stale == true }).count, n > 0 {
        let d = b.staleDays ?? 7
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Image(systemName: "clock").foregroundStyle(t.warn).accessibilityHidden(true)
          Text(verbatim: n == 1 ? String(localized: "1 card waiting over \(d) days") : String(localized: "\(n) cards waiting over \(d) days"))
            .foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 4)
          Button("Review") { showStale = true }.buttonStyle(.link).foregroundStyle(t.accent)
        }
        .font(.system(size: 13)).padding(.bottom, 4)
      }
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
    if c.stale == true { return (String(localized: "Stale · waiting \(fmtDays(b.ts.timeIntervalSince(t0)))"), t.warn) }
    switch c.state {
    case "decide": return (String(localized: "waiting \(fmtWait(b.ts.timeIntervalSince(t0)))"), t.warn)
    case "working": return (String(localized: "since \(hm(t0))"), nil)
    case "done": return (String(localized: "done \(hm(t0))"), nil)
    default:
      switch c.reason {
      case "failed": return (String(localized: "Failed · exit \(c.exit ?? 1)"), t.fail)
      case "expired": return (String(localized: "Expired \(hm(t0))"), t.warn)   // D-35: never ran, warn
      case "blocked": return (String(localized: "Blocked since \(hm(t0))"), t.fail)
      case "triage": return (String(localized: "Bot asked again · \(hm(t0))"), t.fail)
      case "waiting-bot": return (String(localized: "Unblocked, bot hasn't picked it up · \(fmtWait(b.ts.timeIntervalSince(t0)))"), t.fail)
      default: return (String(localized: "No news since \(hm(t0))"), t.fail)
      }
    }
  }

  private func cardView(_ c: Board.Card, _ b: Board, _ t: T, machine: Bool, ask: Bool = false) -> some View {
    let (w0, wc) = when(c, b), sk = c.source == "sidekick"
    let w = (c.subs ?? 0) > 0 ? w0 + " · " + String(localized: "\(c.subs!) sub-agents") : w0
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
        if ask, let a = c.ask { Text(verbatim: a).font(.system(size: 13)).foregroundStyle(t.text2).lineLimit(3) }
        // the time or reason is never cut (DESAIN S8): too narrow for one line = it moves under the machine
        let mc = HStack(spacing: 5) {
          DevIcon(d: b.dev(c.machine), t: t, dim: b.off(c.machine)).frame(width: 18, height: 12)
          Text(verbatim: b.title(c.machine)).foregroundStyle(t.text2)
        }
        let wt = ((c.reason == "expired" ? Text(Image(systemName: "clock.badge.xmark")) + Text(verbatim: " ") : Text(verbatim: "")) + Text(verbatim: w))
          .foregroundStyle(wc ?? t.text2).fontWeight(wc == nil ? .regular : .medium)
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
        actionRow(c, t)
      }
    }
    .focusable(!ro).focused($focus, equals: c.id)
    .onTapGesture { if let o = c.open, store.demo == nil { openCard(o) } }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: a11y))
    .accessibilityAddTraits(c.open != nil ? .isButton : [])
    .accessibilityHint(c.open != nil ? Text("Open in \(c.harness)") : Text(verbatim: ""))
    .accessibilityAction { if let o = c.open, store.demo == nil { openCard(o) } }
    .accessibilityActions {
      if let m = c.main { Button(m == "answer" ? String(localized: "Answer") : String(localized: "Resume")) { mainAction(c, m) } }
      if let u = c.chatURL { Button(String(localized: "Open in Telegram")) { NSWorkspace.shared.open(u) } }
      if c.acts.contains("close") { Button(String(localized: "Close…")) { closing = c } }
    }
    .transition(.opacity)
  }

  /// D-9/D-13: fourth row only when the card can act; Close moves into a menu when the column is narrow.
  @ViewBuilder private func actionRow(_ c: Board.Card, _ t: T) -> some View {
    if c.main != nil || c.chatURL != nil || c.acts.contains("close") {
      let lead = HStack(spacing: 6) {
        if let m = c.main {
          Button(m == "answer" ? String(localized: "Answer") : String(localized: "Resume")) { mainAction(c, m) }
            .buttonStyle(.bordered).controlSize(.small).foregroundStyle(t.accent).fixedSize()
        }
        if let u = c.chatURL {
          Button { NSWorkspace.shared.open(u) } label: { Label("Telegram", systemImage: "paperplane").font(.system(size: 12)) }
            .buttonStyle(.borderless).foregroundStyle(t.text).fixedSize()
        }
      }
      let close = c.acts.contains("close")
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 6) {
          lead; Spacer(minLength: 8)
          if close { Button("Close") { closing = c }.buttonStyle(.borderless).foregroundStyle(t.text2).fixedSize() }
        }
        HStack(spacing: 6) {
          lead; Spacer(minLength: 0)
          if close {
            Menu { Button("Close…") { closing = c } } label: { Image(systemName: "ellipsis.circle") }
              .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(Text("More"))
          }
        }
      }
      .padding(.top, 4)
      .help(store.demo != nil ? String(localized: "Demo: nothing is sent.") : "")
    }
  }
}

/// D-10 S12: the bot's question, the answer field and Send (⌘Return; Return is a new line).
struct AnswerSheet: View {
  let c: Board.Card, t: T
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var text = ""
  @State private var note: Note?
  @State private var sending = false
  @FocusState private var field: Bool

  var body: some View {
    let n = text.count
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(verbatim: c.agent ?? "").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        Text(verbatim: c.harness).font(.system(size: 13)).foregroundStyle(t.text2)
      }
      Text(verbatim: c.title ?? "").font(.system(size: 15)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true)
      Text("The bot asked").font(.system(size: 12)).foregroundStyle(t.text2).padding(.top, 4)
      if let a = c.ask, !a.isEmpty {
        ScrollView { Text(verbatim: a).font(.system(size: 13)).foregroundStyle(t.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10) }
          .frame(maxHeight: 180).background(RoundedRectangle(cornerRadius: 8).fill(t.raised))
      } else {
        NoteLine(n: Note(text: String(localized: "The bot's question wasn't recorded."), tone: .warn), t: t)
      }
      if let u = c.chatURL { Button("Open in Telegram") { NSWorkspace.shared.open(u) }.buttonStyle(.link).font(.system(size: 13)).foregroundStyle(t.accent) }
      Text("Your answer").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text).padding(.top, 4)
      TextEditor(text: $text).font(.system(size: 14)).frame(minHeight: 110).scrollContentBackground(.hidden).padding(4)
        .background(RoundedRectangle(cornerRadius: 6).fill(t.surface)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(t.text2, lineWidth: 1))
        .focused($field).accessibilityLabel(Text("Your answer"))
      HStack(alignment: .firstTextBaseline) {
        if let note { NoteLine(n: note, t: t) }
        Spacer()
        Text(verbatim: "\(n) / 2000").font(.system(size: 12).monospacedDigit()).foregroundStyle(n > 2000 ? t.fail : n > 1900 ? t.warn : t.text2)
      }
      HStack {
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Send") { send() }.keyboardShortcut(.return, modifiers: .command).buttonStyle(.borderedProminent).disabled(sending || n > 2000)
      }
      .padding(.top, 4)
    }
    .padding(20).frame(width: 560).background(t.canvas)
    .help(store.demo != nil ? String(localized: "Demo: nothing is sent.") : "")
    .onAppear { field = true }
  }

  private func say(_ n: Note) { note = n; announce(n) }
  private func send() {
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return say(Note(text: String(localized: "Write an answer first."), tone: .warn)) }
    if text.count > 2000 { return say(Note(text: String(localized: "\(text.count - 2000) characters over."), tone: .fail)) }
    sending = true; say(Note(text: String(localized: "Sending…"), tone: .ok))
    Task {
      let r = await store.act("answer", c, text: text)
      sending = false
      let n = actionNote(r, "answer", agent: c.agent ?? "")
      // the answer stays in the field unless Hermes took it (R51)
      if r == "ready" || r == "todo" { store.boardNote = n; announce(n); dismiss() } else { say(n) }
    }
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
