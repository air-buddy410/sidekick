import SwiftUI
import AppKit

enum Page: String, CaseIterable, Identifiable {
  case ringkasan, papan, kuota, worker, riwayat, alat, pengaturan   // D-20: Quota, Workers after Board (worker app: Quota after Overview)
  var id: Self { self }
  var title: LocalizedStringResource {
    switch self { case .ringkasan: "Overview"; case .papan: "Board"; case .kuota: "Quota"; case .worker: "Workers"; case .riwayat: "History"; case .alat: "Tools"; case .pengaturan: "Settings" }
  }
}

struct MainWindow: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @State private var page: Page?
  @State private var refreshing = false          // U134: the button has to answer while it works
  @State private var refreshedNote: String?
  init(initial: String) { _page = State(initialValue: Page(rawValue: initial) ?? .ringkasan) }
  /// Worker mode (R15): no Tools page, a worker has nothing to compare against.
  private var pages: [Page] { store.role == "worker" ? Page.allCases.filter { $0 != .alat && $0 != .worker } : Page.allCases }   // D-42d: the worker gets a read-only Board

  var body: some View {
    NavigationSplitView {
      List(pages, selection: $page) { p in
        // native .badge draws 2.99:1 and cannot be tinted, so the count is plain text2 text (review T6 A-5); gone once seen (#19)
        let n = p == .riwayat && page != .riwayat ? store.unseenFailures : p == .papan ? (store.role == "worker" ? 0 : store.decideCount) : p == .kuota ? store.quotaProblems : p == .worker ? store.workerProblems : 0
        HStack {
          Text(p.title).font(.system(size: 14))
          Spacer()
          // hidden on the selected row: text2 on the accent pill is 1.01:1 (review D B-2); VoiceOver keeps the count
          if n > 0 && page != p { Text(n, format: .number).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundStyle(T(scheme).text2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(n == 0 ? Text(p.title) : p == .papan ? Text("\(String(localized: p.title)), \(n) need your decision")
                            : p == .kuota || p == .worker ? Text("\(String(localized: p.title)), \(n) to look at") : Text("\(String(localized: p.title)), \(n) failed"))
      }
      .navigationSplitViewColumnWidth(200)
    } detail: {
      switch page ?? .ringkasan {
      case .ringkasan: Overview()
      case .papan: BoardPage()
      case .kuota: QuotaPage()
      case .worker: WorkersPage()
      case .riwayat: History().onAppear { store.markFailuresSeen() }
      case .alat: ToolsPage()
      case .pengaturan: SettingsPage()
      }
    }
    .navigationTitle(Text((page ?? .ringkasan).title))
    .toolbar {   // U132/U134: satu tombol Segarkan untuk semua halaman; ia menjawab selagi bekerja
      ToolbarItem(placement: .primaryAction) {
        if refreshing {
          ProgressView().controlSize(.small).frame(width: 22)
        } else {
          Button { Task { await refreshNow() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }
            .keyboardShortcut("r")
        }
      }
    }
    .overlay(alignment: .top) {
      if let n = refreshedNote {
        Text(n).font(.system(size: 12, weight: .medium)).foregroundStyle(T(scheme).text)
          .padding(.horizontal, 12).padding(.vertical, 6)
          .background(T(scheme).raised, in: Capsule())
          .overlay(Capsule().strokeBorder(T(scheme).line))
          .padding(.top, 10)
          .accessibilityHidden(true)   // the announcement already says it
          .transition(.opacity)
      }
    }
    .animation(.easeOut(duration: 0.15), value: refreshedNote)
    .frame(minWidth: 1180, minHeight: 560)  // topology rows need about 480 pt next to the host column; height follows content (DBD §5)
    .modifier(HideToolbarTitle())
    .onChange(of: store.openSettings) { page = .pengaturan }   // ⌘, while this window is open
    .sheet(isPresented: Binding(get: { store.showUpdate }, set: { store.showUpdate = $0 })) { UpdateSheet().environment(store) }   // S20
  }

  /// U134: a refresh the owner can see — spinner while it runs, then one quiet "Checked hh:mm" line.
  @MainActor private func refreshNow() async {
    guard !refreshing else { return }
    refreshing = true
    let started = Date()
    await store.refresh(force: true)
    // a refresh that finishes instantly must still look like it happened
    let left = 0.6 - Date().timeIntervalSince(started)
    if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    refreshing = false
    let note = String(localized: "Checked \(hm(store.checkedAt ?? Date()))")
    refreshedNote = note
    AccessibilityNotification.Announcement(note).post()
    try? await Task.sleep(for: .seconds(2.5))
    if !refreshing { refreshedNote = nil }
  }

}

/// The page heading is in the content (DBD §5), so the toolbar does not repeat it; the window title stays for Mission Control.
struct HideToolbarTitle: ViewModifier {
  func body(content: Content) -> some View {
    if #available(macOS 15, *) { content.toolbar(removing: .title) } else { content }
  }
}

struct Panel<C: View>: View {
  let t: T
  @ViewBuilder let content: C
  var body: some View {
    content.background(t.surface).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(t.line, lineWidth: 1))
  }
}

// MARK: S3 Overview
struct Overview: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @FocusState private var focus: Int?
  @State private var releasing: Worker?

  var body: some View {
    let t = T(scheme)
    GeometryReader { geo in
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          headline(t)
          if let s = store.status {
            if !store.lookAt.isEmpty {
              Panel(t: t) {
                VStack(alignment: .leading, spacing: 12) { ForEach(store.lookAt) { LookAtRow(l: $0, t: t) } }
                  .padding(16).frame(maxWidth: .infinity, alignment: .leading)
              }
            }
            if !s.isWorker { Panel(t: t) { Topology(s: s, t: t, width: max(geo.size.width - 48, 900), big: true, focus: $focus, toggle: toggle) } }
            if let w = releasing {  // under the topology, like S2 (review v3 S2-c)
              ReleaseConfirm(w: w, t: t, focus: $focus, cancel: { releasing = nil }, release: { store.setWorker(w, on: false); releasing = nil })
            }
            Panel(t: t) { Services(s: s, t: t, compact: false) }
            Panel(t: t) { JobTable(s: s, t: t) }   // S18: running, then the queue (D-33)
            let logged = s.jobs.filter { $0.kind != "external" && !s.isWorker }   // external jobs have no log (R22)
            if !logged.isEmpty { Panel(t: t) { LiveLog(jobs: logged, t: t) } }
          } else if store.checking {
            HStack { ProgressView().controlSize(.small); Text("Checking…").foregroundStyle(t.text2) }.frame(maxWidth: .infinity, minHeight: 150)
          } else {
            ContentUnavailableView { Label("No status", systemImage: "exclamationmark.triangle") } description: {
              Text("Sidekick could not read `sidekick status --json`. Check that the CLI is installed and the config exists, then refresh.")
            }
          }
        }
        .padding(24)
      }
    }
    .background(t.canvas)
  }

  private func toggle(_ w: Worker, _ on: Bool) { if on { store.setWorker(w, on: true) } else { releasing = w; focus = 200 } }

  @ViewBuilder private func headline(_ t: T) -> some View {
    HStack(spacing: 12) {
      Text("Overview").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
      Spacer()
      if let p = store.top {
        Text(verbatim: p.title + ".").font(.system(size: 14, weight: .medium)).foregroundStyle(t.fail)
        FixButton(p: p)
      } else if !store.lookAt.isEmpty {
        let n = store.lookAt.count
        Label { Text(n == 1 ? String(localized: "1 thing to look at") : String(localized: "\(n) things to look at")) } icon: { Image(systemName: "exclamationmark.triangle") }
          .font(.system(size: 14, weight: .medium)).foregroundStyle(t.warn)
      } else if store.status != nil {
        Text("All normal.").font(.system(size: 14)).foregroundStyle(t.text)
      }
      if let e = store.actionError, store.top == nil { Text(verbatim: e).font(.system(size: 13)).foregroundStyle(t.fail) }
    }
    .frame(minHeight: 32)
  }
}

/// FixLine pattern (brief): warn symbol, sentence, hint in text2.
struct LookAtRow: View {
  let l: Store.LookAt, t: T
  var tint: Color? = nil
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: l.sym).font(.system(size: 13, weight: .medium)).foregroundStyle(tint ?? t.warn).frame(width: 18).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: l.title).font(.system(size: 13, weight: .medium)).foregroundStyle(tint ?? t.warn).fixedSize(horizontal: false, vertical: true)
        if !l.hint.isEmpty { Text(verbatim: l.hint).font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true) }
      }
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
  }
}

struct JobTable: View {
  @Environment(Store.self) private var store
  let s: Status, t: T
  /// "up to 2 per worker" only when every worker has the same limit (CLI v1.3)
  private var perWorker: Int? { let m = Set(s.workers.compactMap(\.maxJobs)); return m.count == 1 && !s.isWorker ? m.first : nil }
  var body: some View {
    VStack(spacing: 0) {
      if !s.isWorker && (!s.queue.isEmpty || perWorker != nil) {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Image(systemName: "circle.dotted").font(.system(size: 12, weight: .medium)).foregroundStyle(t.accent).accessibilityHidden(true)
          Text("Running").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text)
          Text(verbatim: perWorker.map { "\(s.jobs.count) · " + String(localized: "up to \($0) per worker") } ?? "\(s.jobs.count)")
            .font(.system(size: 12)).foregroundStyle(t.text2)
          Spacer()
        }
        .padding(.horizontal, 20).frame(height: 36).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        Hair(t: t)
      }
      if s.jobs.isEmpty {
        HStack { Text("No jobs running.").font(.system(size: 13)).foregroundStyle(t.text); Spacer() }.padding(.horizontal, 20).frame(height: 40)
      } else {
        // same fixed grid as QueueTable (D-33, review D B-1): # 18 · Label 116 · Command 210 · Folder flexible · Worker 110 · 72 · 94
        Table(s.jobs) {
          TableColumn(Text(verbatim: "")) { _ in EmptyView() }.width(18)
          TableColumn("Label") { j in Text(verbatim: j.label ?? "").lineLimit(1) }.width(116)
          TableColumn("Command") { j in Text(verbatim: j.cmd).font(mono(13)).lineLimit(1) }.width(210)
          TableColumn("Folder") { j in Text(verbatim: shortDir(j.dir, root: s.dataRoot)).foregroundStyle(t.text2).lineLimit(1).truncationMode(.middle).help(j.dir) }
            .width(min: 120)   // flexible: takes what is left, so the last column is never cut (review T19)
          TableColumn("Worker") { j in Text(verbatim: store.title(j.machine)).foregroundStyle(j.machine == "host" ? t.warn : t.text2).lineLimit(1) }.width(110)
          TableColumn("Started") { j in Text(verbatim: hm(j.startedAt)).font(mono(13)).foregroundStyle(t.text2) }.width(72)   // "12:47 PM" is 64 pt (B-9)
          TableColumn("Running for") { j in Text(verbatim: fmtDur(Int(store.now.timeIntervalSince(j.startedAt)))).monospacedDigit() }
            .width(94).alignment(.trailing)   // longest is ID "52 mnt 40 dtk", 86 pt; 72 + 94 keeps the old 56 + 110
        }
        .contextMenu(forSelectionType: RunningJob.ID.self) { ids in
          Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting(s.jobs.filter { ids.contains($0.id) }.map { URL(fileURLWithPath: $0.dir) })
          }
        }
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .scrollContentBackground(.hidden)
        .font(.system(size: 13))
        .frame(height: CGFloat(32 + s.jobs.count * 28))
        .scrollDisabled(true)
      }
      if !s.isWorker && (!s.queue.isEmpty || perWorker != nil) { Hair(t: t); QueueTable(queue: s.queue, title: store.title, t: t) }
      Hair(t: t)
      HStack {
        (Text("Send a job: ") + Text("sidekick run <command>").font(mono(13)) + (store.waitMinutes > 0 && !s.isWorker && perWorker != nil ? Text(" · it waits here when every worker is full") : Text(verbatim: "")))
          .font(.system(size: 13)).foregroundStyle(t.text2)
        Spacer()
      }.padding(.horizontal, 20).frame(height: 36)
    }
  }
}

/// S18 queue (D-33): oldest first, read only; the panel grows with the list, the page scrolls.
struct QueueTable: View {
  @Environment(Store.self) private var store
  let queue: [Queued], title: (String?) -> String, t: T
  var limit: Int? = nil, now: Date? = nil   // a worker's copy: the host's queue.waitMinutes, waiting counted to the copy's time
  var body: some View {
    let lim = limit ?? store.waitMinutes
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: "hourglass").font(.system(size: 12, weight: .medium)).foregroundStyle(t.text2).accessibilityHidden(true)
      Text("Waiting for a slot").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text)
      Text(queue.count, format: .number).font(.system(size: 13).monospacedDigit()).foregroundStyle(t.text2)
      // C-6: the limit comes from queue.waitMinutes; 0 = no sentence about a limit
      Text(verbatim: "· " + String(localized: "oldest first") + (lim > 0 ? " · " + String(localized: "not run after \(lim) min") : ""))
        .font(.system(size: 12)).foregroundStyle(t.text2)
      Spacer()
    }
    .padding(.horizontal, 20).frame(height: 36).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    Hair(t: t)
    if queue.isEmpty {
      HStack { Text("No jobs waiting.").font(.system(size: 13)).foregroundStyle(t.text2); Spacer() }.padding(.horizontal, 20).frame(height: 36)
    } else {
      Table(queue) {
        TableColumn("#") { q in Text(q.pos, format: .number).monospacedDigit().foregroundStyle(t.text2) }.width(18).alignment(.trailing)
        TableColumn("Label") { q in Text(verbatim: q.label ?? "").lineLimit(1) }.width(116)
        TableColumn("Command") { q in Text(verbatim: q.cmd).font(mono(13)).lineLimit(1) }.width(210)
        TableColumn("Waiting for") { q in Text(verbatim: q.workers.map(title).joined(separator: ", ")).foregroundStyle(t.text2).lineLimit(1).truncationMode(.middle) }.width(min: 120)
        TableColumn(Text(verbatim: "")) { _ in EmptyView() }.width(110)   // under Worker, so Since lines up with Started (B-1)
        TableColumn("Since") { q in Text(verbatim: hm(q.since)).font(mono(13)).foregroundStyle(t.text2) }.width(72)
        TableColumn("Waiting") { q in Text(verbatim: fmtWait((now ?? store.now).timeIntervalSince(q.since))).monospacedDigit() }.width(94).alignment(.trailing)
      }
      .tableStyle(.inset(alternatesRowBackgrounds: false))
      .scrollContentBackground(.hidden)
      .font(.system(size: 13))
      .frame(height: CGFloat(32 + queue.count * 28))
      .scrollDisabled(true)
    }
  }
}

/// R22: last 5 lines of each running job's log, read every 2 s only while this view is on screen.
struct LiveLog: View {
  @Environment(Store.self) private var store
  let jobs: [RunningJob], t: T
  @State private var lines: [String: [String]] = [:]
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Live log · last 5 lines").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text)
      // 1 job = full width, 2+ = two columns, an odd last block spans the panel
      ForEach(Array(stride(from: 0, to: jobs.count, by: 2)), id: \.self) { i in
        HStack(alignment: .top, spacing: 12) {
          block(jobs[i])
          if i + 1 < jobs.count { block(jobs[i + 1]) }
        }
      }
    }
    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
    // .task ends when the Overview leaves the screen (page switch, window closed), so nothing polls in the background
    .task(id: jobs.map(\.id)) {
      while !Task.isCancelled {
        lines = Dictionary(uniqueKeysWithValues: jobs.map { ($0.id, store.demo != nil ? Demo.log($0.id) : tail(Paths.log($0.id), 5)) })
        try? await Task.sleep(for: .seconds(2))
      }
    }
  }
  func block(_ j: RunningJob) -> some View {
    let l = lines[j.id] ?? []
    return VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        if let lb = j.label { Text(verbatim: lb).font(.system(size: 13, weight: .medium)) } else { Text(verbatim: j.cmd).font(mono(13)) }
        Text(verbatim: " · \(store.title(j.machine))").font(.system(size: 12)).foregroundStyle(t.text2)
        Spacer(minLength: 8)
        Text(verbatim: fmtDur(Int(store.now.timeIntervalSince(j.startedAt)))).font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text2)
      }
      .foregroundStyle(t.text).lineLimit(1)
      VStack(alignment: .leading, spacing: 0) {
        ForEach(0..<5, id: \.self) { k in   // fixed 5 rows, newest at the bottom, empty rows on top
          let x = k - (5 - l.count)
          Text(verbatim: x >= 0 ? l[x] : " ").font(mono(12)).foregroundStyle(x == l.count - 1 ? t.text : t.text2)
            .lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, minHeight: 17, maxHeight: 17, alignment: .leading)
        }
      }
      .padding(10).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 8).fill(t.raised))
      .accessibilityElement(children: .combine)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// MARK: S4 History
struct History: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  enum Filter: Hashable { case all, failed, onHost }
  @State private var filter = Filter.all
  @State private var query = ""
  @State private var sel: JobRecord.ID?

  private func matches(_ r: JobRecord, _ f: Filter) -> Bool {
    switch f { case .all: true; case .failed: r.isProblem; case .onHost: r.outcome == .onHost }
  }
  private var rows: [JobRecord] {
    store.history.filter { matches($0, filter) && (query.isEmpty || $0.cmd.localizedCaseInsensitiveContains(query) || ($0.label ?? "").localizedCaseInsensitiveContains(query) || $0.dir.localizedCaseInsensitiveContains(query)) }
  }
  private func count(_ f: Filter) -> Int { store.history.filter { matches($0, f) }.count }

  var body: some View {
    let t = T(scheme)
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Picker("Filter", selection: $filter) {
          Text("All").tag(Filter.all)
          Text("Failed \(count(.failed))").tag(Filter.failed)
          Text("On host \(count(.onHost))").tag(Filter.onHost)
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
        Spacer()
        Text("Last 200 jobs kept").font(.system(size: 12)).foregroundStyle(t.text2)
      }
      if store.history.isEmpty {
        ContentUnavailableView { Label("No jobs yet", systemImage: "clock") } description: {
          Text("Jobs sent with `sidekick run` appear here when they start.")
        }
      } else {
        Table(rows, selection: $sel) {
          TableColumn("Result") { r in OutcomeLabel(r: r, t: t, selected: r.id == sel) }.width(120)
          TableColumn("Label") { r in (Text(verbatim: r.label ?? "") + Text(verbatim: r.auto ? String(localized: " · auto") : "").font(.system(size: 12)).foregroundColor(t.text2)).lineLimit(1).truncationMode(.tail) }.width(min: 90, ideal: 120)
          TableColumn("Command") { r in Text(verbatim: r.cmd).font(mono(13)).lineLimit(1).truncationMode(.tail) }.width(min: 160, ideal: 220)
          TableColumn("Folder") { r in Text(verbatim: shortDir(r.dir, root: store.status?.dataRoot)).rowTint(t.text2, selected: r.id == sel, t).lineLimit(1).truncationMode(.middle) }
            .width(min: 80)   // flexible, so Waited (v1.3) never falls off the right edge
          TableColumn("Started") { r in Text(r.start, format: .dateTime.day().month(.abbreviated).hour().minute()).monospacedDigit().rowTint(t.text2, selected: r.id == sel, t) }.width(min: 90, ideal: 110)   // 124 pushed Waited off the right edge at 1220 (review D B-10)
          TableColumn("Duration") { r in Text(verbatim: r.outcome == .expired ? "–" : r.durationMs.map { fmtDur($0 / 1000) } ?? "…").monospacedDigit() }
            .width(min: 80, ideal: 96).alignment(.trailing)
          // D-35: time in the queue, kept apart from the run time (BSD 9.6 waitMs)
          TableColumn("Waited") { r in Text(verbatim: r.waitMs.map(fmtWaited) ?? "–").monospacedDigit().rowTint(t.text2, selected: r.id == sel, t) }
            .width(min: 64, ideal: 80).alignment(.trailing)
        }
        .font(.system(size: 13))
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .frame(height: CGFloat(30 + min(max(rows.count, 1), 10) * 28))  // follows the rows, scrolls past 10 (review v3 S4-b)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(t.line))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay { if rows.isEmpty { Text("No jobs match this filter.").font(.system(size: 13)).foregroundStyle(t.text2) } }
        if let r = store.history.first(where: { $0.id == sel }) { Detail(r: r, t: t) }
      }
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)   // top-pinned, canvas fills the column (review D B-7)
    .background(t.canvas)
    .searchable(text: $query, placement: .toolbar, prompt: Text("Search label, command or folder"))
    .toolbar { if #available(macOS 26, *) { ToolbarSpacer(.flexible) } }  // search field to the trailing edge (HIG, review v3 S4-b)
    .onAppear(perform: pickDefault)
    .onChange(of: store.history.count) { pickDefault() }  // the window can open before the first read of jobs.jsonl
  }
  private func pickDefault() {
    if sel == nil { sel = store.history.first(where: \.isProblem)?.id ?? store.history.first?.id }
  }
}

/// Result cell: empty for a plain success (DBD §5 S4); otherwise icon + word, never colour alone.
struct OutcomeLabel: View {
  let r: JobRecord, t: T
  var big = false
  var selected = false
  var body: some View {
    if let (sym, word, col) = spec {
      HStack(spacing: 6) {
        Image(systemName: sym).font(.system(size: big ? 14 : 12, weight: .semibold)).accessibilityHidden(true)
        Text(verbatim: word).font(.system(size: big ? 15 : 13, weight: big ? .semibold : .medium))
      }
      .rowTint(col, selected: selected, t).lineLimit(1)
    }
  }
  var spec: (String, String, Color)? {
    switch r.outcome {
    case .ok: big ? ("checkmark.circle.fill", String(localized: "Finished"), t.text) : nil
    case .running: ("circle.dotted", String(localized: "Running"), t.text)
    case .onHost: ("arrow.uturn.backward", String(localized: "On host"), t.warn)
    case .failed: ("xmark.octagon.fill", String(localized: "Exit \(r.exit ?? 1)"), t.fail)
    case .interrupted: ("bolt.horizontal.circle", String(localized: "Interrupted"), t.fail)
    case .pullFailed: ("arrow.down.circle", String(localized: "Results not pulled"), t.fail)
    case .rejected: ("nosign", String(localized: "Rejected"), t.fail)
    case .expired: ("clock.badge.xmark", String(localized: "Expired"), t.warn)   // never ran, so warn, not fail (K24)
    }
  }
}

struct Detail: View {
  @Environment(Store.self) private var store
  let r: JobRecord, t: T
  private var exists: Bool { store.demo == nil && FileManager.default.fileExists(atPath: Paths.log(r.id).path) }
  private var lines: [String] {
    if store.demo != nil { return r.isProblem && r.outcome != .rejected && r.outcome != .expired ? Demo.log.components(separatedBy: "\n") : [] }
    guard let text = try? String(contentsOf: Paths.log(r.id), encoding: .utf8) else { return [] }
    return Array(text.split(separator: "\n").suffix(4).map(String.init))
  }
  private var head: String {
    let what: String = switch r.outcome {
    case .ok: String(localized: "Finished")
    case .onHost: String(localized: "Finished on host")
    case .running: String(localized: "Running")
    case .failed: String(localized: "Failed · exit \(r.exit ?? 1)")
    case .interrupted: String(localized: "Interrupted")
    case .pullFailed: String(localized: "Results not pulled")
    case .rejected: String(localized: "Rejected · folder outside the data root")
    case .expired: String(localized: "Expired · not run")
    }
    if r.outcome == .expired {
      let w = (r.workers ?? []).map(store.title).formatted(.list(type: .or))
      return "\(what) · " + String(localized: "waited \(fmtWaited(r.waitMs)) for \(w)")
    }
    guard let ms = r.durationMs, r.outcome != .rejected else { return what }
    return "\(what) · \(fmtDur(ms / 1000))"
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        if let s = OutcomeLabel(r: r, t: t, big: true).spec {
          Image(systemName: s.0).font(.system(size: 14, weight: .semibold)).foregroundStyle(s.2).accessibilityHidden(true)
        }
        Text(verbatim: head).font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        Text(verbatim: ([r.label].compactMap { $0 } + (r.outcome == .expired ? [] : [store.title(r.machine)])).map { "· " + $0 }.joined(separator: " ")).font(.system(size: 13)).foregroundStyle(t.text2)
        Spacer()
        Button("Copy command") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(r.cmd, forType: .string) }
        if exists { Button("Open full log") { NSWorkspace.shared.open(Paths.log(r.id)) } }  // review #18: hidden when there is no log
      }
      if lines.isEmpty {
        Text(r.outcome == .rejected || r.outcome == .expired ? "Nothing ran, so there is no log." : "No log was saved for this job.").font(.system(size: 13)).foregroundStyle(t.text2)
        if r.outcome == .expired { Text("Run it again, or raise the wait limit or jobs at once in Settings.").font(.system(size: 13)).foregroundStyle(t.text2) }
      } else {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(Array(lines.enumerated()), id: \.offset) { i, s in
            Text(verbatim: s).font(mono(12)).foregroundStyle(i == lines.count - 1 && r.isProblem ? t.fail : t.text).lineLimit(1)
          }
        }
        .textSelection(.enabled)
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(t.raised))
      }
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 10).fill(t.surface))
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.line, lineWidth: 1))
  }
}

/// Table cell text colour: white on the accent selection, `text` on the grey (unfocused) selection, where
/// text2/fail/warn drop to 3.6–4.5:1 (review v3 S4-a); the icon + word still carry the status.
struct RowTint: ViewModifier {
  let color: Color, selected: Bool, t: T
  @Environment(\.backgroundProminence) private var prominence
  func body(content: Content) -> some View { content.foregroundStyle(prominence == .increased ? Color.white : selected ? t.text : color) }
}
extension View { func rowTint(_ c: Color, selected: Bool, _ t: T) -> some View { modifier(RowTint(color: c, selected: selected, t: t)) } }
