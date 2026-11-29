// Copied verbatim from the designer's final glyph v4 source; rr() lives in Theme.swift. Geometry changes go through the designer.
// Sidekick v4 final, 22×16 pt. Black + alpha; tint belongs to macOS.
// Reusable view only. Compile with main.swift to render the asset package.
import SwiftUI
import AppKit

enum GLink: String, CaseIterable { case tb, other, off, down }
let lw: CGFloat = 1.5
let mini = CGRect(x: 0, y: 11, width: 7, height: 5)
let led = CGRect(x: 5, y: 13, width: 1, height: 1)
let screen = CGRect(x: 13, y: 0, width: 7, height: 5)
let base = CGRect(x: 11, y: 5, width: 11, height: lw)
let yD: CGFloat = 16 - lw / 2, xR = base.minX + lw / 2, yTop = base.maxY - 0.5
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
let solid = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .miter)
func line(_ p: [CGPoint]) -> Path { Path { $0.addLines(p) } }
func dots(_ c: [CGPoint]) -> Path { Path { p in for q in c { p.move(to: q); p.addLine(to: q) } } }
let dotStyle = StrokeStyle(lineWidth: 2, lineCap: .round)
let dotPts = [P(9, 15), P(12, 15), P(12, 12), P(12, 9)]
// Only visual delta from v4: 2 pt slash instead of 1.5 pt; trim its end 0.25 pt to stay inside the 16 pt frame.
let downSlash = StrokeStyle(lineWidth: 2, lineCap: .round)
// R1 (29-11, real 1x menu bar): stopped ends shortened so 1 clear px separates them from the slash (was 0 px).
let downEndH = P(7.5, yD), downEndV = P(xR, 9)
func strokes(_ k: GLink) -> [(Path, StrokeStyle)] {
  switch k {
  case .off: return []
  case .tb: return [(line([P(6, yD), P(xR, yD), P(xR, yTop)]), solid)]
  case .other: return [(dots(dotPts), dotStyle)]
  case .down:
    return [(line([P(6, yD), downEndH]), solid), (line([P(xR, yTop), downEndV]), solid), (line([P(9.75, 12.25), P(12.5, 15)]), downSlash)]
  }
}
// Worker-count badge, 7-segment style on whole/half points. App supports 2–3 workers.
// ponytail: only digits 2 and 3; add more digits when the app allows >3 workers.
func two(_ o: CGPoint) -> Path {
  let x = o.x, y = o.y, r: CGFloat = 1
  var p = Path()
  p.move(to: P(x, y + 0.5)); p.addLine(to: P(x + 3.5 - r, y + 0.5))
  p.addArc(center: P(x + 3.5 - r, y + 0.5 + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
  p.addLine(to: P(x + 0.5, y + 2.5)); p.addLine(to: P(x + 0.5, y + 4.5)); p.addLine(to: P(x + 3.5, y + 4.5)); return p
}
func three(_ o: CGPoint) -> Path {
  let x = o.x, y = o.y, r: CGFloat = 1
  var p = Path()
  p.move(to: P(x, y + 0.5)); p.addLine(to: P(x + 3.5 - r, y + 0.5))
  p.addArc(center: P(x + 3.5 - r, y + 0.5 + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
  p.addLine(to: P(x + 1, y + 2.5))
  p.move(to: P(x + 3.5 - r, y + 2.5))
  p.addArc(center: P(x + 3.5 - r, y + 2.5 + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
  p.addLine(to: P(x, y + 4.5)); return p
}
let badgeAt = CGPoint(x: 18, y: 11)
struct Glyph: View { let k: GLink; var count = 1; var color: Color = .black   // count 2–3 draws the badge
  var body: some View {
    Canvas { g, _ in
      let sh = GraphicsContext.Shading.color(color)
      g.drawLayer { m in m.fill(rr(mini, 1), with: sh); m.blendMode = .clear; m.fill(Path(led), with: sh) }
      let lap = k == .off ? GraphicsContext.Shading.color(color.opacity(0.4)) : sh
      g.stroke(rr(screen.insetBy(dx: lw / 2, dy: lw / 2), 0.5), with: lap, lineWidth: lw)
      g.fill(rr(base, lw / 2), with: lap)
      for (p, st) in strokes(k) { g.stroke(p, with: sh, style: st) }
      if count >= 2 { g.stroke(count == 2 ? two(badgeAt) : three(badgeAt), with: sh, style: StrokeStyle(lineWidth: 1, lineCap: .butt, lineJoin: .round)) }
    }.frame(width: 22, height: 16)
  }
}
