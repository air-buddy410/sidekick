import SwiftUI
import AppKit

// Token v2 "Tinta & Petrol" + perubahan v3 (DBD §4). Semua pasangan teks dicek contrast-check.py >= 4.5:1.
func hex(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
struct T {
  let dark: Bool
  init(_ s: ColorScheme) { dark = s == .dark }
  var canvas: Color   { dark ? hex(0x15171C) : hex(0xF3F0E8) }
  var surface: Color  { dark ? hex(0x1D2026) : hex(0xFBF9F4) }
  var raised: Color   { dark ? hex(0x2A2E36) : hex(0xEAE6DC) }
  var line: Color     { dark ? hex(0x2A2E36) : hex(0xDED9CD) }
  var text: Color     { dark ? hex(0xECE8DF) : hex(0x1A1D23) }
  var text2: Color    { dark ? hex(0x9BA1AC) : hex(0x5C6270) }
  var accent: Color   { dark ? hex(0x79B7B2) : hex(0x2B6B66) }
  var onAccent: Color { dark ? hex(0x0F1A19) : hex(0xFFFFFF) }
  var warn: Color     { dark ? hex(0xF0A04B) : hex(0xA34A00) }
  var fail: Color     { dark ? hex(0xFF7A6B) : hex(0xC2261B) }
  var ok: Color       { dark ? hex(0x7FD08A) : hex(0x1E6B34) }   // K30 quota bands; values = D-38
  var caution: Color  { dark ? hex(0xE5C453) : hex(0x876000) }   // D-38 final (design review B-1)
  var cautionFill: Color { dark ? hex(0xE5C453) : hex(0xA27A00) }   // bar fill only; non-text, >= 3:1
  var failBg: Color   { dark ? hex(0x3A2121) : hex(0xF8E8E3) }
}
/// K30 (TRD U91): colour band of one quota window from what is left, as shown (rounded), like 9router: >70 ok, 30-70 caution, <30 fail.
enum Band { case ok, caution, fail }
func band(_ left: Double) -> Band { let n = max(0, Int(left.rounded())); return n > 70 ? .ok : n >= 30 ? .caution : .fail }
extension T { func color(_ b: Band) -> Color { switch b { case .ok: ok; case .caution: caution; case .fail: fail } } }
/// WCAG 2.x contrast of two opaque sRGB tokens (selftest AC78).
func contrast(_ a: Color, _ b: Color) -> Double {
  func lum(_ c: Color) -> Double {
    let n = NSColor(c).usingColorSpace(.sRGB)!
    func ch(_ v: CGFloat) -> Double { let v = Double(v); return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * ch(n.redComponent) + 0.7152 * ch(n.greenComponent) + 0.0722 * ch(n.blueComponent)
  }
  let x = lum(a), y = lum(b)
  return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}
// Native controls (Table selection, borderedProminent) use AccentColor from Assets: light #2B6B66, dark #2F7772.
// Dark is darker than the token #79B7B2 because the system draws white text on it (white on #79B7B2 = 2.28:1, on #2F7772 = 5.25:1).
// Focus rings use the token `accent`, not AccentColor (dark AccentColor on failBg = 2.82:1, review v3 S2-d).

/// Switch with a visible off track (DBD §4): native Toggle leaves the off track near the surface colour (1.01:1).
/// Off = text2 at 75 % light / 70 % dark (≥ 3:1 to surface), on = AccentColor (white knob on dark token accent = 2.28:1). Still a Toggle, so AX stays a checkbox.
struct Switch: ToggleStyle {
  let t: T, big: Bool
  @Environment(\.isEnabled) private var enabled
  func makeBody(configuration c: Configuration) -> some View {
    let w: CGFloat = big ? 38 : 26, h: CGFloat = big ? 22 : 15
    Capsule()
      .fill(c.isOn ? Color.accentColor : t.text2.opacity(t.dark ? 0.70 : 0.75))
      .overlay(alignment: c.isOn ? .trailing : .leading) {
        Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 0.5, y: 0.5).padding(1.5)
      }
      .frame(width: w, height: h)
      .opacity(enabled ? 1 : 0.5)
      .contentShape(Capsule())
      .onTapGesture { c.isOn.toggle() }
      .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
  }
}

func mono(_ n: CGFloat) -> Font { .system(size: n, design: .monospaced) }

// MARK: line language (DBD §3): style = path, colour = state, gap = not connected
enum Link: Equatable { case cable, lan, wifi, vpn }
enum Up: Equatable { case up, off, down }
enum Dev { case mini, laptop, studio
  init(_ kind: String?) {
    let k = (kind ?? "").lowercased()
    self = k.contains("studio") ? .studio : k.contains("mini") ? .mini : .laptop
  }
}

func rr(_ r: CGRect, _ c: CGFloat) -> Path { Path(roundedRect: r, cornerRadius: c, style: .continuous) }

func drawDev(_ g: inout GraphicsContext, _ d: Dev, _ r: CGRect, _ t: T, lit: Bool, dim: Bool, lw: CGFloat) {
  let ink = GraphicsContext.Shading.color(dim ? t.text2 : t.text), face = GraphicsContext.Shading.color(t.raised)
  let x = r.minX, y = r.minY, w = r.width, h = r.height, st = StrokeStyle(lineWidth: lw)
  switch d {
  case .mini:
    let b = CGRect(x: x + w * 0.04, y: y + h * 0.86 - w * 0.92 / 2.5, width: w * 0.92, height: w * 0.92 / 2.5)
    g.fill(rr(b, h * 0.09), with: face); g.stroke(rr(b, h * 0.09), with: ink, style: st)
    g.fill(Path(ellipseIn: CGRect(x: b.minX + w * 0.1, y: b.midY - lw * 1.1, width: lw * 2.2, height: lw * 2.2)), with: .color(lit ? t.accent : t.text2))
  case .laptop:
    let lid = CGRect(x: x + w * 0.13, y: y + h * 0.04, width: w * 0.74, height: h * 0.68)
    g.fill(rr(lid, h * 0.06), with: face); g.stroke(rr(lid, h * 0.06), with: ink, style: st)
    if lit { g.fill(rr(lid.insetBy(dx: lw * 2.5, dy: lw * 2.5), h * 0.03), with: .color(t.accent.opacity(0.30))) }
    let base = CGRect(x: x, y: lid.maxY, width: w, height: max(lw * 2, h * 0.1))
    g.fill(rr(base, base.height / 2), with: ink)
  case .studio:
    let b = CGRect(x: x + w * 0.18, y: y + h * 0.3, width: w * 0.64, height: h * 0.56)
    g.fill(rr(b, h * 0.1), with: face); g.stroke(rr(b, h * 0.1), with: ink, style: st)
    for i in 0..<2 { g.fill(Path(ellipseIn: CGRect(x: b.minX + w * 0.07 + CGFloat(i) * lw * 3.4, y: b.maxY - h * 0.2, width: lw * 1.8, height: lw * 1.8)), with: .color(t.text2)) }
    g.fill(Path(ellipseIn: CGRect(x: b.maxX - w * 0.12, y: b.maxY - h * 0.2, width: lw * 1.8, height: lw * 1.8)), with: .color(lit ? t.accent : t.text2))
  }
}
/// Line origins spread along the host's right side so lines never stack on one point.
func outAnchor(_ r: CGRect, _ i: Int, _ n: Int) -> CGPoint {
  let bh = r.width * 0.92 / 2.5, top = r.minY + r.height * 0.86 - bh
  let f: CGFloat = n == 1 ? 0.5 : 0.25 + 0.5 * CGFloat(i) / CGFloat(n - 1)
  return CGPoint(x: r.minX + r.width * 0.96, y: top + bh * f)
}
func inAnchor(_ d: Dev, _ r: CGRect) -> CGPoint {
  switch d {
  case .mini: CGPoint(x: r.minX + r.width * 0.04, y: r.minY + r.height * 0.7)
  case .laptop: CGPoint(x: r.minX, y: r.minY + r.height * 0.77)
  case .studio: CGPoint(x: r.minX + r.width * 0.18, y: r.minY + r.height * 0.7)
  }
}
func drawLink(_ g: inout GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ link: Link, _ up: Up, _ t: T, lw: CGFloat, locked: Bool = false) {
  var p = Path(); p.move(to: a); let dx = max(20, (b.x - a.x) * 0.55)
  p.addCurve(to: b, control1: CGPoint(x: a.x + dx, y: a.y), control2: CGPoint(x: b.x - dx, y: b.y))
  // locked = waiting for its password, not lost: warn like the lock and its text; the gap stays (review D B-3)
  let col: Color = up == .up ? t.accent : locked ? t.warn : (up == .down ? t.fail : t.text2)
  var st = StrokeStyle(lineWidth: lw, lineCap: .butt)
  switch link {
  case .cable: break
  case .lan: st.dash = [lw * 3.2, lw * 1.6]
  case .wifi: st.lineCap = .round; st.dash = [0.01, lw * 2.1]
  case .vpn: st.dash = [lw * 4.5, lw * 1.6, lw * 0.9, lw * 1.6]
  }
  if up == .up { g.stroke(p, with: .color(col), style: st) }
  else { g.stroke(p.trimmedPath(from: 0, to: 0.42), with: .color(col), style: st); g.stroke(p.trimmedPath(from: 0.58, to: 1), with: .color(col), style: st) }
  for (pt, dir) in [(a, 1.0), (b, -1.0)] {
    let pw = lw * 2.2, ph = lw * 3.4
    g.fill(rr(CGRect(x: pt.x + CGFloat(dir) * pw * 0.3 - pw / 2, y: pt.y - ph / 2, width: pw, height: ph), lw * 0.6), with: .color(col))
  }
}

// MARK: S1 glyph v4 (final 29-11), geometry in MenuBarGlyph.swift. 1 worker: its own link state;
// 2–3: down wins, then TB, then dots, else off, plus a count badge (handoff glyph-final §Pemetaan).
func menuBarState(_ ws: [Worker]) -> (GLink, Int) {
  let ks: [GLink] = ws.map { w in
    switch w.up { case .off: .off; case .down: .down; case .up: w.path == "cable" ? .tb : .other }  // unknown path = other
  }
  guard let k = [GLink.down, .tb, .other].first(where: ks.contains) ?? ks.first else { return (.tb, 1) }  // no workers: as before
  return (k, min(ks.count, 3))
}
@MainActor func menuBarImage(_ k: GLink, count: Int, dim: Bool, problem: Bool, label: String) -> NSImage {
  // Two bitmap reps at 22×16 pt (README integration notes); black + alpha, macOS tints a template.
  let mask = NSImage(size: NSSize(width: 22, height: 16))
  for scale: CGFloat in [1, 2] {
    let r = ImageRenderer(content: Glyph(k: k, count: count, color: .black.opacity(dim ? 0.45 : 1))); r.scale = scale
    guard let cg = r.cgImage else { continue }
    let rep = NSBitmapImageRep(cgImage: cg); rep.size = mask.size; mask.addRepresentation(rep)
  }
  mask.isTemplate = true
  guard problem else { mask.accessibilityDescription = label; return mask }
  // With "!" the image is not a template, so tint the mask with labelColor at draw time; only "!" is coloured (DBD §5 S1).
  let img = NSImage(size: NSSize(width: 29, height: 16), flipped: false) { _ in
    let r = NSRect(x: 0, y: 0, width: 22, height: 16)
    mask.draw(in: r); NSColor.labelColor.set(); r.fill(using: .sourceIn)
    let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .bold), .foregroundColor: NSColor.systemRed]
    NSAttributedString(string: "!", attributes: a).draw(at: NSPoint(x: 24, y: 0))
    return true
  }
  img.accessibilityDescription = label
  return img
}

// MARK: formatting
/// Running time in words so it is never read as a start time (DBD §4): "3 min 12 s" / "3 mnt 12 dtk".
func fmtDur(_ sec: Int) -> String {
  let h = sec / 3600, m = sec / 60 % 60, s = sec % 60
  if h > 0 { return String(localized: "\(h) h \(m) min") }
  if m > 0 { return String(localized: "\(m) min \(s) s") }
  return String(localized: "\(s) s")
}
/// 3 significant digits, at most 1 decimal (12.4 GB · 318 GB · 1.2 TB, review v3 S3-b), decimal units like Finder.
func bytesParts(_ b: Int64?) -> (String, String)? {
  guard let b else { return nil }
  var v = Double(b), i = 0
  let units = ["B", "kB", "MB", "GB", "TB", "PB"]
  while v >= 999.5, i < units.count - 1 { v /= 1000; i += 1 }  // 999.6 GB reads as 1 TB, never "1,000 GB"
  return (v.formatted(.number.precision(.fractionLength(0...(v < 99.95 ? 1 : 0)))), units[i])
}
func fmtBytes(_ b: Int64?) -> String? { bytesParts(b).map { "\($0.0) \($0.1)" } }
func hm(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

/// Folder relative to the data root so the column stays readable.
func shortDir(_ p: String, root: String?) -> String {
  if let r = root, p.hasPrefix(r + "/") { return String(p.dropFirst(r.count + 1)) }
  let parts = p.split(separator: "/")
  if p.hasPrefix("/Volumes/"), parts.count > 2 { return parts.dropFirst(2).joined(separator: "/") }
  return p
}
