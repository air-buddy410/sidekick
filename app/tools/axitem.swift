// Posisi item menu bar Sidekick (x y w h); argumen kedua "press" = klik lewat AX.
import ApplicationServices
let pid = pid_t(CommandLine.arguments[1])!
var v: CFTypeRef?, kids: CFTypeRef?
AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), "AXExtrasMenuBar" as CFString, &v)
guard let bar = v else { exit(1) }
AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &kids)
guard let k = (kids as? [AXUIElement])?.first else { exit(1) }
var p: CFTypeRef?, s: CFTypeRef?, d: CFTypeRef?
AXUIElementCopyAttributeValue(k, kAXPositionAttribute as CFString, &p)
AXUIElementCopyAttributeValue(k, kAXSizeAttribute as CFString, &s)
AXUIElementCopyAttributeValue(k, kAXDescriptionAttribute as CFString, &d)
var pt = CGPoint.zero, sz = CGSize.zero
AXValueGetValue(p as! AXValue, .cgPoint, &pt); AXValueGetValue(s as! AXValue, .cgSize, &sz)
print(Int(pt.x), Int(pt.y), Int(sz.width), Int(sz.height), d as? String ?? "")
if CommandLine.arguments.count > 2 { AXUIElementPerformAction(k, kAXPressAction as CFString) }
