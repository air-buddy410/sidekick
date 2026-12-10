import SwiftUI
import AppKit
import ServiceManagement

// S5 Tools, S6 Settings, S7 first-run setup (AFD §2, DBD v1 §5). Every action is a CLI call; the app keeps no logic of its own.

let macKinds = ["MacBook Air", "MacBook Pro", "Mac mini", "Mac Studio", "iMac", "Mac Pro"]
let toolKinds = ["brew", "cask", "npm", "uv"]
func validName(_ s: String) -> Bool { !s.isEmpty && s.range(of: "^[a-z0-9-]+$", options: .regularExpression) != nil }

/// Comma-separated list field. The text stays as typed while editing; the bound array follows it, and a revert outside resets the text.
struct ListField<V: Equatable>: View {
  let title: LocalizedStringKey, prompt: String
  @Binding var value: V
  let parse: (String) -> V, format: (V) -> String
  @State private var text = ""
  var body: some View {
    TextField(title, text: $text, prompt: Text(verbatim: prompt)).accessibilityLabel(Text(title))
      .onAppear { text = format(value) }
      .onChange(of: text) { let v = parse(text); if v != value { value = v } }
      .onChange(of: value) { if parse(text) != value { text = format(value) } }
  }
}
/// "infra=MyBot, x" → ["infra": "MyBot"]; entries without "=" are dropped, a leading @ is removed (BSD 8.1 has no @).
func bots(_ s: String) -> [String: String]? {
  var d: [String: String] = [:]
  for p in s.split(separator: ",") {
    let kv = p.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
    if kv.count == 2, !kv[0].isEmpty, !kv[1].isEmpty { d[kv[0]] = kv[1].hasPrefix("@") ? String(kv[1].dropFirst()) : kv[1] }
  }
  return d.isEmpty ? nil : d
}
func strings(_ s: String) -> [String]? {
  let v = s.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  return v.isEmpty ? nil : v
}
func ports(_ s: String) -> [Int]? {
  let v = s.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter { (1...65535).contains($0) }
  return v.isEmpty ? nil : v
}

/// Result of one ssh test: icon + word, never colour alone; the fix is selectable so it can be pasted into Terminal.
struct SSHBadge: View {
  @Environment(Store.self) private var store
  let alias: String?, t: T
  var body: some View {
    let a = (alias ?? "").trimmingCharacters(in: .whitespaces)
    if store.sshTesting.contains(a) {
      HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Testing…").foregroundStyle(t.text2) }.font(.system(size: 12))
    } else if let r = store.sshResults[a] {
      if r.ok {
        Label { Text("Connected") } icon: { Image(systemName: "checkmark.circle.fill") }.font(.system(size: 12, weight: .medium)).foregroundStyle(t.text)
      } else {
        VStack(alignment: .leading, spacing: 2) {
          Label { Text("No connection") } icon: { Image(systemName: "xmark.octagon.fill") }.font(.system(size: 12, weight: .medium)).foregroundStyle(t.fail)
          if let e = r.error { Text(verbatim: e).font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true) }
          if let f = r.fix { FixLine(fix: f, t: t) }
        }
      }
    }
  }
}

/// A fix from the CLI. "(user)" = needs a password, sudo or a System Settings click (INSTALL-AGENT.md), so it is said in words.
struct FixLine: View {
  let fix: String, t: T
  @State private var copied = false
  var body: some View {
    let user = fix.hasPrefix("(user) ")
    let cmd = user ? String(fix.dropFirst(7)) : fix
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text(user ? "You:" : "Run:").font(.system(size: 12, weight: .medium)).foregroundStyle(t.text2)
      Text(verbatim: cmd).font(mono(12)).foregroundStyle(t.text).textSelection(.enabled).multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      Button {   // checkmark for 1.5 s + VoiceOver, so the copy is seen (review T6 B-9)
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(cmd, forType: .string)
        copied = true; AccessibilityNotification.Announcement(String(localized: "Copied")).post()
        Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
      } label: {
        Image(systemName: copied ? "checkmark" : "doc.on.doc").frame(width: 16).accessibilityLabel(Text("Copy fix"))
      }.buttonStyle(.borderless).help(Text("Copy fix"))
    }
  }
}

/// One worker's fields, shared by S6 and S7: name, Mac, tags, the three ssh aliases each with Test.
struct WorkerFields: View {
  @Environment(Store.self) private var store
  @Binding var w: Config.Worker
  let t: T
  var example = "macbook"   // 2nd worker on: "studio", so a new block does not read as a copy of the first (review T6 B-3)
  var body: some View {
    TextField("Name", text: $w.name, prompt: Text(verbatim: example)).accessibilityLabel(Text("Name"))
    if !w.name.isEmpty && !validName(w.name) {
      Text("Use lowercase letters, digits and - only.").font(.system(size: 12)).foregroundStyle(t.fail)
    }
    Picker("Mac", selection: Binding(get: { w.kind ?? "" }, set: { w.kind = $0.isEmpty ? nil : $0 })) {
      Text("Not set").tag("")
      ForEach(macKinds, id: \.self) { Text(verbatim: $0).tag($0) }
    }
    ListField(title: "Tags", prompt: "render, 3d", value: $w.tags, parse: strings, format: { ($0 ?? []).joined(separator: ", ") })
    // v1.3 B3: workers[].maxJobs 1-8, nil = 2 (BSD 9.1)
    let mj = w.maxJobs ?? 2
    Stepper(value: Binding(get: { mj }, set: { w.maxJobs = $0 }), in: 1...8) {
      LabeledContent("Jobs at once") { Text(verbatim: "\(mj)").monospacedDigit() }
    }
    .accessibilityLabel(Text("Jobs at once")).accessibilityValue(Text(verbatim: "\(mj)"))
    let n = w.name.isEmpty ? example : w.name   // example alias follows the worker's own name
    alias("Thunderbolt alias", String(localized: "Test Thunderbolt alias"), Binding(get: { w.cable ?? "" }, set: { w.cable = $0 }), "\(n)-cable")
    alias("LAN alias (required)", String(localized: "Test LAN alias"), $w.lan, "\(n)-lan")
    alias("VPN alias", String(localized: "Test VPN alias"), Binding(get: { w.vpn ?? "" }, set: { w.vpn = $0 }), "\(n)-vpn")
  }
  @ViewBuilder func alias(_ title: LocalizedStringKey, _ a11y: String, _ v: Binding<String>, _ prompt: String) -> some View {
    LabeledContent(title) {
      HStack {
        TextField(title, text: v, prompt: Text(verbatim: prompt)).labelsHidden().font(mono(13))
        Button("Test") { Task { await store.sshTest(v.wrappedValue) } }
          .disabled(v.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
          .accessibilityLabel(Text(verbatim: a11y))
      }
    }
    // result = its own row, left-aligned with the label, same place for pass and fail (review T6 A-2)
    let a = v.wrappedValue.trimmingCharacters(in: .whitespaces)
    if store.sshTesting.contains(a) || store.sshResults[a] != nil {
      SSHBadge(alias: a, t: t).frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
    }
  }
}

// MARK: S5 Tools
struct ToolsPage: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @State private var report: ToolsReport?
  @State private var error: String?
  @State private var loading = false
  @State private var worker: String?
  @State private var live = LiveRun()
  @State private var syncing = ""

  private var current: ToolsReport.W? { report?.workers.first { $0.name == worker } ?? report?.workers.first }
  private func count(_ w: ToolsReport.W) -> Int { (w.missing ?? [:]).values.reduce(0) { $0 + $1.count } }

  var body: some View {
    let t = T(scheme)
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 12) {
          Text("Tools").font(.system(size: 22, weight: .semibold)).foregroundStyle(t.text)
          Spacer()
          // U136: compare lives in the page, so the window toolbar keeps exactly one refresh control
          Button { Task { await load() } } label: { Label("Compare again", systemImage: "arrow.clockwise") }
            .disabled(loading || live.running)
          if let w = current, w.missing != nil, count(w) > 0 {
            Button { sync(w.name) } label: {
              ZStack {
                Text("Install \(count(w)) on \(store.title(w.name))").opacity(live.running ? 0 : 1)
                if live.running { ProgressView().controlSize(.small) }
              }
            }
            .buttonStyle(.borderedProminent).disabled(live.running || loading)
          }
        }
        .frame(minHeight: 32)
        Text("Tools installed on this Mac but missing on a worker, from `sidekick tools`. Tools listed in Settings > Tools not to install are left out.")
          .font(.system(size: 13)).foregroundStyle(t.text2)

        if let r = report, r.workers.count > 1 {
          Picker("Worker", selection: Binding(get: { current?.name ?? "" }, set: { worker = $0 })) {
            ForEach(r.workers) { w in Text(verbatim: w.missing == nil ? store.title(w.name) : "\(store.title(w.name)) (\(count(w)))").tag(w.name) }
          }
          .pickerStyle(.segmented).labelsHidden().fixedSize()
        }

        if loading && report == nil {
          HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Comparing tools on each worker…").foregroundStyle(t.text2) }
            .font(.system(size: 14)).frame(maxWidth: .infinity, minHeight: 150)
        } else if let e = error {
          ContentUnavailableView {
            Label("Could not compare tools", systemImage: "exclamationmark.triangle")
          } description: { Text(verbatim: e) } actions: { Button("Try again") { Task { await load() } } }
        } else if let w = current {
          Panel(t: t) { diff(w, t) }
        } else if report != nil {
          ContentUnavailableView { Label("No workers", systemImage: "laptopcomputer") } description: { Text("Add a worker in Settings first.") }
        }

        if live.running || live.exit != nil {
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              Text(live.running ? "Installing on \(syncing)…" : live.exit == 0 ? "Installed on \(syncing)" : "Install on \(syncing) failed · exit \(live.exit ?? 1)")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(live.exit.map { $0 == 0 ? t.text : t.fail } ?? t.text)
              Spacer()
            }
            ScrollViewReader { sp in
              ScrollView {
                Text(verbatim: live.log.isEmpty ? " " : live.log).font(mono(12)).foregroundStyle(t.text).textSelection(.enabled)
                  .frame(maxWidth: .infinity, alignment: .leading).id("end")
              }
              .frame(height: 180)
              .onChange(of: live.log) { sp.scrollTo("end", anchor: .bottom) }
            }
            .padding(12).background(RoundedRectangle(cornerRadius: 8).fill(t.raised))
          }
          .padding(16).background(RoundedRectangle(cornerRadius: 10).fill(t.surface))
          .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.line, lineWidth: 1))
        }
      }
      .padding(24)
    }
    .background(t.canvas)
    .task { if report == nil { await load() } }
  }

  @ViewBuilder func diff(_ w: ToolsReport.W, _ t: T) -> some View {
    if let m = w.missing {
      VStack(spacing: 0) {
        HStack(alignment: .firstTextBaseline) {
          Text(verbatim: store.title(w.name)).font(.system(size: 15, weight: .semibold)).foregroundStyle(t.text)
          Text(count(w) == 0 ? String(localized: "has every tool this Mac has") : String(localized: "\(count(w)) tools missing"))
            .font(.system(size: 13)).foregroundStyle(t.text2)
          Spacer()
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        if count(w) > 0 {   // nothing missing: the head already says so (review T6 B-6)
        Hair(t: t)
        ForEach(Array(toolKinds.enumerated()), id: \.element) { i, k in
          if i > 0 { Hair(t: t) }
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: k).font(mono(13)).foregroundStyle(t.text).frame(width: 60, alignment: .leading)
            let names = m[k] ?? []
            if names.isEmpty {
              Text("Same as this Mac").font(.system(size: 13)).foregroundStyle(t.text2)
            } else {
              VStack(alignment: .leading, spacing: 6) {
                Text("\(names.count) missing").font(.system(size: 13, weight: .medium)).foregroundStyle(t.text)
                Text(verbatim: names.joined(separator: "  ")).font(mono(13)).foregroundStyle(t.text).textSelection(.enabled)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            Spacer()
          }
          .padding(.horizontal, 20).padding(.vertical, 12)
          .accessibilityElement(children: .combine)
        }
        }
      }
    } else {
      // AFD §4: a released worker comes back with one click, an unreachable one is checked again (review T6 B-5)
      let released = w.state.hasPrefix("off manual")
      let args = released ? ["switch", w.name, "on"] : ["check", w.name]
      HStack(spacing: 12) {
        Text("\(store.title(w.name)) is \(stateWords(w.state)), so its tools cannot be read.").font(.system(size: 13)).foregroundStyle(t.text)
        Spacer()
        Button { revive(args) } label: {
          ZStack {
            Text(released ? String(localized: "Use \(store.title(w.name)) again") : String(localized: "Check again")).opacity(store.isPending(args) ? 0 : 1)
            if store.isPending(args) { ProgressView().controlSize(.small) }
          }
        }
        .disabled(store.isPending(args))
      }.padding(20)
    }
  }
  func revive(_ args: [String]) {
    store.act(args)
    Task { while store.isPending(args) { try? await Task.sleep(for: .milliseconds(200)) }; await load() }
  }
  func stateWords(_ s: String) -> String {
    s.hasPrefix("off manual") ? String(localized: "released") : String(localized: "unreachable")
  }

  func load() async {
    loading = true; defer { loading = false }
    do { report = try await store.tools(); error = nil } catch { self.error = error.localizedDescription }
  }
  func sync(_ name: String) {
    syncing = store.title(name)
    Task {
      if store.demo != nil { await live.demo(Demo.syncLog); store.demoSynced.insert(name) }
      else { await live.run(["tools", "sync", name]) }
      await load()
      AccessibilityNotification.Announcement(live.exit == 0 ? String(localized: "Install finished") : String(localized: "Install failed")).post()
    }
  }
}

// MARK: S6 Settings
/// Telegram (R25 R26 U12): the token goes to `sidekick telegram set` on stdin and lives only in the Keychain; the app never reads it back.
struct TelegramSection: View {
  @Environment(Store.self) private var store
  @Binding var draft: Config
  let t: T
  @State private var token = ""
  @State private var busy: String?
  @State private var result: (ok: Bool, text: String)?
  @State private var chat: String?

  var body: some View {
    Section {
      LabeledContent("Bot token") {
        HStack {
          SecureField("Bot token", text: $token, prompt: Text(verbatim: "123456:ABC…")).labelsHidden().font(mono(13))
          Button("Save token") { act("set", input: token) }.disabled(token.isEmpty || busy != nil)
        }
      }
      LabeledContent("Chat") {
        HStack {
          Text(verbatim: chat ?? String(localized: "Not linked")).foregroundStyle(chat == nil ? t.text2 : t.text).monospacedDigit()
          Spacer()
          Button("Link chat") { act("link") }.disabled(busy != nil)
          Button("Send test") { act("test") }.disabled(chat == nil || busy != nil)
        }
      }
      if let b = busy {
        HStack(spacing: 6) { ProgressView().controlSize(.small); Text(verbatim: b).foregroundStyle(t.text2) }.font(.system(size: 12))
      } else if let r = result {
        Label { Text(verbatim: r.text).fixedSize(horizontal: false, vertical: true) } icon: {
          Image(systemName: r.ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
        }.font(.system(size: 12, weight: .medium)).foregroundStyle(r.ok ? t.text : t.fail)
      }
      TextField("Daily summary at", text: Binding(get: { draft.telegram?.summaryTime ?? "" },
                                                 set: { draft.telegram = .init(summaryTime: $0, lang: draft.telegram?.lang) }),
                prompt: Text(verbatim: "21:00")).font(mono(13)).accessibilityLabel(Text("Daily summary at"))
      if let s = draft.telegram?.summaryTime, !s.isEmpty, s.range(of: "^([01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression) == nil {
        Text("Use HH:MM, for example 21:00.").font(.system(size: 12)).foregroundStyle(t.fail)
      }
      Picker("Message language", selection: Binding(get: { draft.telegram?.lang ?? "en" },
                                                   set: { draft.telegram = .init(summaryTime: draft.telegram?.summaryTime, lang: $0 == "en" ? nil : $0) })) {
        Text(verbatim: "English").tag("en")
        Text(verbatim: "Bahasa Indonesia").tag("id")
      }
    } header: { Text("Telegram").foregroundStyle(t.text) } footer: {
      Text("Make a bot with @BotFather, save its token, send the bot any message, then press Link chat. The token is kept in the Keychain, not in config.json.").foregroundStyle(t.text2)
    }
    .onAppear(perform: readChat)
  }

  func readChat() {
    if store.demo != nil { return }
    chat = (try? Data(contentsOf: Paths.config)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
      .flatMap { ($0["telegram"] as? [String: Any])?["chatId"] as? String }
  }
  func act(_ verb: String, input: String? = nil) {
    busy = String(localized: "Asking Telegram…"); result = nil
    Task {
      do {
        if store.demo != nil { try await Task.sleep(for: .milliseconds(600)); if verb == "link" { chat = "42" } }
        else { _ = try await cli(["telegram", verb], input: input.map { Data(($0.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8) }) }
        if verb == "set" { token = "" }
        readChat()
        result = (true, verb == "set" ? String(localized: "Token saved. Send the bot a message, then press Link chat.")
                  : verb == "link" ? String(localized: "Chat linked.") : String(localized: "Test message sent."))
      } catch { result = (false, error.localizedDescription) }
      busy = nil
      AccessibilityNotification.Announcement(result?.text ?? "").post()
    }
  }
}

struct SettingsPage: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @State private var saved: Config?
  @State private var draft = Config()
  @State private var saving = false
  @State private var error: String?
  @State private var savedAt: Date?
  @State private var login = false
  @State private var loginNote: String?

  var body: some View {
    let t = T(scheme)
    VStack(spacing: 0) {
      if saved == nil && store.demo == nil && !store.hasConfig {
        ContentUnavailableView {
          Label("Not set up yet", systemImage: "gearshape")
        } description: { Text("Sidekick has no config file yet. Setup asks for your workers and data folder.") } actions: {
          Button("Set up Sidekick") { store.setupRequested += 1 }.buttonStyle(.borderedProminent)
        }
      } else {
        form(t)
        Divider()
        footer(t)
      }
    }
    .background(t.canvas)
    .onAppear(perform: load)
    .onChange(of: draft) { if saved != nil { store.settingsDraft = draft == saved ? nil : draft } }
  }

  /// v1.3.3 R95, R99 (BSD 10.2): both on by default (PRD Q53, Q50); copying to workers is the host's.
  @ViewBuilder func updateSection(_ t: T) -> some View {
    let u = draft.update ?? .init()
    let auto = Binding(get: { u.auto ?? true }, set: { v in var x = draft.update ?? .init(); x.auto = v; draft.update = x })
    let sync = Binding(get: { u.syncWorkers ?? true }, set: { v in var x = draft.update ?? .init(); x.syncWorkers = v; draft.update = x })
    Section {
      LabeledContent("Check for updates automatically") { Toggle("Check for updates automatically", isOn: auto).toggleStyle(Switch(t: t, big: true)).labelsHidden() }
        .accessibilityRepresentation { Toggle("Check for updates automatically", isOn: auto) }
      if draft.role == "host" {
        LabeledContent("Copy new versions to workers") { Toggle("Copy new versions to workers", isOn: sync).toggleStyle(Switch(t: t, big: true)).labelsHidden() }
          .accessibilityRepresentation { Toggle("Copy new versions to workers", isOn: sync) }
      }
    } header: { Text("Sidekick updates").foregroundStyle(t.text) } footer: {
      Text(draft.role == "host" ? "One request a day to GitHub, without any of your data. Installing always waits for your click or `sidekick update`. Workers with an older app get this Mac's app once they have no job."
           : "One request a day to GitHub, without any of your data. The host copies new versions to this Mac.").foregroundStyle(t.text2)
    }
  }

  /// v1.3 B3: Model quota, after Checks and notifications (BSD 9.1 ranges).
  @ViewBuilder func quotaSection(_ t: T) -> some View {
    let q = draft.quota ?? .init()
    let set = { (f: (inout Config.QuotaOpts) -> Void) in var v = draft.quota ?? .init(); f(&v); draft.quota = v }
    let mins = q.minutes ?? 5, low = q.lowPct ?? 10
    let bad = (q.exclude ?? []).filter { !["codex", "claude", "openrouter"].contains($0) }
    Section {
      LabeledContent("Read quota automatically") {
        Toggle("Read quota automatically", isOn: Binding(get: { q.auto ?? true }, set: { v in set { $0.auto = v } })).toggleStyle(Switch(t: t, big: true)).labelsHidden()
      }
      .accessibilityRepresentation { Toggle("Read quota automatically", isOn: Binding(get: { q.auto ?? true }, set: { v in set { $0.auto = v } })) }
      Stepper(value: Binding(get: { mins }, set: { v in set { $0.minutes = v } }), in: 5...1440, step: 5) {
        LabeledContent("Read every") { Text("\(mins) min").monospacedDigit() }
      }
      .accessibilityLabel(Text("Read every")).accessibilityValue(Text("\(mins) min"))
      let lowText = low == 0 ? String(localized: "Off") : "\(low)%"
      Stepper(value: Binding(get: { low }, set: { v in set { $0.lowPct = v } }), in: 0...99) {
        LabeledContent("Flag when left is below") { Text(verbatim: lowText).monospacedDigit() }
      }
      .accessibilityLabel(Text("Flag when left is below")).accessibilityValue(Text(verbatim: lowText))
      ListField(title: "Sources not to read", prompt: "openrouter", value: Binding(get: { q.exclude }, set: { v in set { $0.exclude = v } }),
                parse: strings, format: { ($0 ?? []).joined(separator: ", ") })
      if !bad.isEmpty { Text("Use codex, claude or openrouter.").font(.system(size: 12)).foregroundStyle(t.fail) }
    } header: { Text("Model quota").foregroundStyle(t.text) } footer: {
      Text("Read from the Claude Code and Codex logins on each Mac. One limit flags the screen and sends Telegram; 0 turns both off.").foregroundStyle(t.text2)
    }
  }

  @ViewBuilder func form(_ t: T) -> some View {
    Form {
      Section {
        Picker("This Mac is", selection: $draft.role) {
          Text("Host: sends jobs to workers").tag("host")
          Text("Worker: runs jobs from a host").tag("worker")
        }
        // DBD §4 switch: the native off track is 1.25:1 on the Form row (review T6 A-1)
        LabeledContent("Open Sidekick at login") {
          Toggle("Open Sidekick at login", isOn: Binding(get: { login }, set: setLogin)).toggleStyle(Switch(t: t, big: true)).labelsHidden()
        }
        // the Form flattens the custom style to a checkbox without a press action; hand VoiceOver a plain Toggle instead
        .accessibilityRepresentation { Toggle("Open Sidekick at login", isOn: Binding(get: { login }, set: setLogin)) }
        if let n = loginNote {
          HStack { Text(verbatim: n).font(.system(size: 12)).foregroundStyle(t.text2); Spacer()
            Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() } }
        }
      } header: { Text("General").foregroundStyle(t.text) }

      if draft.role == "worker" { WorkerSelf(draft: $draft, t: t) }

      if draft.role == "host" {
        ForEach(Array((draft.workers ?? []).enumerated()), id: \.element.id) { i, _ in
          Section {
            WorkerFields(w: Binding(get: { draft.workers![i] }, set: { draft.workers![i] = $0 }), t: t)
          } header: {
            HStack {
              Text(verbatim: workerHeader(i)).foregroundStyle(t.text)
              Spacer()
              // text2 below overrides the disabled colour, so a dead arrow is dimmed by hand (review T6 B-1)
              let last = i == (draft.workers?.count ?? 1) - 1
              Button { move(i, -1) } label: { Image(systemName: "chevron.up") }.disabled(i == 0).opacity(i == 0 ? 0.4 : 1)
                .accessibilityLabel(Text("Move \(workerHeader(i)) up")).help(Text("Move up"))
              Button { move(i, 1) } label: { Image(systemName: "chevron.down") }.disabled(last).opacity(last ? 0.4 : 1)
                .accessibilityLabel(Text("Move \(workerHeader(i)) down")).help(Text("Move down"))
              Button(role: .destructive) { draft.workers?.remove(at: i) } label: { Text("Remove") }
                .accessibilityLabel(Text("Remove \(workerHeader(i))"))
            }
            .buttonStyle(.borderless).foregroundStyle(t.text2)   // system secondary on canvas measured 3.87:1; token text2 = 5.37:1
          }
        }
        Section {
          Button("Add worker") { draft.workers = (draft.workers ?? []) + [Config.Worker()] }
        } footer: {
          VStack(alignment: .leading, spacing: 6) {   // order belongs to the list, not to the first worker (review T6 B-8)
            if (draft.workers?.count ?? 0) > 1 { Text("Order is the tie-break when two workers are equally loaded.") }
            Text("Aliases are Host names from ~/.ssh/config. Sidekick stores only the names, never keys. Each path is tried Thunderbolt, then LAN, then VPN.")
          }.foregroundStyle(t.text2)
        }
        // v1.3 B3: queue.waitMinutes right after the worker list
        let wm = draft.queue?.waitMinutes ?? 60
        Section {
          Stepper(value: Binding(get: { wm }, set: { draft.queue = .init(waitMinutes: $0) }), in: 0...1440, step: 5) {
            LabeledContent("Wait at most") { Text(verbatim: wm == 0 ? String(localized: "No queue") : String(localized: "\(wm) min")).monospacedDigit() }
          }
          .accessibilityLabel(Text("Wait at most")).accessibilityValue(Text(verbatim: wm == 0 ? String(localized: "No queue") : String(localized: "\(wm) min")))
        } header: { Text("Queue").foregroundStyle(t.text) } footer: {
          Text("A job that waits longer does not run and is listed as Expired. With no queue, a job runs on this Mac when every worker is full.").foregroundStyle(t.text2)
        }
      }

      Section {
        LabeledContent("Data folder") {
          HStack {
            TextField("Data folder", text: $draft.dataRoot, prompt: Text(verbatim: "/Volumes/Work")).labelsHidden().font(mono(13))
            Button("Choose…", action: chooseRoot)
          }
        }
        TextField("Shared drive (SMB)", text: Binding(get: { draft.share?.url ?? "" }, set: { draft.share = .init(url: $0) }),
                  prompt: Text(verbatim: "smb://my-host.local/Work")).font(mono(13)).accessibilityLabel(Text("Shared drive (SMB)"))
        ListField(title: "Skip when copying", prompt: "node_modules, .DS_Store", value: $draft.syncExclude, parse: strings,
                  format: { ($0 ?? []).joined(separator: ", ") })
      } header: { Text("Data").foregroundStyle(t.text) } footer: { Text("Jobs only run from inside the data folder. Workers mount the shared drive at the same path.").foregroundStyle(t.text2) }

      Section {
        ListField(title: "Forwarded ports", prompt: "20128", value: $draft.forwardPorts, parse: ports,
                  format: { ($0 ?? []).map(String.init).joined(separator: ", ") }).font(mono(13))
        ListField(title: "Tools not to install", prompt: "docker, nginx", value: Binding(get: { draft.tools?.exclude }, set: { draft.tools = .init(exclude: $0) }),
                  parse: strings, format: { ($0 ?? []).joined(separator: ", ") })
      } header: { Text("Ports and tools").foregroundStyle(t.text) } footer: { Text("Each forwarded port on this Mac is reachable as 127.0.0.1:<port> on the workers.").foregroundStyle(t.text2) }

      Section {
        Stepper(value: $draft.pollSeconds, in: 10...300, step: 5) {
          LabeledContent("Check every") { Text("\(draft.pollSeconds) s").monospacedDigit() }
        }
        .accessibilityLabel(Text("Check every")).accessibilityValue(Text("\(draft.pollSeconds) s"))
        Stepper(value: $draft.notify.longJobSeconds, in: 10...3600, step: 10) {
          LabeledContent("Notify when a job ran longer than") { Text("\(draft.notify.longJobSeconds) s").monospacedDigit() }
        }
        .accessibilityLabel(Text("Notify when a job ran longer than")).accessibilityValue(Text("\(draft.notify.longJobSeconds) s"))
      } header: { Text("Checks and notifications").foregroundStyle(t.text) } footer: {
        Text("Lost workers, a lost shared drive and failed jobs always notify once.").foregroundStyle(t.text2)
      }

      updateSection(t)
      if draft.role == "host" { quotaSection(t); TelegramSection(draft: $draft, t: t); boardWeb(t) }
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
  }

  @ViewBuilder func footer(_ t: T) -> some View {
    HStack(spacing: 12) {
      if let e = error {
        Label { Text(verbatim: e).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "xmark.octagon.fill") }
          .font(.system(size: 13)).foregroundStyle(t.fail)
      } else if let s = savedAt, saved == draft {
        Text("Saved \(hm(s)). The previous file is kept as config.json.bak.").font(.system(size: 13)).foregroundStyle(t.text2)
      } else if saved != draft {
        Text("Unsaved changes").font(.system(size: 13)).foregroundStyle(t.text2)
      }
      Spacer()
      Button("Revert") { if let s = saved { draft = s }; error = nil }.disabled(saved == draft || saving)
      Button { save() } label: {
        ZStack { Text("Save").opacity(saving ? 0 : 1); if saving { ProgressView().controlSize(.small) } }
      }
      .buttonStyle(.borderedProminent).keyboardShortcut("s").disabled(saved == draft || saving)
    }
    .padding(.horizontal, 20).padding(.vertical, 12)
    .background(t.surface)
  }

  @ViewBuilder func boardWeb(_ t: T) -> some View {
    Section {
      TextField("Web page port", text: Binding(get: { draft.web?.port.map(String.init) ?? "" },
                                                set: { draft.web = .init(port: Int($0.trimmingCharacters(in: .whitespaces)), login: draft.web?.login) }),
                prompt: Text(verbatim: "8765")).font(mono(13)).accessibilityLabel(Text("Web page port"))
      if let p = draft.web?.port, !(1024...65535).contains(p) {
        Text("Use a port from 1024 to 65535.").font(.system(size: 12)).foregroundStyle(t.fail)
      } else if draft.web?.port != nil {
        PhoneRow(draft: draft, t: t)   // D-45a: replaces the serve FixLine; the command moved into the sheet
      }
      ListField(title: "Hide from the board", prompt: "hermes-chat:private, antigravity",
                value: Binding(get: { draft.board?.exclude }, set: { draft.board = .init(exclude: $0, bots: draft.board?.bots, staleDays: draft.board?.staleDays) }),
                parse: strings, format: { ($0 ?? []).joined(separator: ", ") }).font(mono(13))
      // v1.2 R52/R53/R55
      ListField(title: "Telegram bots", prompt: "infra=MyInfraBot, perumnet=MyAppBot",
                value: Binding(get: { draft.board?.bots }, set: { draft.board = .init(exclude: draft.board?.exclude, bots: $0, staleDays: draft.board?.staleDays) }),
                parse: bots, format: { ($0 ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ") }).font(mono(13))
      let sd = draft.board?.staleDays ?? 7
      Stepper(value: Binding(get: { sd }, set: { draft.board = .init(exclude: draft.board?.exclude, bots: draft.board?.bots, staleDays: $0 == 7 ? nil : $0) }), in: 1...365) {
        Text("Stale after \(sd) days")
      }
      .accessibilityValue(Text(fmtDays(Double(sd) * 86400)))
      Toggle("Sign in on the web page to act from the phone", isOn: Binding(get: { draft.web?.login == true },
                                                                            set: { draft.web = .init(port: draft.web?.port, login: $0) }))
      if draft.web?.login == true && draft.web?.port == nil {
        Text("Set a web page port first.").font(.system(size: 12)).foregroundStyle(t.fail)
      }
    } header: { Text("Board and web page").foregroundStyle(t.text) } footer: {
      Text("The page is served on 127.0.0.1 only while the background report runs. Your phone reaches it through Tailscale. Hidden entries are a source, or source:agent, and never reach board.json.").foregroundStyle(t.text2)
      Text("Telegram bots: Hermes profile = bot username, so a card gets Open in Telegram. Sign-in uses your Mac account and password; without it the page stays read-only.").foregroundStyle(t.text2)
    }
  }

  func workerHeader(_ i: Int) -> String {
    let w = draft.workers![i]
    return w.name.isEmpty ? String(localized: "New worker") : w.kind.map { "\(w.name) · \($0)" } ?? w.name
  }
  func move(_ i: Int, _ d: Int) { draft.workers?.swapAt(i, i + d) }
  func load() {
    let c = store.loadConfig() ?? Config()
    saved = c; draft = store.settingsDraft ?? c   // an unsaved edit outlives a page switch (review T6 A-3)
    login = store.demo != nil ? true : (SMAppService.mainApp.status == .enabled || loginAgentOn)
    noteLogin()
  }
  func save() {
    saving = true; error = nil
    Task {
      do {
        try await store.save(draft)
        saved = store.loadConfig() ?? draft; draft = saved!; savedAt = store.now
        AccessibilityNotification.Announcement(String(localized: "Settings saved")).post()
      } catch { self.error = error.localizedDescription }
      saving = false
    }
  }
  func chooseRoot() {
    let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
    if p.runModal() == .OK, let u = p.url { draft.dataRoot = u.path }
  }
  /// U130: SMAppService refuses an ad-hoc signed build ("Invalid argument"), so a LaunchAgent opens the app instead.
  var loginAgent: URL { FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/LaunchAgents/io.github.sidekick.login.plist") }
  var loginAgentOn: Bool { FileManager.default.fileExists(atPath: loginAgent.path) }
  func writeLoginAgent() -> Bool {
    let plist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
    <key>Label</key><string>io.github.sidekick.login</string>
    <key>ProgramArguments</key><array><string>/usr/bin/open</string><string>-a</string><string>\(Bundle.main.bundlePath)</string></array>
    <key>RunAtLoad</key><true/>
    </dict></plist>
    """
    return (try? plist.write(to: loginAgent, atomically: true, encoding: .utf8)) != nil
  }
  func setLogin(_ on: Bool) {
    guard store.demo == nil else { login = on; return }
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister(); try? FileManager.default.removeItem(at: loginAgent) }
    } catch {
      // ad-hoc builds cannot register a login item; the agent does the same job
      if on, writeLoginAgent() { loginNote = String(localized: "macOS refused the login item, so Sidekick registered a login agent instead.") }
      else { loginNote = error.localizedDescription }
    }
    login = SMAppService.mainApp.status == .enabled || loginAgentOn
    noteLogin()
  }
  func noteLogin() {
    if store.demo == nil, SMAppService.mainApp.status == .requiresApproval, !loginAgentOn {
      loginNote = String(localized: "macOS is waiting for your approval in System Settings > General > Login Items.")
    } else if loginNote != nil && login { loginNote = nil }
  }
}

/// v1.3 AFD §15 S6 on a worker: "This Mac as a worker" (U62 keepAwake, R82 temperature reader, Keychain for the quota).
struct WorkerSelf: View {
  @Environment(Store.self) private var store
  @Binding var draft: Config
  let t: T
  @State private var busy = false
  @State private var note: String?
  @State private var ruleNote: String?
  @State private var ruleBusy = false
  var body: some View {
    let on = Binding(get: { draft.worker?.keepAwake ?? false }, set: { draft.worker = .init(keepAwake: $0, disableSleep: draft.worker?.disableSleep) })
    // D-36 open: working names of PRD K25 until the designer gives the final words
    let auto = Binding(get: { draft.sleepOff }, set: { draft.worker = .init(keepAwake: draft.worker?.keepAwake, disableSleep: $0) })
    Section {
      LabeledContent {
        Picker("Stay awake while a worker", selection: auto) {
          Text("Automatic").tag(true)
          Text(verbatim: String(localized: "setting.off", defaultValue: "Off")).tag(false)
        }
        .labelsHidden().pickerStyle(.segmented).fixedSize()
      } label: {
        Text("Stay awake while a worker")
        Text("Automatic: while the host has this Mac switched on as a worker and it is plugged in, macOS does not sleep, even with the lid closed. On battery it sleeps as usual, except while a job runs here. Back to normal when it is switched off, when Sidekick quits, or below 20% battery.")
        if auto.wrappedValue, store.awake?.rule != true {
          Text("Not working yet: the sudo rule is not installed. Until then this Mac sleeps when the lid closes.").foregroundStyle(t.warn)
        }
      }
      if store.awake?.rule != true {
        LabeledContent {
          Button { Task { ruleBusy = true; ruleNote = await store.installAwake(); ruleBusy = false } } label: {
            Label("Install sleep rule…", systemImage: "moon.zzz")
          }
          .disabled(ruleBusy).accessibilityHint(Text("macOS asks for an admin password once."))
        } label: {
          Text("Sleep rule")
          Text("Installs one sudo rule that lets Sidekick run only “pmset -a disablesleep 0” and “… 1” without a password. macOS asks for an admin password once. To remove it: sudo rm /etc/sudoers.d/sidekick-awake")
        }
        if let ruleNote { Text(verbatim: ruleNote).font(.system(size: 12)).foregroundStyle(t.fail) }
      }
      LabeledContent {
        Toggle("Stay awake on power", isOn: on).toggleStyle(Switch(t: t, big: true)).labelsHidden()
      } label: {
        Text("Stay awake on power")
        Text("Keeps this Mac from sleeping while Sidekick runs and it is plugged in. On battery it sleeps as usual.")
      }
      .accessibilityRepresentation { Toggle("Stay awake on power", isOn: on) }
      LabeledContent {
        if store.suhuInstalled {
          Label("On", systemImage: "checkmark.circle").foregroundStyle(t.text2)
        } else {
          Button { Task { busy = true; note = await store.installSuhu(); busy = false } } label: {
            Label("Turn on temperature reading…", systemImage: "thermometer.medium")
          }
          .disabled(busy).accessibilityHint(Text("macOS asks for an admin password once."))
        }
      } label: {
        Text("Temperature reading")
        Text("Now the host only sees the macOS slowdown signal for this Mac. With the reader it also sees heat level and CPU power. macOS asks for an admin password once.")
      }
      if let note { Text(verbatim: note).font(.system(size: 12)).foregroundStyle(t.fail) }
      LabeledContent {
        let q = store.quota?.machines.first?.sources.first { $0.name == "claude" }
        if q?.state == "permit" || q == nil {
          Button { Task { await store.loadQuota(keychain: true) } } label: { Label("Allow Keychain…", systemImage: "key") }
            .disabled(store.quotaReading)
        } else {
          Label("Allowed", systemImage: "checkmark.circle").foregroundStyle(t.text2)
        }
      } label: {
        Text("Claude Code login in the Keychain")
        Text("Needed to read the Claude quota on this Mac. Sidekick only reads it.")
      }
    } header: { Text("This Mac as a worker").foregroundStyle(t.text) }
  }
}

// MARK: S7 first-run setup
struct SetupView: View {
  @Environment(Store.self) private var store
  @Environment(\.colorScheme) private var scheme
  @Environment(\.dismissWindow) private var dismissWindow
  @Environment(\.openWindow) private var openWindow
  enum Step: Hashable { case role, workers, data, ports, done }
  @State private var step = Step.role
  @State private var draft: Config
  @State private var doctor: Doctor?
  @State private var testing = false
  @State private var error: String?
  @State private var saved = false

  init(step: String? = nil) {
    var c = Config(); c.workers = [Config.Worker()]
    _draft = State(initialValue: c)
    _step = State(initialValue: [.role, .workers, .data, .ports, .done].first { "\($0)" == step } ?? .role)
  }
  var steps: [Step] { draft.role == "host" ? [.role, .workers, .data, .ports, .done] : [.role, .data, .done] }
  var index: Int { steps.firstIndex(of: step) ?? 0 }

  var body: some View {
    let t = T(scheme)
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 6) {
        Text("Step \(index + 1) of \(steps.count)").font(.system(size: 12, weight: .medium)).foregroundStyle(t.text2)
        Text(title).font(.system(size: 20, weight: .semibold)).foregroundStyle(t.text)
        Text(lead).font(.system(size: 13)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 8)
      ScrollViewReader { sp in
        Form { content(t) }.formStyle(.grouped).scrollContentBackground(.hidden)
          .onChange(of: draft.workers?.count) { o, n in   // a new block can land under the fold (review T6 B-2)
            if (n ?? 0) > (o ?? 0), let id = draft.workers?.last?.id { withAnimation { sp.scrollTo(id, anchor: .top) } }
          }
      }
      Divider()
      HStack(spacing: 12) {
        if let e = error { Text(verbatim: e).font(.system(size: 12)).foregroundStyle(t.fail).lineLimit(3) }
        else if let b = blocker { Text(b).font(.system(size: 12)).foregroundStyle(t.text2).lineLimit(2) }   // why Continue is off (B-2)
        Spacer()
        if index > 0 && !saved { Button("Back") { go(-1) } }
        if step == .done {
          if saved && doctor?.ok == true {
            Button("Open Sidekick") { openWindow(id: "main", value: "ringkasan"); dismissWindow(id: "setup") }
              .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
          } else if saved {
            Button("Check again") { Task { await check() } }.buttonStyle(.borderedProminent).disabled(testing).keyboardShortcut(.defaultAction)
          } else {
            Button("Save and check") { Task { await saveAndCheck() } }.buttonStyle(.borderedProminent).disabled(testing).keyboardShortcut(.defaultAction)
          }
        } else {
          Button("Continue") { go(1) }.buttonStyle(.borderedProminent).disabled(!canContinue).keyboardShortcut(.defaultAction)
        }
      }
      .padding(.horizontal, 20).padding(.vertical, 12)
    }
    .frame(width: 560, height: 620)
    .background(t.canvas)
    .onChange(of: step) { doctor = nil; error = nil }
    .task {
      // review/screenshots: demo opens S7 filled in, as if the user had typed it
      if store.demo != nil {
        draft = Demo.config(["macbook"]); draft.forwardPorts = [20128]
        if step == .workers { await store.sshTest("macbook-lan") }
        if step == .data || step == .done { await check() }
      }
    }
  }

  var title: LocalizedStringKey {
    switch step {
    case .role: "Which Mac is this?"
    case .workers: "Workers"
    case .data: "Data folder"
    case .ports: "Forwarded ports"
    case .done: "Check and save"
    }
  }
  var lead: LocalizedStringKey {
    switch step {
    case .role: "The host is the Mac you work on. It sends heavy jobs to the workers and takes them back when a worker leaves."
    case .workers: "One block per worker. Each alias is a Host in ~/.ssh/config with key login. The LAN alias is required and must pass Test."
    case .data: "Jobs only run from inside this folder, so results always land on the drive you choose. Workers need the same path."
    case .ports: "Optional. Ports on this Mac that jobs on a worker should reach as 127.0.0.1, for example a local model proxy."
    case .done: "Sidekick saves the config, then runs `sidekick doctor`. Anything that fails comes with one fix."
    }
  }

  @ViewBuilder func content(_ t: T) -> some View {
    switch step {
    case .role:
      Section {   // no label: the step title asks the question; vertical in both languages (review T6 B-4)
        Picker("This Mac is", selection: $draft.role) {
          Text("Host").tag("host")
          Text("Worker").tag("worker")
        }
        // segmented, not radio: the unselected radio ring is 1.24:1 and cannot be restyled; a segment is named by its text
        // (WCAG 1.4.11 needs no outline then) and the selected one carries the accent fill
        .pickerStyle(.segmented).labelsHidden()
        Text(draft.role == "host" ? "Sends jobs to workers." : "Runs jobs from a host.").font(.system(size: 12)).foregroundStyle(t.text2)
      }
    case .workers:
      ForEach(Array((draft.workers ?? []).enumerated()), id: \.element.id) { i, w in
        Section {
          WorkerFields(w: Binding(get: { draft.workers![i] }, set: { draft.workers![i] = $0 }), t: t, example: i == 0 ? "macbook" : "studio")
        } header: {
          HStack {
            Text(verbatim: w.name.isEmpty ? String(localized: "Worker \(i + 1)") : w.name).foregroundStyle(t.text)
            Spacer()
            if (draft.workers?.count ?? 0) > 1 {
              Button(role: .destructive) { draft.workers?.remove(at: i) } label: { Text("Remove") }.buttonStyle(.borderless).foregroundStyle(t.text2)
            }
          }
        }
        .id(w.id)
      }
      Section { Button("Add another worker") { draft.workers?.append(Config.Worker()) } }
    case .data:
      Section {
        LabeledContent("Data folder") {
          HStack {
            TextField("Data folder", text: $draft.dataRoot, prompt: Text(verbatim: "/Volumes/Work")).labelsHidden().font(mono(13))
            Button("Choose…") {
              let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
              if p.runModal() == .OK, let u = p.url { draft.dataRoot = u.path }
            }
          }
        }
        if draft.role == "host" {
          TextField("Shared drive (SMB)", text: Binding(get: { draft.share?.url ?? "" }, set: { draft.share = .init(url: $0) }),
                    prompt: Text(verbatim: "smb://my-host.local/Work")).font(mono(13)).accessibilityLabel(Text("Shared drive (SMB)"))
        }
        testRow(t, label: "Test folder")
      }
      checks(t, only: { $0.target == "host" && $0.check.hasPrefix("dataRoot") })
    case .ports:
      Section {
        ListField(title: "Forwarded ports", prompt: "20128", value: $draft.forwardPorts, parse: ports,
                  format: { ($0 ?? []).map(String.init).joined(separator: ", ") }).font(mono(13))
        if !(draft.forwardPorts ?? []).isEmpty { testRow(t, label: "Test ports") }
      } footer: { Text("A port that fails here usually needs its tunnel started; the last step shows the command.").foregroundStyle(t.text2) }
      checks(t, only: { $0.check.hasPrefix("port ") || $0.check == "remote login" })
    case .done:
      if testing && doctor == nil {
        Section { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Running sidekick doctor…").foregroundStyle(t.text2) } }
      }
      checks(t, only: { _ in true })
      if let d = doctor {
        Section {
          // "ready" only once the file is written (review T6 A-4)
          Text(d.ok ? (saved ? "Everything passed. Sidekick is ready." : "Everything passed. Save to finish.") : saved ? "Saved. Fix the items marked above, then check again." : "Fix the items marked above, or save now and fix them later.")
            .font(.system(size: 13, weight: .medium)).foregroundStyle(d.ok ? t.text : t.text2)
        }
      }
    }
  }

  @ViewBuilder func testRow(_ t: T, label: LocalizedStringKey) -> some View {
    HStack {
      Button(label) { Task { await check() } }.disabled(testing || draft.dataRoot.isEmpty)
      if testing { ProgressView().controlSize(.small) }
    }
  }
  @ViewBuilder func checks(_ t: T, only: @escaping (DoctorCheck) -> Bool) -> some View {
    if let d = doctor {
      let rows = d.checks.filter(only)
      if !rows.isEmpty {
        Section {
          ForEach(rows) { c in
            VStack(alignment: .leading, spacing: 4) {
              HStack(spacing: 6) {
                let w = c.warn == true   // passes, but has a fix (no VPN path yet)
                Image(systemName: w ? "exclamationmark.triangle.fill" : c.ok ? "checkmark.circle.fill" : "xmark.octagon.fill").foregroundStyle(w ? t.warn : c.ok ? t.text2 : t.fail).accessibilityHidden(true)
                // check names are CLI ids, so mono; a long path stays on one line, cut in the middle (review T6 B-11)
                Text(verbatim: c.target == "host" ? c.check : "\(c.target): \(c.check)").font(mono(12)).foregroundStyle(t.text)
                  .lineLimit(1).truncationMode(.middle).help(c.check)
                Spacer()
                Text(w ? "Warning" : c.ok ? "OK" : "Failed").font(.system(size: 12, weight: .medium)).foregroundStyle(w ? t.warn : c.ok ? t.text2 : t.fail)
              }
              if let f = c.fix { FixLine(fix: f, t: t) }
            }
            .accessibilityElement(children: .combine)
          }
        } header: { Text("sidekick doctor").foregroundStyle(t.text) }
      }
    }
  }

  /// One line next to Continue when it is off, so the user knows what is missing.
  var blocker: LocalizedStringKey? {
    guard !canContinue else { return nil }
    switch step {
    case .workers:
      let ws = draft.workers ?? []
      let names = ws.map { $0.name.trimmingCharacters(in: .whitespaces) }
      if names.contains(where: { !validName($0) }) || Set(names).count != names.count { return "Give every worker its own name first." }
      return ws.first { store.sshResults[$0.lan.trimmingCharacters(in: .whitespaces)]?.ok != true }.map { "Test the LAN alias of \($0.name) first." }
    case .data: return "Test the folder first."
    default: return nil
    }
  }
  /// Continue needs the step's test to be green (DBD v1 §5 S7); ports are optional.
  var canContinue: Bool {
    switch step {
    case .role: return true
    case .workers:
      let ws = draft.workers ?? []
      let names = ws.map { $0.name.trimmingCharacters(in: .whitespaces) }
      return !ws.isEmpty && Set(names).count == names.count && ws.allSatisfy {
        validName($0.name.trimmingCharacters(in: .whitespaces)) && store.sshResults[$0.lan.trimmingCharacters(in: .whitespaces)]?.ok == true
      }
    case .data: return doctor?.checks.contains { $0.target == "host" && $0.check.hasPrefix("dataRoot") && $0.ok } == true
    case .ports, .done: return true
    }
  }
  func go(_ d: Int) {
    let i = index + d
    guard steps.indices.contains(i) else { return }
    step = steps[i]
    if step == .done { Task { await check() } }
  }
  func check() async {
    testing = true; error = nil; defer { testing = false }
    do { doctor = try await store.doctor(saved ? nil : finalDraft) } catch { self.error = error.localizedDescription }
  }
  var finalDraft: Config { var c = draft; if c.role != "host" { c.workers = nil; c.share = nil }; return c }
  func saveAndCheck() async {
    testing = true; error = nil
    do { try await store.save(finalDraft); saved = true; doctor = nil } catch { self.error = error.localizedDescription; testing = false; return }
    testing = false
    await check()
    AccessibilityNotification.Announcement(doctor?.ok == true ? String(localized: "Sidekick is ready") : String(localized: "Saved. Some checks failed.")).post()
  }
}
