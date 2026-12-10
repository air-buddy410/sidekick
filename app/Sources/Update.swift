import SwiftUI
import AppKit

// MARK: v1.3.3 S20 update (PRD R93-R105, AFD §19-§21; BSD 10.3). The app only reads state/update.json and calls the
// CLI: `update --check [--auto] --json` and `update` (install). Words are the maintainer's until D-37 (K29).

struct UpdateInfo: Decodable, Equatable {
  var checkedAt: Date?, okAt: Date?, error: String?, current: String?, latest: String?, available: Bool?
  var publishedAt: Date?, url: String?, notes: String?, blocked: String?, devCli: Bool?
  static func decode(_ d: Data) throws -> UpdateInfo { try JSONDecoder.iso.decode(UpdateInfo.self, from: d) }
  var newer: Bool { available == true }
}
/// One worker of state/update/sync.json (BSD 10.4).
struct SyncW: Decodable, Equatable { var name: String, app: String?, state: String, reason: String?, since: Date? }
struct SyncFile: Decodable { var workers: [SyncW] }

/// The CLI writes its stages here while installing; the app may be quit and reopened by it (TRD temuan 10).
let updateRunLog = Paths.home.appending(path: "state/update/app-run.log")
let releasesPage = URL(string: "https://labs.perumnet.id/sidekick")!   // R105: landing page, never a data source

extension Store {
  var updateLater: Bool { UserDefaults.standard.string(forKey: "updateLater") == update?.latest }
  /// S2 mark and the check behind it (A44): file first; the app checks by itself only on a worker or a host without
  /// `watch`, and at most once an hour; the CLI's own 24 h gate keeps it to one request a day (U81).
  func loadUpdate(check: Bool = false) async {
    if demo != nil {
      if check { updateChecking = true; try? await Task.sleep(for: .milliseconds(700)); updateChecking = false }
      update = Demo.update(UserDefaults.standard.string(forKey: "demoUpdate") ?? "available", worker: role == "worker"); sync = Demo.v13 ? Demo.sync : [:]
      if UserDefaults.standard.string(forKey: "demoUpdate") == "installing" { updateStage = Self.stageText("waiting for 1 running or queued job(s) to finish (sidekick update --force skips this)") }
      return
    }
    let f = Paths.home.appending(path: "state/update.json")
    if check {
      updateChecking = true; defer { updateChecking = false }
      if let d = try? await cli(["update", "--check", "--json"], ok: [0, 1, 10]) { update = try? UpdateInfo.decode(d) }
      return
    }
    if let d = try? Data(contentsOf: f), let u = try? UpdateInfo.decode(d), u != update { update = u }
    if updateAuto, role == "worker" || !reportRunning, now.timeIntervalSince(updateTriedAt) >= 3600 {
      updateTriedAt = now
      if let d = try? await cli(["update", "--check", "--auto", "--json"], ok: [0, 1, 10]) { update = try? UpdateInfo.decode(d) }
    }
    if let d = try? Data(contentsOf: Paths.home.appending(path: "state/update/sync.json")), let s = try? JSONDecoder.iso.decode(SyncFile.self, from: d) {
      sync = Dictionary(uniqueKeysWithValues: s.workers.map { ($0.name, $0) })
    }
  }
  /// U129: the app next to this one, kept by the last install or app push.
  var oldAppExists: Bool { FileManager.default.fileExists(atPath: Bundle.main.bundlePath + ".old") }
  /// U129: `sidekick update back`; same log and stages as installUpdate.
  func goBack() {
    guard installer == nil else { return }
    updateStage = String(localized: "Going back…"); updateNote = nil
    guard let exe = Paths.cli else { updateStage = nil; updateNote = Note(text: String(localized: "The sidekick CLI was not found."), tone: .fail); return }
    try? FileManager.default.createDirectory(at: updateRunLog.deletingLastPathComponent(), withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: updateRunLog.path, contents: nil)
    guard let h = try? FileHandle(forWritingTo: updateRunLog) else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: exe); p.arguments = ["update", "back"]
    p.standardOutput = h; p.standardError = h; p.standardInput = FileHandle.nullDevice
    p.terminationHandler = { q in Task { @MainActor in self.installDone(q.terminationStatus) } }
    do { try p.run(); installer = p } catch { updateStage = nil; updateNote = Note(text: error.localizedDescription, tone: .fail); return }
    Task { while installer != nil { stageFromLog(); try? await Task.sleep(for: .milliseconds(500)) } }
  }
  /// A46: `sidekick update` with its output in a file, so the stage survives the app being quit by the CLI.
  /// Stages are read back from that file; Cancel = SIGTERM (the CLI removes its download, bundle unchanged).
  func installUpdate() {
    guard installer == nil else { return }
    updateStage = String(localized: "Starting…"); updateNote = nil
    if demo != nil {
      Task {
        for s in ["downloading Sidekick 1.3.3", "sha256 matches", "bundle checked", "waiting for 1 running or queued job(s) to finish"] {
          try? await Task.sleep(for: .milliseconds(700)); updateStage = Self.stageText(s)
        }
      }
      return
    }
    guard let exe = Paths.cli else { updateStage = nil; updateNote = Note(text: String(localized: "The sidekick CLI was not found."), tone: .fail); return }
    try? FileManager.default.createDirectory(at: updateRunLog.deletingLastPathComponent(), withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: updateRunLog.path, contents: nil)
    guard let h = try? FileHandle(forWritingTo: updateRunLog) else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: exe); p.arguments = ["update"]
    p.standardOutput = h; p.standardError = h; p.standardInput = FileHandle.nullDevice
    p.terminationHandler = { q in Task { @MainActor in self.installDone(q.terminationStatus) } }
    do { try p.run(); installer = p } catch { updateStage = nil; updateNote = Note(text: error.localizedDescription, tone: .fail); return }
    Task { while installer != nil { stageFromLog(); try? await Task.sleep(for: .milliseconds(500)) } }
  }
  func cancelInstall() {
    if demo != nil { updateStage = nil; return }
    installer?.terminate()
  }
  private func stageFromLog() {
    guard let l = (try? String(contentsOf: updateRunLog, encoding: .utf8))?.split(separator: "\n").last else { return }
    updateStage = Self.stageText(String(l).replacingOccurrences(of: "sidekick: ", with: ""))
  }
  /// Design review B-3: the CLI's install stages in the user's words; a line not known here is shown as it is.
  /// The `--force` hint stays in Terminal.
  nonisolated static func stageText(_ l: String) -> String {
    if l.hasPrefix("downloading Sidekick ") { return String(localized: "Downloading Sidekick \(String(l.dropFirst(21)))…") }
    if l == "sha256 matches" { return String(localized: "Download is intact.") }
    if l == "bundle checked" { return String(localized: "App checked.") }
    if l.hasPrefix("waiting for "), let n = Int(l.dropFirst(12).prefix { $0.isNumber }) {
      return String(localized: "Waiting for \(n) jobs to finish. Installing starts by itself after that.")
    }
    return l
  }
  private func installDone(_ rc: Int32) {
    stageFromLog(); installer = nil
    let last = updateStage ?? ""
    updateStage = nil
    // 0 without being quit = the app was not the one that started (or nothing to do); 130 = Cancel
    updateNote = rc == 0 ? Note(text: last, tone: .ok) : rc == 130 ? Note(text: String(localized: "Update cancelled. Nothing was changed."), tone: .warn) : Note(text: last, tone: .fail)
    try? FileManager.default.removeItem(at: updateRunLog)
    Task { await loadUpdate() }
  }
  /// After the CLI reopened this app (A46): the run log says how it went; shown once in S20.
  func readInstallResult() {
    guard demo == nil, let a = try? FileManager.default.attributesOfItem(atPath: updateRunLog.path), let m = a[.modificationDate] as? Date,
          now.timeIntervalSince(m) < 600, let s = try? String(contentsOf: updateRunLog, encoding: .utf8) else { return }
    try? FileManager.default.removeItem(at: updateRunLog)
    if s.contains("old app is back") { updateNote = Note(text: String(localized: "The update was cancelled: the new app did not start. The old app is back."), tone: .fail) }
    else if s.contains("installed Sidekick") { updateNote = Note(text: String(localized: "Sidekick was updated to \(appVersion)."), tone: .ok) }
    else { return }
    showUpdate = true
  }
}

/// S20 as a sheet over the main window (D-37 open; pattern of the answer sheet on the Board).
struct UpdateSheet: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var scheme
  @State private var confirm = false
  @State private var backConfirm = false
  var body: some View {
    let t = T(scheme), u = store.update, worker = store.role == "worker"
    VStack(alignment: .leading, spacing: 12) {
      Text("Sidekick updates").font(.system(size: 17, weight: .semibold)).foregroundStyle(t.text).accessibilityAddTraits(.isHeader)
      if let n = store.updateNote { NoteLine(n: n, t: t) }
      if store.updateChecking {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking…").foregroundStyle(t.text2) }.font(.system(size: 13))
      }
      if let u {
        if let e = u.error {
          NoteLine(n: Note(text: String(localized: "Check failed at \(u.checkedAt.map(hm) ?? "?"): \(errText(e))"), tone: .fail), t: t)
        }
        if u.newer {
          (Text("Sidekick \(u.latest ?? "") is available") + Text(verbatim: u.publishedAt.map { " · " + $0.formatted(date: .abbreviated, time: .omitted) } ?? "").foregroundColor(t.text2))
            .font(.system(size: 15, weight: .medium)).foregroundStyle(t.text)
          Text("Installed: \(u.current ?? "?")").font(.system(size: 13)).foregroundStyle(t.text2)
          if let n = u.notes, !n.isEmpty {
            // AC72: plain text from outside, never rendered; links in it are not clickable
            ScrollView { Text(verbatim: n).font(.system(size: 12)).foregroundStyle(t.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10) }
              .frame(maxHeight: 160).background(RoundedRectangle(cornerRadius: 8).fill(t.raised))
              .accessibilityLabel(Text("Release notes"))
          }
          if worker { Text("The host copies this version to this Mac by itself. To install it here now: `sidekick update` in Terminal.").font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true) }
          else if let b = u.blocked, b != "git" {
            Text(b == "no-app" ? "Sidekick is not in Applications on this Mac, so it cannot replace itself. Download the new version yourself."
                 : "Sidekick cannot replace the app on this Mac (no write access to Applications). Download the new version yourself.")
              .font(.system(size: 13)).foregroundStyle(t.warn).fixedSize(horizontal: false, vertical: true)
          } else if u.devCli == true {
            Text("The sidekick CLI in your PATH runs from a git checkout and is not updated by this; run git pull there.").font(.system(size: 13)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
          }
        } else if u.latest != nil, u.error == nil {
          Label { Text("Sidekick \(u.current ?? "") is the latest version. Checked \(u.checkedAt.map(hm) ?? "?").") } icon: { Image(systemName: "checkmark.circle") }
            .font(.system(size: 13)).foregroundStyle(t.text)
        }
      } else if !store.updateChecking {
        Text("Not checked yet.").font(.system(size: 13)).foregroundStyle(t.text2)
      }
      if !store.updateAuto { Text("Automatic checks are off in Settings.").font(.system(size: 12)).foregroundStyle(t.text2) }
      if let s = store.updateStage {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text(verbatim: s).foregroundStyle(t.text) }.font(.system(size: 13))
          .accessibilityElement(children: .combine)
      }
      HStack {
        SwiftUI.Link(destination: releasesPage) { Text("All releases") }.font(.system(size: 13)).foregroundStyle(t.accent)
        Spacer()
        if store.updateStage != nil {
          Button("Cancel") { store.cancelInstall() }.keyboardShortcut(.cancelAction)
        } else {
          // v1.3.5 B-6: hidden once a newer version is found without an error
          if u?.newer != true || u?.error != nil { Button("Check now") { Task { await store.loadUpdate(check: true) } }.disabled(store.updateChecking) }
          Button(u?.newer == true ? "Later" : "Close") { if let l = u?.latest, u?.newer == true { UserDefaults.standard.set(l, forKey: "updateLater") }; dismiss() }
            .keyboardShortcut(.cancelAction)
          if store.oldAppExists, !worker { Button("Back to the old version…") { backConfirm = true } }
          if u?.newer == true, !worker, u?.blocked == nil || u?.blocked == "git" {
            // DBD §15: replaces the running app, so it asks first and is never the Return default
            Button("Install…") { confirm = true }.buttonStyle(.borderedProminent)
          } else if u?.newer == true, !worker, let url = u?.url.flatMap(URL.init(string:)) {
            Button("Download") { NSWorkspace.shared.open(url) }.buttonStyle(.borderedProminent)   // v1.3.5 B-9 (D-39e: AFD §23)
          }
        }
      }
    }
    .padding(20).frame(width: 520, alignment: .leading)
    .background(t.surface)
    .alert(Text("Install Sidekick \(u?.latest ?? "")?"), isPresented: $confirm) {
      Button("Cancel", role: .cancel) {}
      Button("Install") { store.installUpdate() }
    } message: {
      Text("Sidekick quits and opens again with the new version. The current app is kept as Sidekick.app.old, so you can go back.")
    }
    .alert(Text("Go back to the old Sidekick?"), isPresented: $backConfirm) {
      Button("Cancel", role: .cancel) {}
      Button("Go back") { store.goBack() }
    } message: {
      Text("Sidekick quits and opens again with the older version. The newer app is removed.")
    }
    .onChange(of: store.update?.newer) { _, n in if n == true { AccessibilityNotification.Announcement(String(localized: "A Sidekick update is available")).post() } }
  }
  private func errText(_ e: String) -> String {
    switch e {
    case "timeout": String(localized: "Timed out.")
    case "network": String(localized: "Network.")
    case "shape": String(localized: "Answer shape changed.")
    default: e.replacingOccurrences(of: "http", with: "HTTP") + "."
    }
  }
}
