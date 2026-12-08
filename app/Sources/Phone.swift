// T104 (PRD U126, DBD D-45): Settings > Phone page row + "Open on phone" sheet with a QR of the tailnet address.
import SwiftUI
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision

/// `sidekick web url --json` (BSD §12.5). The app never runs `tailscale serve` itself: it shows the command.
struct PhonePage: Decodable, Equatable {
  enum State: String, Decodable { case ready, off, down, notailscale }
  let state: State, url: String?, port: Int, command: String
}

/// D-45c: CoreImage QR, correction M, ink #1A1D23 on white, one pixel per module (scaled without interpolation).
func qrImage(_ s: String) -> NSImage? {
  let f = CIFilter.qrCodeGenerator(); f.message = Data(s.utf8); f.correctionLevel = "M"
  let c = CIFilter.falseColor(); c.inputImage = f.outputImage
  c.color0 = CIColor(red: 0x1A / 255.0, green: 0x1D / 255.0, blue: 0x23 / 255.0); c.color1 = CIColor(red: 1, green: 1, blue: 1)
  guard let img = c.outputImage, let cg = CIContext().createCGImage(img, from: img.extent) else { return nil }
  return NSImage(cgImage: cg, size: img.extent.size)
}
/// Selftest only: the QR must read back as the address it carries.
func qrRead(_ i: NSImage) -> String? {
  guard let cg = i.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
  // CoreImage leaves one module of quiet zone; scanners want four, so pad and scale up before reading.
  let n = cg.width, side = (n + 8) * 8
  guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return nil }
  ctx.setFillColor(gray: 1, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
  ctx.interpolationQuality = .none; ctx.draw(cg, in: CGRect(x: 32, y: 32, width: n * 8, height: n * 8))
  guard let big = ctx.makeImage() else { return nil }
  let r = VNDetectBarcodesRequest(); r.symbologies = [.qr]
  try? VNImageRequestHandler(cgImage: big).perform([r])
  return r.results?.first?.payloadStringValue
}

extension Store {
  /// Reads the draft like `doctor`, so a port typed but not saved yet is the one checked.
  func phonePage(_ draft: Config) async -> PhonePage? {
    if demo != nil {
      try? await Task.sleep(for: .milliseconds(300))
      let st = PhonePage.State(rawValue: UserDefaults.standard.string(forKey: "demoPhone") ?? "") ?? .ready
      return PhonePage(state: st, url: st == .ready || st == .down ? "https://mac-mini.tailnet-contoh.ts.net:8765" : nil, port: 8765,
                       command: "tailscale serve --bg --https=8765 http://127.0.0.1:8765")
    }
    let f = FileManager.default.temporaryDirectory.appending(path: "sidekick-draft-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: f) }
    guard (try? draft.encoded().write(to: f)) != nil else { return nil }
    return try? decode(PhonePage.self, try await cli(["web", "url", "--json"], env: ["SIDEKICK_CONFIG": f.path]))
  }
}

/// Address or command, selectable mono text + its own copy button (FixLine pattern: checkmark and "Copied" for 1.5 s).
/// Not a TextField: no input border, so it never reads as a field to fill in.
struct CopyBox: View {
  let v: String, label: LocalizedStringKey, t: T
  var below = false
  @State private var copied = false
  var body: some View {
    let one = below && !v.contains(" ")
    let txt = Text(verbatim: v).font(mono(12)).foregroundStyle(t.text).textSelection(.enabled)
      .lineLimit(one ? 1 : nil).minimumScaleFactor(one ? 0.75 : 1).fixedSize(horizontal: false, vertical: !one)
      .frame(maxWidth: .infinity, alignment: .leading)
    let b = Button {
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(v, forType: .string)
      copied = true; AccessibilityNotification.Announcement(String(localized: "Copied")).post()
      Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
    } label: { Label(label, systemImage: copied ? "checkmark" : "doc.on.doc").font(.system(size: 13)) }.fixedSize()
    Group { if below { VStack(alignment: .trailing, spacing: 8) { txt; b } } else { HStack(spacing: 10) { txt; b } } }
      .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 8)
      .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(t.canvas))
  }
}

/// D-45b: read on open and on Check again; order no Tailscale → serve off → report stopped → ready.
struct PhoneSheet: View {
  let draft: Config
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var scheme
  @State private var page: PhonePage?
  @State private var reading = true
  @State private var installing = false

  var body: some View {
    let t = T(scheme)
    VStack(alignment: .leading, spacing: 0) {
      Text("Open the board on your phone").font(.system(size: 17, weight: .semibold)).foregroundStyle(t.text)
      Text("For a phone signed in to the same Tailscale account as this Mac.")
        .font(.system(size: 13)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
      if reading && page == nil {
        ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(.vertical, 24)
        HStack { Spacer(); Button("Close") { dismiss() }.keyboardShortcut(.cancelAction) }
      } else if let p = page, p.state == .ready, let u = p.url {
        ready(t, u)
      } else if let p = page, p.state == .off {
        Text("The phone address isn't on yet. Run this once in Terminal on this Mac:")
          .font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true).padding(.top, 18).padding(.bottom, 10)
        CopyBox(v: p.command, label: "Copy command", t: t, below: true)
        Text("The first time, Tailscale may print a link to turn on HTTPS for your tailnet. Approve it, then run the command again.")
          .font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
        buttons { Button("Check again") { check() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(reading) }
      } else if let p = page, p.state == .down {
        warnLine(t, "Background report stopped.")
        Text("The phone page only answers while the background report runs. Install it, then check again.")
          .font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        buttons {
          Button("Install background report") {
            installing = true
            Task { _ = try? await cli(["watch", "install"]); installing = false; check() }
          }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(installing || store.demo != nil)
        }
      } else {
        // notailscale, or the CLI could not answer: both mean nothing on this Mac serves the tailnet address
        warnLine(t, "Tailscale isn't running on this Mac.")
        Text("Open the Tailscale app and sign in, then check again. No Tailscale yet? Get it from tailscale.com/download.")
          .font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        buttons { Button("Check again") { check() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(reading) }
      }
    }
    .padding(20).frame(width: 520, alignment: .leading).background(t.surface)
    .task { check() }
  }

  func check() { reading = true; Task { page = await store.phonePage(draft); reading = false } }

  @ViewBuilder func ready(_ t: T, _ u: String) -> some View {
    HStack(alignment: .top, spacing: 18) {
      if let q = qrImage(u) {
        // 5 pt per module; the tile adds 3 modules to CoreImage's 1 for a 4-module quiet zone. White in both themes.
        Image(nsImage: q).interpolation(.none).resizable().frame(width: q.size.width * 5, height: q.size.height * 5)
          .padding(15).background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white))
          .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(t.dark ? .clear : t.line, lineWidth: 1))
          .accessibilityElement().accessibilityAddTraits(.isImage).accessibilityLabel(Text("QR code for the phone page: \(u)"))
      }
      VStack(alignment: .leading, spacing: 10) {
        step(t, 1, "Turn on Tailscale on the phone, same account.")
        step(t, 2, "Point the Camera at this code and tap the link.")
        if draft.web?.login == true { step(t, 3, "Sign in with this Mac's account name and password.") }
        else {
          Text("Sign-in is off, so the page is read only. To answer cards from the phone, turn on \"Sign in on the web page\" in this section.")
            .font(.system(size: 12)).foregroundStyle(t.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
        }
      }
    }.padding(.top, 18)
    Text("Or type this address in Safari or Chrome").font(.system(size: 12, weight: .medium)).foregroundStyle(t.text2).padding(.top, 16).padding(.bottom, 6)
    CopyBox(v: u, label: "Copy address", t: t)
    HStack { Spacer(); Button("Done") { dismiss() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }.padding(.top, 20)
      .onExitCommand { dismiss() }
  }
  func step(_ t: T, _ n: Int, _ s: LocalizedStringKey) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(verbatim: "\(n)").font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(t.text2).frame(width: 12, alignment: .leading)
      Text(s).font(.system(size: 13)).foregroundStyle(t.text).fixedSize(horizontal: false, vertical: true)
    }
  }
  func warnLine(_ t: T, _ s: LocalizedStringKey) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: "exclamationmark.triangle").font(.system(size: 13, weight: .medium)).foregroundStyle(t.warn).accessibilityHidden(true)
      Text(s).font(.system(size: 13, weight: .medium)).foregroundStyle(t.warn)
    }.padding(.top, 18)
  }
  func buttons<B: View>(@ViewBuilder _ main: () -> B) -> some View {
    HStack(spacing: 8) { Spacer(); Button("Close") { dismiss() }.keyboardShortcut(.cancelAction); main() }.padding(.top, 20)
  }
}

/// D-45a: the Phone page row under the web page port, in place of the old `tailscale serve` FixLine.
struct PhoneRow: View {
  let draft: Config, t: T
  @Environment(Store.self) private var store
  @State private var page: PhonePage?
  @State private var showing = false
  var body: some View {
    HStack(alignment: .center, spacing: 20) {
      VStack(alignment: .leading, spacing: 3) {
        Text("Phone page").font(.system(size: 13)).foregroundStyle(t.text)
        Group {
          switch page?.state {
          case .ready?, .down?: if let u = page?.url { Text("On your tailnet: \(u)") }
          case .off?: Text("Not on your tailnet yet.")
          case .notailscale?: Text("Tailscale isn't running on this Mac.")
          case nil: Text(verbatim: " ")
          }
        }.font(.system(size: 12)).foregroundStyle(t.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
      Button { showing = true } label: { Label("Open on phone", systemImage: "qrcode").font(.system(size: 13)) }
    }
    // re-read when the port changes or the sheet closes
    .task(id: "\(draft.web?.port ?? 0)-\(showing)") { if !showing { page = await store.phonePage(draft) } }
    .sheet(isPresented: $showing) { PhoneSheet(draft: draft).environment(store) }
  }
}
