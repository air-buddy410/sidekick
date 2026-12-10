import SwiftUI
import AppKit

extension Notification.Name { static let sidekickReopen = Notification.Name("sidekick.reopen") }

/// U131 (owner, 10-12): Sidekick now has a Dock tile, so a click has to reach the board instead of doing nothing.
final class AppDelegate: NSObject, NSApplicationDelegate {
  /// U131: the bundle stays an agent (Info.plist LSUIElement) so launching never pops a window by itself; the Dock
  /// tile is asked for at runtime, which menu bar and Dock then both show.
  func applicationDidFinishLaunching(_ note: Notification) {
    NSApp.setActivationPolicy(.regular)
  }
  func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag { NotificationCenter.default.post(name: .sidekickReopen, object: nil) }
    return true
  }
}

@main
struct SidekickApp: App {
  @State private var store = Store()
  @Environment(\.openWindow) private var openWindow
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

  init() {
    if CommandLine.arguments.contains("--selftest") { SelfCheck.run(); exit(0) }
    // review/screenshots: `-appearance light|dark` forces the app's appearance without changing the system
    if let a = UserDefaults.standard.string(forKey: "appearance") { NSApplication.shared.appearance = NSAppearance(named: a == "dark" ? .darkAqua : .aqua) }
    // tools/keytest.sh: demo mode logs every key that reaches the app, so a lost key reads MISS, not "app wrong" (review v3b C)
    if UserDefaults.standard.string(forKey: "demo") != nil {
      NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
        FileHandle.standardError.write(Data("key \(e.keyCode) active=\(NSApp.isActive)\n".utf8)); return e
      }
    }
  }

  var body: some Scene {
    MenuBarExtra {
      MenuPanel().environment(store)
    } label: {
      HStack(spacing: 2) {
        Image(nsImage: menuBarImage(glyph.0, count: glyph.1, dim: store.checking, problem: store.top != nil, label: a11y))
        if store.jobCount > 0 { Text(store.jobCount, format: .number).monospacedDigit() }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: a11y))
      .onReceive(NotificationCenter.default.publisher(for: .sidekickReopen)) { _ in
        // U131: a Dock click on a running app with no window must land somewhere: the board, like the menu does.
        if !NSApp.windows.contains(where: { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }) { openWindow(id: "main", value: "ringkasan") }
        NSApp.activate(ignoringOtherApps: true)
      }
      .task {
        // review/screenshots: `-open ringkasan|riwayat|alat|pengaturan|setup|about` opens that window at launch
        let p = UserDefaults.standard.string(forKey: "open")
        if p == "setup" || (p == nil && store.demo == nil && !store.hasConfig) { openSetup() }  // AFD §4: no config = S7 at once
        else if p == "about" { showAbout() }
        else if let p, p != "menu", p != "update", p != "phone" { openWindow(id: "main", value: p); NSApp.activate() }
        // review without Screen Recording: `-demo <scene> -snapshot <file.png>` draws the window (or S2 with -open menu) itself, then quits
        if store.demo != nil, let f = UserDefaults.standard.string(forKey: "snapshot") {
          try? await Task.sleep(for: .seconds(3))
          // -snapHeight <pt>: taller window, so a scrolling page (Settings, Workers) fits one image
          // (a borderless window is not clamped to the screen like the titled one)
          let sh = UserDefaults.standard.double(forKey: "snapHeight"), sw = UserDefaults.standard.double(forKey: "snapWidth")   // -snapWidth 1180 = minimum window
          if sh > 0, let p {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: sw > 0 ? sw : 1220, height: sh), styleMask: [.borderless], backing: .buffered, defer: false)
            w.contentView = NSHostingView(rootView: MainWindow(initial: p).environment(store)); w.orderBack(nil)
            try? await Task.sleep(for: .seconds(2.5))
            snapshot(view: w.contentView!, to: f); NSApp.terminate(nil)
          }
          if p == "update" {   // S20 review shot: the sheet's own view, like the menu
            let h = NSHostingView(rootView: UpdateSheet().environment(store)); h.frame.size = h.fittingSize; snapshot(view: h, to: f); NSApp.terminate(nil)
          }
          if p == "phone" {   // D-45 review shot: the sheet's own view; -demoPhone ready|off|down|notailscale, -demoLogin false
            var c = Config(); c.web = .init(port: 8765, login: UserDefaults.standard.string(forKey: "demoLogin") != "false")
            let h = NSHostingView(rootView: PhoneSheet(draft: c).environment(store))
            // .task only runs once the view is in a window
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
            w.contentView = h; w.orderBack(nil)
            try? await Task.sleep(for: .seconds(1.5)); h.frame.size = h.fittingSize; snapshot(view: h, to: f); NSApp.terminate(nil)
          }
          if p == "about", let v = NSApp.windows.first(where: { $0.isVisible && $0 is NSPanel })?.contentView?.superview { snapshot(view: v, to: f) }
          else { snapshot(menu: p == "menu", to: f) }
          NSApp.terminate(nil)
        }
      }
      .onChange(of: store.setupRequested) { openSetup() }
    }
    .menuBarExtraStyle(.window)

    WindowGroup(id: "main", for: String.self) { $page in
      MainWindow(initial: page ?? "ringkasan").environment(store)
    }
    .defaultSize(width: 1220, height: windowHeight)
    .windowResizability(.contentMinSize)
    .commands {
      CommandGroup(replacing: .appInfo) {
        Button("About Sidekick") { showAbout() }
        Button("Check for Updates…") {
          if !NSApp.windows.contains(where: { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }) { openWindow(id: "main", value: "ringkasan") }
          NSApp.activate(); store.showUpdate = true; Task { await store.loadUpdate(check: true) }
        }
      }
      CommandGroup(replacing: .appSettings) {
        Button("Settings…") {   // an open main window switches page; a new value would open a second window
          if NSApp.windows.contains(where: { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }) { store.openSettings += 1 }
          else { openWindow(id: "main", value: "pengaturan") }
          NSApp.activate()
        }.keyboardShortcut(",")
      }
    }

    Window(Text("Set up Sidekick"), id: "setup") {
      SetupView(step: UserDefaults.standard.string(forKey: "setupStep")).environment(store)
    }
    .windowResizability(.contentSize)
  }
  private func openSetup() { openWindow(id: "setup"); NSApp.activate() }

  /// The app's own pixels (cacheDisplay), so no Screen Recording permission is needed; window frame included.
  private func snapshot(menu: Bool, to path: String) {
    if menu {
      let h = NSHostingView(rootView: MenuPanel().environment(store)); h.frame.size = h.fittingSize; snapshot(view: h, to: path)
    } else if let w = NSApp.windows.first(where: { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }), let f = w.contentView?.superview {
      snapshot(view: f, to: path)
    }
  }
  private func snapshot(view v: NSView, to path: String) {
    v.layoutSubtreeIfNeeded()
    guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
    v.cacheDisplay(in: v.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
  }

  /// DBD §5: height follows content. S3 = header + topology + services + jobs + toolbar; never under 600 so S4
  /// (10 rows + detail) still fits (review v3 S3-c). Read when the window is created; the user can still resize.
  private var windowHeight: CGFloat {
    let n = CGFloat(max(1, store.workers.count)), jobs = CGFloat(store.jobCount)
    let topo = max(196, 92 * n) + 40, table = jobs == 0 ? 40 : 32 + 28 * jobs
    let logs = jobs == 0 || store.status?.isWorker == true ? 0 : 16 + 56 + (jobs / 2).rounded(.up) * 151   // R22 panel: title + rows of 5-line boxes
    let fit = (NSScreen.main?.visibleFrame.height ?? 900) - 28   // the page scrolls; a window past the screen gets squeezed by AppKit
    return min(fit, max(600, 52 + 48 + 32 + 3 * 16 + topo + 81 + table + 37 + 8 + logs))
  }

  private var glyph: (GLink, Int) { menuBarState(store.workers) }
  private var a11y: String {
    let s = store.checking ? String(localized: "checking") : store.top?.title ?? String(localized: "all normal")
    return String(localized: "Sidekick, \(s), \(store.jobCount) jobs")
  }
}

func linkName(_ l: Link) -> String {
  switch l { case .cable: "Thunderbolt"; case .lan: "LAN"; case .wifi: "Wi-Fi"; case .vpn: "VPN" }
}
/// Second line of a worker row: path · latency, or why it is not connected, always with a time (DBD §3).
@MainActor func workerSub(_ w: Worker, _ store: Store, _ s: Status) -> String {
  switch w.up {
  case .off: return w.since.map { String(localized: "Off since \(hm($0))") } ?? String(localized: "Off")
  case .down:
    let t = w.since.map(hm) ?? "?"
    if w.locked { return String(localized: "Locked · waiting for password") }
    return w.link == nil ? String(localized: "Lost \(t)") : String(localized: "\(linkName(store.link(w))) · lost \(t)")
  case .up:
    let l = linkName(store.link(w))
    if s.usedElsewhere(w) { return String(localized: "\(l) · in use by another process") }
    guard let ms = w.latencyMs else { return l }
    return "\(l) · \(ms.formatted(.number.precision(.fractionLength(ms < 10 ? 1 : 0)))) ms"
  }
}

// MARK: S2 menu panel
struct MenuPanel: View {
  @Environment(Store.self) private var store
  @Environment(\.openWindow) private var openWindow
  @Environment(\.colorScheme) private var scheme
  @Environment(\.locale) private var locale
  @FocusState private var focus: Int?
  @State private var releasing: Worker?

  /// Keyboard order: problem button, one row per worker, then the four menu items (review #8).
  /// While the release confirm is open, Cancel (201) and Release (200) join the arrow order in screen order (review v3 S2-b).
  private var entries: [Int] {
    (store.top != nil ? [0] : []) + (store.status?.isWorker == true ? [] : store.workers.indices.map { 10 + $0 }) + (releasing != nil ? [201, 200] : []) + [100, 101, 104, 103, 102]
  }
  private var width: CGFloat { locale.language.languageCode == .indonesian ? 360 : 340 }

  var body: some View {
    let t = T(scheme)
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline) {
        Text(verbatim: "Sidekick").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
        Spacer()
        Text(store.checking ? String(localized: "Checking…") : String(localized: "Checked \(hm(store.checkedAt ?? store.now))"))
          .font(.system(size: 12)).foregroundStyle(t.text2)
      }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)

      if let p = store.top {
        ProblemBlock(p: p, t: t, focused: focus == 0).focusable().focused($focus, equals: 0).padding(.horizontal, 8).padding(.bottom, 2)
      } else if let e = store.actionError {
        Text(e).font(.system(size: 13)).foregroundStyle(t.fail).padding(.horizontal, 16).padding(.bottom, 4)
      }

      if let s = store.status, s.isWorker {   // S10: what the host runs here, read from running.json (R23)
        Text("This Mac is a worker").font(.system(size: 13)).foregroundStyle(t.text2).padding(.horizontal, 16).padding(.bottom, 8)
        Hair(t: t)
        MenuJobs(s: s, t: t)
        if s.host?.ssd != nil { Hair(t: t); Services(s: s, t: t, compact: true).padding(.vertical, 4) }   // null = no share.url on this worker
      } else if let s = store.status {
        Topology(s: s, t: t, width: width, big: false, focus: $focus, toggle: toggle)
        if let w = releasing {  // right under the strip, next to the switch that opened it (review v3 S2-c)
          ReleaseConfirm(w: w, t: t, focus: $focus, cancel: cancelRelease, release: { release(w) })
            .padding(.horizontal, 8).padding(.bottom, 6)
        }
        Hair(t: t)
        Services(s: s, t: t, compact: true).padding(.vertical, 4)
        Hair(t: t)
        MenuJobs(s: s, t: t)
      } else if store.checking {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking…").foregroundStyle(t.text2) }
          .font(.system(size: 14)).padding(.horizontal, 16).frame(height: 44)
      }

      Hair(t: t)
      VStack(spacing: 0) {
        MenuRow(title: Text("Open Sidekick"), key: "⌘O", t: t, focused: focus == 100) { open() }.focusable().focused($focus, equals: 100)
          .keyboardShortcut("o")
        MenuRow(title: Text("Refresh"), key: "⌘R", t: t, focused: focus == 101) { Task { await store.refresh() } }.focusable().focused($focus, equals: 101)
          .keyboardShortcut("r")
        // v1.3.3 R93: Sidekick's own update (not the worker card's "Check macOS updates"); a newer version shows its number
        MenuRow(title: Text("Check for Updates…"), key: store.update?.newer == true ? String(localized: "\(store.update?.latest ?? "") available") : "", t: t, focused: focus == 104) { checkUpdates() }
          .focusable().focused($focus, equals: 104)
          .accessibilityLabel(store.update?.newer == true ? Text("Check for Updates, Sidekick \(store.update?.latest ?? "") available") : Text("Check for Updates…"))
        MenuRow(title: Text("About Sidekick"), key: "", t: t, focused: focus == 103) { showAbout() }.focusable().focused($focus, equals: 103)
        MenuRow(title: Text("Quit"), key: "⌘Q", t: t, focused: focus == 102) { NSApp.terminate(nil) }.focusable().focused($focus, equals: 102)
          .keyboardShortcut("q")
      }.padding(.vertical, 6)
    }
    .frame(width: width)
    .background(t.surface)
    .focusable().focused($focus, equals: -1)   // panel itself holds focus when it opens, so arrows work at once
    .onAppear { focus = -1 }
    .focusEffectDisabled()
    .onKeyPress(.downArrow) { move(1); return .handled }
    .onKeyPress(.upArrow) { move(-1); return .handled }
    .onKeyPress(.return) { activate(); return .handled }
    .onKeyPress(.escape) { if releasing != nil { cancelRelease(); return .handled }; return .ignored }
  }

  private func move(_ d: Int) {
    let e = entries
    guard let f = focus, let i = e.firstIndex(of: f) else { focus = d > 0 ? e.first : e.last; return }
    focus = e[(i + d + e.count) % e.count]
  }
  private func activate() {
    // confirm open: Return = Release (defaultAction) unless Cancel has focus; a menu item with focus still runs itself
    if let w = releasing, !(100...103).contains(focus ?? -1) { if focus == 201 { cancelRelease() } else { release(w) }; return }
    switch focus {
    case 0: if let p = store.top { store.run(p) }
    case let .some(f) where f >= 10 && f < 100: let w = store.workers[f - 10]; toggle(w, !w.wanted)
    case 100: open()
    case 101: Task { await store.refresh() }
    case 102: NSApp.terminate(nil)
    case 103: showAbout()
    case 104: checkUpdates()
    default: break
    }
  }
  private func toggle(_ w: Worker, _ on: Bool) { if on { store.setWorker(w, on: true) } else { releasing = w; focus = 200 } }
  private func row(_ w: Worker) -> Int? { store.workers.firstIndex { $0.name == w.name }.map { 10 + $0 } }
  private func release(_ w: Worker) { store.setWorker(w, on: false); releasing = nil; focus = row(w) }
  private func cancelRelease() { let w = releasing; releasing = nil; focus = w.flatMap(row) }
  private func open() { openWindow(id: "main", value: "ringkasan"); NSApp.activate() }
  /// A45: S20 over the main window, then one check (always a request: no --auto)
  private func checkUpdates() { openWindow(id: "main", value: "ringkasan"); NSApp.activate(); store.showUpdate = true; Task { await store.loadUpdate(check: true) } }
}

struct Hair: View { let t: T; var body: some View { Rectangle().fill(t.line).frame(height: 1).padding(.horizontal, 12) } }

/// Top problem with its single fix (DBD §5 S2). The button keeps label and width while the CLI runs (review #7).
struct ProblemBlock: View {
  @Environment(Store.self) private var store
  let p: Problem, t: T
  var focused = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label { Text(verbatim: p.title) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
        .font(.system(size: 14, weight: .semibold)).foregroundStyle(t.fail)
      Text(verbatim: p.body).font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true)
      if let e = store.actionError { Text(verbatim: e).font(.system(size: 12)).foregroundStyle(t.fail).fixedSize(horizontal: false, vertical: true) }
      FixButton(p: p).overlay(RoundedRectangle(cornerRadius: 7).stroke(focused ? t.accent : .clear, lineWidth: 2).padding(-2))
    }
    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(t.failBg))
    .accessibilityElement(children: .contain)
  }
}
struct FixButton: View {
  @Environment(Store.self) private var store
  let p: Problem
  var body: some View {
    let busy = p.args.map(store.isPending) ?? false
    Button { store.run(p) } label: {
      ZStack {
        Text(verbatim: p.button).opacity(busy ? 0 : 1)
        if busy { ProgressView().controlSize(.small) }
      }
    }
    .buttonStyle(.borderedProminent).disabled(busy)
    .accessibilityLabel(Text(verbatim: p.button))
  }
}

struct ReleaseConfirm: View {
  let w: Worker, t: T
  var focus: FocusState<Int?>.Binding
  let cancel: () -> Void, release: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Release \(w.title)?").font(.system(size: 14, weight: .semibold)).foregroundStyle(t.text)
      Text("Jobs already running on \(w.title) keep running until they finish. New jobs go to the host or another worker.")
        .font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true)
      HStack {
        Spacer()
        Button("Cancel", action: cancel).keyboardShortcut(.cancelAction).focusable().focused(focus, equals: 201).overlay(ring(201))
        // Return = Release, except when the user moved focus to Cancel (then Return = Cancel)
        Button("Release", action: release).buttonStyle(.borderedProminent).keyboardShortcut(focus.wrappedValue == 201 ? nil : .defaultAction)
          .focusable().focused(focus, equals: 200).overlay(ring(200))
      }
    }
    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(t.canvas))
    .onAppear { focus.wrappedValue = 200 }  // focus moves to Release, so Return releases (review v3 S2-b)
    .onExitCommand(perform: cancel)         // Esc = Cancel while a confirm button holds focus
    .onKeyPress(.return) { (focus.wrappedValue == 201 ? cancel : release)(); return .handled }
    .onKeyPress(.tab) { focus.wrappedValue = focus.wrappedValue == 201 ? 200 : 201; return .handled }  // Tab stays inside the confirm
  }
  func ring(_ id: Int) -> some View { RoundedRectangle(cornerRadius: 7).stroke(focus.wrappedValue == id ? t.accent : .clear, lineWidth: 2).padding(-3) }
}

/// Host left, workers right, one cable per worker; the switch on each row releases or takes back that worker.
struct Topology: View {
  @Environment(Store.self) private var store
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let s: Status, t: T, width: CGFloat, big: Bool
  var focus: FocusState<Int?>.Binding
  let toggle: (Worker, Bool) -> Void

  var n: Int { max(1, s.workers.count) }
  /// S2 v1.3: a job line ("2 of 2 jobs · full · 3 waiting") can take two lines in the 340 pt menu
  var rowH: CGFloat { big ? 92 : s.workers.contains { $0.maxJobs != nil && (($0.running ?? 0) > 0 || ($0.waiting ?? 0) > 0) } ? 62 : 50 }
  var H: CGFloat { big ? max(196, rowH * CGFloat(n)) + 40 : max(92, rowH * CGFloat(n)) + 8 }
  var hostR: CGRect { big ? CGRect(x: 24, y: H / 2 - 104, width: 150, height: 92) : CGRect(x: 16, y: H / 2 - 30, width: 54, height: 32) }
  func wR(_ i: Int) -> CGRect {
    let top = (H - rowH * CGFloat(n)) / 2
    let (x, w, h): (CGFloat, CGFloat, CGFloat) = big ? (330, 78, 48) : (104, 38, 24)
    return CGRect(x: x, y: top + rowH * (CGFloat(i) + 0.5) - h / 2, width: w, height: h)
  }
  /// Changes when any line changes style or colour; drives the 200 ms crossfade (DBD §3).
  var key: String { s.workers.map { "\($0.name)\($0.up)\(store.link($0))" }.joined() }

  var body: some View {
    ZStack(alignment: .topLeading) {
      Canvas { g, _ in
        drawDev(&g, .mini, hostR, t, lit: true, dim: false, lw: big ? 2 : 1.5)
        for (i, w) in s.workers.enumerated() {
          let r = wR(i), d = Dev(w.kind)
          drawLink(&g, outAnchor(hostR, i, n), inAnchor(d, r), store.link(w), w.up, t, lw: big ? 3.5 : 2.5, locked: w.locked)
          drawDev(&g, d, r, t, lit: w.up == .up, dim: w.up != .up, lw: big ? 2 : 1.5)
        }
        if big { for i in 1..<n { g.fill(Path(CGRect(x: 426, y: wR(i).midY - rowH / 2, width: width - 450, height: 1)), with: .color(t.line)) } }
      }
      .frame(width: width, height: H)
      .id(key).transition(.opacity)
      .accessibilityHidden(true)

      hostLabel.offset(x: big ? 24 : 16, y: hostR.maxY + (big ? 10 : 6))

      ForEach(Array(s.workers.enumerated()), id: \.element.id) { i, w in
        let r = wR(i)
        WorkerRow(w: w, s: s, t: t, big: big, focused: focus.wrappedValue == 10 + i, toggle: toggle)
          .focusable(!big).focused(focus, equals: 10 + i)
          .frame(width: width - (big ? 24 : 12) - (r.maxX + (big ? 18 : 8)), height: rowH, alignment: .leading)
          .offset(x: r.maxX + (big ? 18 : 8), y: r.midY - rowH / 2)
      }
    }
    .frame(width: width, height: H, alignment: .topLeading)
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: key)
  }

  @ViewBuilder var hostLabel: some View {
    if big {
      VStack(alignment: .leading, spacing: 12) {
        (Text(verbatim: store.hostTitle).foregroundColor(t.text) + Text(" · Host").foregroundColor(t.text2)).font(.system(size: 15, weight: .semibold))
        // under the host box, left of where the cables start, so the numbers never cross a cable
        HStack(alignment: .top, spacing: 16) { Stats(m: s.host, t: t, size: 18) }
      }
    } else {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: store.hostTitle).font(.system(size: 13, weight: .medium)).foregroundStyle(t.text)
        Text("Host").font(.system(size: 12)).foregroundStyle(t.text2)
      }
    }
  }
}

struct WorkerRow: View {
  @Environment(Store.self) private var store
  let w: Worker, s: Status, t: T, big: Bool
  var focused = false
  let toggle: (Worker, Bool) -> Void
  var body: some View {
    let on = w.up == .up, busy = store.isPending(["switch", w.name, w.wanted ? "off" : "on"])
    HStack(alignment: .center, spacing: big ? 0 : 4) {
      VStack(alignment: .leading, spacing: big ? 3 : 2) {
        Text(verbatim: w.title).font(.system(size: big ? 15 : 14, weight: big ? .semibold : .medium)).foregroundStyle(on ? t.text : t.text2)
        // S2 (D-34): the menu row's second line is the job count once a worker holds or awaits jobs
        let sub = !big && compactJobs ? jobsLine : w.locked && !big ? String(localized: "Waiting for password") : workerSub(w, store, s)
        HStack(spacing: 4) {
          if w.locked { Image(systemName: "lock").font(.system(size: big ? 11 : 10, weight: .medium)).accessibilityHidden(true) }
          // B-6 (review D): too long for one line → break at the last separator and drop its "·", like the web at 390 pt
          let two = !big && compactJobs
          ViewThatFits(in: .horizontal) {
            Text(verbatim: sub).lineLimit(1)
            if two { Text(verbatim: wrapAtLastDot(sub)).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
          }
          .font(w.locked ? .system(size: 12, weight: .medium) : .system(size: 12).monospacedDigit())
        }
        .foregroundStyle(w.locked ? t.warn : w.up == .down ? t.fail : !big && compactJobs && w.full ? t.text : t.text2)
        .truncationMode(.tail)
        if big { Text(verbatim: jobsLine).font(.system(size: 12, weight: w.full ? .medium : .regular)).foregroundStyle(w.full ? t.text : t.text2) }
      }
      .frame(minWidth: big ? 150 : nil, maxWidth: big ? 230 : nil, alignment: .leading).layoutPriority(1)
      if big {
        Spacer(minLength: 12)
        HStack(alignment: .top, spacing: 16) { Stats(m: on ? Metrics(cpuPct: w.cpuPct, memFreeBytes: w.memFreeBytes, diskFreeBytes: w.diskFreeBytes) : nil, t: t, size: 18) }
      }
      Spacer(minLength: big ? 16 : 0)
      ZStack {
        Toggle(isOn: Binding(get: { w.wanted }, set: { toggle(w, $0) })) { Text(verbatim: w.title) }
          .toggleStyle(Switch(t: t, big: big)).labelsHidden().disabled(busy).opacity(busy ? 0 : 1)
        if busy { ProgressView().controlSize(.small) }
      }
    }
    .background(RoundedRectangle(cornerRadius: 6).stroke(focused ? t.accent : .clear, lineWidth: 2).padding(.horizontal, -6).padding(.vertical, big ? 10 : 1))
    .accessibilityElement(children: .combine)
    // the row is one switch for VoiceOver: name + state first ("MacBook Air, worker active", T6), path and numbers as value
    .accessibilityLabel(Text(w.wanted ? "\(w.title), worker active" : "\(w.title), worker released"))
    .accessibilityValue(Text(verbatim: [workerSub(w, store, s), big ? jobsLine : ""].filter { !$0.isEmpty }.joined(separator: ", ")))
  }
  private var compactJobs: Bool { w.up == .up && w.maxJobs != nil && ((w.running ?? 0) > 0 || (w.waiting ?? 0) > 0) }
  /// D-34: "2 of 2 jobs · full · 3 waiting"; full is said in words, not only by weight.
  var jobsLine: String {
    if w.locked { return String(localized: "Not taking jobs") }
    guard w.up == .up else { return "" }
    if let m = w.maxJobs {
      let k = w.running ?? s.jobs(on: w.name).count
      if k == 0 && (w.waiting ?? 0) == 0 { return String(localized: "No jobs") }
      var out = String(localized: "\(k) of \(m) jobs")
      if k >= m { out += " · " + String(localized: "full") }
      if let q = w.waiting, q > 0 { out += " · " + String(localized: "\(q) waiting") }
      return out
    }
    if s.usedElsewhere(w) { return String(localized: "Locked by another process") }
    let k = s.jobs(on: w.name).count
    return k == 0 ? String(localized: "No jobs") : String(localized: "\(k) jobs running")
  }
}

/// "2 of 2 jobs · full · 3 waiting" → "2 of 2 jobs · full\n3 waiting": the break replaces the last " · " (review D B-6).
func wrapAtLastDot(_ s: String) -> String {
  guard let r = s.range(of: " · ", options: .backwards) else { return s }
  return s.replacingCharacters(in: r, with: "\n")
}

/// CPU / RAM free / disk free as raw numbers from the CLI, formatted per locale; "–" when the node is not reachable.
struct Stats: View {
  let m: Metrics?, t: T, size: CGFloat
  var body: some View {
    stat(m?.cpuPct.map { ($0.formatted(.number.precision(.fractionLength(0))), "%") }, "CPU").frame(width: size > 18 ? nil : 52, alignment: .leading)
    stat(bytesParts(m?.memFreeBytes), String(localized: "RAM free")).frame(width: size > 18 ? nil : 76, alignment: .leading)
    stat(bytesParts(m?.diskFreeBytes), String(localized: "Disk free")).frame(width: size > 18 ? nil : 84, alignment: .leading)
  }
  /// Number semibold, unit 13 pt text2, label under it; one system for host and workers (review v3 S3-a).
  func stat(_ vu: (String, String)?, _ label: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      (Text(verbatim: vu?.0 ?? "–").font(.system(size: size, weight: .semibold).monospacedDigit()).foregroundColor(vu == nil ? t.text2 : t.text)
        + Text(verbatim: vu.map { $0.1 == "%" ? "%" : " " + $0.1 } ?? "").font(.system(size: 13, weight: .medium)).foregroundColor(t.text2))
        .lineLimit(1).minimumScaleFactor(0.8)
      Text(verbatim: label).font(.system(size: 12)).foregroundStyle(t.text2)
    }.accessibilityElement(children: .combine)
  }
}

/// Shared SSD and model proxy rows, shared by S2 (compact) and S3.
struct Services: View {
  @Environment(Store.self) private var store
  let s: Status, t: T, compact: Bool
  var lost: [Worker] { s.workers.filter { $0.up == .up && $0.ssd == false && $0.path != "vpn" } }
  /// K32 U108: no mount on the vpn path is not a problem; said in text2 only when no cable/LAN worker lost it.
  var unmounted: [Worker] { s.workers.filter { $0.up == .up && $0.ssd == false && $0.path == "vpn" } }
  var port: String? { s.host?.ports?.keys.sorted().first ?? s.workers.compactMap { $0.ports?.keys.sorted().first }.first }
  var proxyTo: String {
    let up = s.workers.filter { $0.up == .up && ($0.ports ?? [:]).values.allSatisfy { $0 } }
    if up.isEmpty { return store.hostTitle }
    return compact && up.count > 1 ? String(localized: "\(up.count) workers") : up.map(\.title).formatted(.list(type: .and))
  }
  var body: some View {
    VStack(spacing: 0) {
      row(String(localized: "Shared SSD")) {
        if s.isWorker {   // worker status has no free space of the share (BSD §6.7)
          if s.host?.ssd == false { Text("Disconnected").font(.system(size: 13, weight: .medium)).foregroundStyle(t.fail) }
          else { Text("Mounted").font(.system(size: 13)).foregroundStyle(t.text2) }
        } else if let w = lost.first {
          let when = hm(store.ssdSince(w))
          Text(s.workers.count > 1 ? String(localized: "Disconnected on \(w.title) \(when)") : String(localized: "Disconnected \(when)"))
            .font(.system(size: 13, weight: .medium)).foregroundStyle(t.fail)
        } else if let w = unmounted.first {
          Text(s.workers.count > 1 ? String(localized: "Not mounted on \(w.title) (vpn path)") : String(localized: "Not mounted (vpn path)"))
            .font(.system(size: 13)).foregroundStyle(t.text2)
        } else {
          let free = fmtBytes(s.dataFreeBytes) ?? "–"
          if compact { Text("Mounted · \(free) free").font(.system(size: 13)).foregroundStyle(t.text2) }
          else {
            (Text("Mounted at ") + Text(verbatim: s.dataRoot ?? "").font(mono(13)) + Text(" · \(free) free")).font(.system(size: 13)).foregroundStyle(t.text2)
          }
        }
      }
      if let p = port, !s.isWorker {
        if !compact { Hair(t: t) }
        row(String(localized: "Model proxy")) {
          Text(verbatim: compact ? "\(p) → \(proxyTo)" : "127.0.0.1:\(p) → \(proxyTo)").font(mono(compact ? 12 : 13)).foregroundStyle(t.text2).lineLimit(1)
        }
      }
    }
  }
  func row<V: View>(_ name: String, @ViewBuilder _ v: () -> V) -> some View {
    HStack(spacing: 12) {
      Text(verbatim: name).font(.system(size: 14)).foregroundStyle(t.text).frame(width: compact ? nil : 160, alignment: .leading)
      if compact { Spacer(minLength: 0) }
      v()
      if !compact { Spacer() }
    }
    .frame(height: compact ? 30 : 40).padding(.horizontal, compact ? 16 : 20)
    .accessibilityElement(children: .combine)
  }
}

struct MenuJobs: View {
  @Environment(Store.self) private var store
  let s: Status, t: T
  var body: some View {
    let onHost = !s.isWorker && s.allOff && !s.jobs.isEmpty
    VStack(alignment: .leading, spacing: 0) {
      let head = s.jobs.isEmpty && s.queue.isEmpty ? String(localized: "No jobs running") : onHost ? String(localized: "\(s.jobs.count) running on host") : String(localized: "\(s.jobs.count) running")
      Text(verbatim: s.queue.isEmpty ? head : head + " · " + String(localized: "\(s.queue.count) in queue"))
        .font(.system(size: 12, weight: .semibold)).foregroundStyle(onHost ? t.warn : s.jobs.isEmpty && s.queue.isEmpty ? t.text2 : t.text)
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 2)
      if s.isWorker && s.jobs.isEmpty {
        Text("Jobs sent from the host show up here.").font(.system(size: 12)).foregroundStyle(t.text2).padding(.horizontal, 16).padding(.bottom, 4)
      }
      // with a queue the menu keeps two jobs and points to the Overview, so it stays one screen tall (S2 v1.3)
      let shown = s.queue.isEmpty ? s.jobs : Array(s.jobs.prefix(2))
      ForEach(shown) { j in
        // R20: a label leads, the command goes under it; a worker shows no machine, everything runs on this Mac
        let pre = !s.isWorker && (s.workers.count > 1 || j.machine == "host") ? "\(store.title(j.machine)) · " : ""
        let dir = shortDir(j.dir, root: s.dataRoot)
        VStack(alignment: .leading, spacing: 2) {
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let l = j.label { Text(verbatim: l).font(.system(size: 13, weight: .medium)).foregroundStyle(t.text).lineLimit(1) }
            else { Text(verbatim: j.cmd).font(mono(13)).foregroundStyle(t.text).lineLimit(1) }
            Spacer(minLength: 12)
            Text(verbatim: fmtDur(Int(store.now.timeIntervalSince(j.startedAt)))).font(.system(size: 12).monospacedDigit()).foregroundStyle(t.text)
          }
          if j.label != nil { Text(verbatim: pre + j.cmd).font(mono(12)).foregroundStyle(t.text2).lineLimit(1).truncationMode(.tail) }
          else if !dir.isEmpty { Text(verbatim: pre + dir).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(1).truncationMode(.middle) }
        }
        .padding(.horizontal, 16).padding(.vertical, 5)
        .accessibilityElement(children: .combine)
      }
      if !s.queue.isEmpty {
        Text(verbatim: s.jobs.count > shown.count ? String(localized: "+ \(s.jobs.count - shown.count) more running · queue in Overview") : String(localized: "Queue in Overview"))
          .font(.system(size: 12)).foregroundStyle(t.text2).padding(.horizontal, 16).padding(.vertical, 6)
      }
      Spacer().frame(height: 6)
    }
  }
}

/// Menu item with the menu-style highlight on hover and on keyboard focus.
struct MenuRow: View {
  let title: Text, key: String, t: T
  var focused = false
  let action: () -> Void
  @State private var hover = false
  var body: some View {
    let on = hover || focused
    Button(action: action) {
      HStack {
        title.font(.system(size: 14))
        Spacer()
        Text(verbatim: key).font(.system(size: 13)).foregroundStyle(on ? t.onAccent : t.text2)
      }
      .foregroundStyle(on ? t.onAccent : t.text)
      .padding(.horizontal, 10).frame(height: 26).contentShape(Rectangle())
      .background(RoundedRectangle(cornerRadius: 5).fill(on ? t.accent : .clear))
    }
    .buttonStyle(.plain).padding(.horizontal, 6)
    .onHover { hover = $0 }
  }
}

/// macOS's own About panel: name, icon, "Version 1.3.1 (6)" and NSHumanReadableCopyright come from Info.plist;
/// the credits follow README §Credits/§Built with. LSUIElement app, so activate first or the panel opens behind.
@MainActor func showAbout() {
  let lines = [String(localized: "Made by Bruno + @Air_Buddy"), String(localized: "Built with Hermes Agent"),
               "Powered by PerumNet\u{00A0}Labs by PerumNet\u{00A0}Enterprise"]   // README keeps this line in English in both languages; U+00A0 keeps each name on one line
  let p = NSMutableParagraphStyle(); p.alignment = .center
  let s = NSMutableAttributedString(string: lines.joined(separator: "\n"),
    attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor, .paragraphStyle: p])
  for (word, url) in [("@Air_Buddy", "https://www.instagram.com/air_buddy/"), ("Hermes Agent", "https://github.com/NousResearch/hermes-agent"),
                      ("9router", "https://github.com/decolua/9router"), ("PerumNet\u{00A0}Labs", "https://labs.perumnet.id"),
                      ("PerumNet\u{00A0}Enterprise", "https://enterprise.perumnet.id")] {
    let r = (s.string as NSString).range(of: word)
    if r.location != NSNotFound { s.addAttribute(.link, value: URL(string: url)!, range: r) }
  }
  NSApp.activate()
  NSApp.orderFrontStandardAboutPanel(options: [.credits: s])
}
