// Logs every VoiceOver announcement an app posts (AXAnnouncementRequested), one line each: axannounce <pid> <seconds>
import ApplicationServices
let pid = pid_t(CommandLine.arguments[1])!, secs = Double(CommandLine.arguments[2]) ?? 90
guard AXIsProcessTrusted() else { print("not trusted for accessibility"); exit(2) }
var obs: AXObserver?
AXObserverCreateWithInfoCallback(pid, { _, _, _, info, _ in
  let d = info as? [String: Any] ?? [:]
  print("\(Date().formatted(date: .omitted, time: .standard)) ANNOUNCE \(d["AXAnnouncementKey"] ?? d)"); fflush(stdout)
}, &obs)
AXObserverAddNotification(obs!, AXUIElementCreateApplication(pid), "AXAnnouncementRequested" as CFString, nil)
CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(obs!), .defaultMode)
print("listening pid \(pid)"); fflush(stdout)
CFRunLoopRunInMode(.defaultMode, secs, false)
