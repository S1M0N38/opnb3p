// axctl — read and drive the running app through the Accessibility API.
//
// Selectors are what make this stable: `id:`, `label:`, `label~:`, `role:`, `text:`,
// comma-separated for AND. Never address a control by its position in the tree — the
// tree changes every time a row is added.
//
//   swift tools/axctl.swift tree [--depth N] [--actions] [--json]
//   swift tools/axctl.swift find   <selector>
//   swift tools/axctl.swift press  <selector>
//   swift tools/axctl.swift click  <selector>     (posted to the app, cursor never moves)
//   swift tools/axctl.swift set    <selector> <AXAttr> <value>
//   swift tools/axctl.swift focus  <selector>
//   swift tools/axctl.swift read   <selector>
//   swift tools/axctl.swift wait   <selector> [--value V] [--gone] [--timeout 5]
//   swift tools/axctl.swift shot   <out.png>
//
// `--pid` (or AXCTL_PID / AXCTL_APP) picks the process; the default is the app name.
import AppKit
import ApplicationServices
import Foundation

// MARK: - process

func resolvePid(_ spec: String?) -> pid_t {
    if let spec, let n = Int32(spec), n > 0 { return n }
    let needle = (spec ?? ProcessInfo.processInfo.environment["AXCTL_APP"] ?? "NordBuds").lowercased()
    for app in NSWorkspace.shared.runningApplications {
        let name = (app.localizedName ?? "").lowercased()
        let bundle = (app.bundleIdentifier ?? "").lowercased()
        if name == needle || bundle.hasSuffix(needle) || name.contains(needle) {
            return app.processIdentifier
        }
    }
    return 0
}

// MARK: - attributes

func attr(_ el: AXUIElement, _ key: String) -> AnyObject? {
    var value: AnyObject?
    guard AXUIElementCopyAttributeValue(el, key as CFString, &value) == .success else { return nil }
    return value
}

func text(_ el: AXUIElement, _ key: String) -> String? {
    guard let value = attr(el, key) else { return nil }
    if let s = value as? String { return s.isEmpty ? nil : s }
    if let n = value as? NSNumber { return n.stringValue }
    return nil
}

func children(_ el: AXUIElement) -> [AXUIElement] {
    (attr(el, kAXChildrenAttribute as String) as? [AXUIElement]) ?? []
}

/// A control's value. Custom controls built on `accessibilityValue` (the EQ faders)
/// put it in AXValueDescription, not AXValue.
func controlValue(_ el: AXUIElement) -> String? {
    text(el, kAXValueAttribute as String) ?? text(el, "AXValueDescription")
}

func actions(_ el: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyActionNames(el, &names) == .success, let list = names as? [String] else { return [] }
    return list
}

func frame(_ el: AXUIElement) -> CGRect? {
    guard let p = attr(el, kAXPositionAttribute as String),
          let s = attr(el, kAXSizeAttribute as String),
          CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID()
    else { return nil }
    var point = CGPoint.zero
    var size = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &point)
    AXValueGetValue(s as! AXValue, .cgSize, &size)
    return CGRect(origin: point, size: size)
}

/// A control's name: title, then description, then the identifier as a last resort.
func label(_ el: AXUIElement) -> String? {
    text(el, kAXTitleAttribute as String)
        ?? text(el, kAXDescriptionAttribute as String)
        ?? text(el, "AXLabel")
}

/// SwiftUI emits `accessibilityIdentifier` as AXUniqueId on macOS, AppKit as AXIdentifier.
func identifier(_ el: AXUIElement) -> String? {
    text(el, kAXIdentifierAttribute as String) ?? text(el, "AXUniqueId")
}

func role(_ el: AXUIElement) -> String {
    text(el, kAXRoleAttribute as String) ?? "?"
}

func subrole(_ el: AXUIElement) -> String? {
    text(el, kAXSubroleAttribute as String)
}

// MARK: - tree walking

/// Every element under the app, windows first, then the app's own children (menus).
func allRoots(_ pid: pid_t) -> [AXUIElement] {
    let app = AXUIElementCreateApplication(pid)
    var roots: [AXUIElement] = (attr(app, kAXWindowsAttribute as String) as? [AXUIElement]) ?? []
    if roots.isEmpty { roots = [app] }
    return roots
}

func walk(_ el: AXUIElement, depth: Int, maxDepth: Int, visit: (AXUIElement, Int) -> Bool) {
    if depth > maxDepth { return }
    guard visit(el, depth) else { return }
    for child in children(el) { walk(child, depth: depth + 1, maxDepth: maxDepth, visit: visit) }
}

// MARK: - selectors

struct Selector {
    var conditions: [(kind: String, value: String)] = []

    init(_ raw: String) {
        for part in raw.split(separator: ",", omittingEmptySubsequences: true) {
            let piece = part.trimmingCharacters(in: .whitespaces)
            guard let colon = piece.firstIndex(of: ":") else {
                conditions.append(("id", piece))
                continue
            }
            let kind = String(piece[piece.startIndex..<colon])
            let value = String(piece[piece.index(after: colon)...])
            conditions.append((kind, value))
        }
    }

    func matches(_ el: AXUIElement) -> Bool {
        for (kind, value) in conditions {
            switch kind {
            case "id":
                guard identifier(el) == value else { return false }
            case "id~":
                guard let id = identifier(el), id.localizedCaseInsensitiveContains(value) else { return false }
            case "label":
                guard label(el) == value else { return false }
            case "label~":
                guard let l = label(el), l.localizedCaseInsensitiveContains(value) else { return false }
            case "role":
                guard role(el) == value else { return false }
            case "text":
                guard let v = text(el, kAXValueAttribute as String),
                      v.localizedCaseInsensitiveContains(value) else { return false }
            case "action":
                guard actions(el).contains(value) else { return false }
            default:
                return false
            }
        }
        return true
    }

    var description: String {
        conditions.map { "\($0.kind):\($0.value)" }.joined(separator: ",")
    }
}

func findAll(_ selector: Selector, pid: pid_t, maxDepth: Int = 40) -> [AXUIElement] {
    var found: [AXUIElement] = []
    for root in allRoots(pid) {
        walk(root, depth: 0, maxDepth: maxDepth) { el, _ in
            if selector.matches(el) { found.append(el) }
            return found.count < 200
        }
    }
    return found
}

func first(_ raw: String, pid: pid_t) -> AXUIElement? {
    let selector = Selector(raw)
    let matches = findAll(selector, pid: pid)
    if matches.isEmpty {
        FileHandle.standardError.write(Data("no match for \(selector.description)\n".utf8))
        exit(3)
    }
    return matches[0]
}

// MARK: - rendering

func state(_ el: AXUIElement) -> String {
    var flags: [String] = []
    if let v = attr(el, kAXValueAttribute as String) as? NSNumber, role(el).contains("CheckBox") {
        flags.append("value=\(v)")
    } else if let v = controlValue(el) {
        flags.append("value=\(v.count > 60 ? String(v.prefix(60)) + "…" : v)")
    }
    if let enabled = attr(el, kAXEnabledAttribute as String) as? NSNumber, enabled.boolValue == false {
        flags.append("disabled")
    }
    if let focused = attr(el, kAXFocusedAttribute as String) as? NSNumber, focused.boolValue {
        flags.append("focused")
    }
    return flags.joined(separator: " ")
}

func describe(_ el: AXUIElement, indent: Int, includeActions: Bool) -> String {
    var line = String(repeating: "  ", count: indent) + role(el)
    if let sub = subrole(el) { line += "/\(sub)" }
    if let l = label(el) { line += " \"\(l)\"" }
    if let id = identifier(el) { line += " id=\(id)" }
    let s = state(el)
    if !s.isEmpty { line += " \(s)" }
    if includeActions { line += " [" + actions(el).joined(separator: ",") + "]" }
    if let f = frame(el), f.width > 0 { line += " @\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))" }
    return line
}

// MARK: - input

/// Posted to the process, not the display: the user's cursor stays put and no app
/// steals focus. A plain CGEvent.post(tap:) would move the pointer.
///
/// Actions first — an AX action needs no coordinates and cannot land on the wrong
/// element. Press covers buttons and switches, `AXShowDefaultUI` selects a list row;
/// a synthetic click is the last resort.
@discardableResult
func click(_ el: AXUIElement, pid: pid_t) -> String {
    let preferred = [kAXPressAction as String, "AXShowDefaultUI", "AXPick", "AXConfirm"]
    let available = actions(el)
    for name in preferred where available.contains(name) {
        if AXUIElementPerformAction(el, name as CFString) == .success { return name }
    }
    guard let f = frame(el) else { print("no frame to click"); exit(4) }
    let point = CGPoint(x: f.midX, y: f.midY)
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type,
                                  mouseCursorPosition: point, mouseButton: .left) else { continue }
        event.postToPid(pid)
        usleep(40_000)
    }
    return "mouse"
}

// MARK: - selection

/// Clicking a sidebar row through posted events needs a key window, so a list row gets
/// selected through the outline's own selection attribute instead: same result as a
/// click, no focus stolen, no cursor moved.
func selectRow(_ el: AXUIElement) -> Bool {
    var current: AXUIElement? = el
    var row: AXUIElement?
    var outline: AXUIElement?
    for _ in 0..<8 {
        guard let node = current else { break }
        let kind = role(node)
        if row == nil, kind == "AXRow" { row = node }
        if kind == "AXOutline" || kind == "AXTable" || kind == "AXList" { outline = node; break }
        current = attr(node, "AXParent") as! AXUIElement?
    }
    guard let row, let outline else { return false }
    // AXSelectedRows takes the array itself, not an AXValue wrapping one.
    let elements = [row] as CFArray
    return AXUIElementSetAttributeValue(outline, kAXSelectedRowsAttribute as CFString, elements) == .success
}

// MARK: - args

var argv = Array(CommandLine.arguments.dropFirst())
var pidSpec: String? = ProcessInfo.processInfo.environment["AXCTL_PID"]
var json = false
var depth = 40
var includeActions = false
var timeout: Double = 5
var expectedValue: String?
var waitGone = false

func takeOption(_ flag: String) -> String? {
    guard let i = argv.firstIndex(of: flag), i + 1 < argv.count else { return nil }
    let value = argv[i + 1]
    argv.removeSubrange(i...(i + 1))
    return value
}

if let p = takeOption("--pid") { pidSpec = p }
if let d = takeOption("--depth") { depth = Int(d) ?? depth }
if let t = takeOption("--timeout") { timeout = Double(t) ?? timeout }
if let v = takeOption("--value") { expectedValue = v }
if let n = takeOption("--times"), let parsed = Int(n) { setenv("AXCTL_TIMES", String(parsed), 1) }
if argv.contains("--json") { json = true; argv.removeAll { $0 == "--json" } }
if argv.contains("--actions") { includeActions = true; argv.removeAll { $0 == "--actions" } }
if argv.contains("--gone") { waitGone = true; argv.removeAll { $0 == "--gone" } }

guard let command = argv.first else {
    print("axctl <apps|windows|tree|find|press|click|set|focus|read|wait|shot> [...]")
    exit(2)
}
argv.removeFirst()

let pid = resolvePid(pidSpec)
guard pid > 0 else {
    print("app not running (set AXCTL_APP or pass --pid)")
    exit(1)
}
guard AXIsProcessTrusted() else {
    print("accessibility permission missing for the calling process")
    exit(1)
}

let app = AXUIElementCreateApplication(pid)

switch command {
case "apps":
    for running in NSWorkspace.shared.runningApplications where running.activationPolicy == .regular {
        print("\(running.processIdentifier)\t\(running.localizedName ?? "?")\t\(running.bundleIdentifier ?? "")")
    }

case "windows":
    for (i, window) in ((attr(app, kAXWindowsAttribute as String) as? [AXUIElement]) ?? []).enumerated() {
        print("w\(i)\t\(describe(window, indent: 0, includeActions: includeActions))")
    }

case "tree", "dump":
    for root in allRoots(pid) {
        walk(root, depth: 0, maxDepth: depth) { el, d in
            print(describe(el, indent: d, includeActions: includeActions))
            return true
        }
    }

case "find":
    guard let raw = argv.first else { print("find <selector>"); exit(2) }
    let selector = Selector(raw)
    let matches = findAll(selector, pid: pid)
    if json {
        let rows = matches.map { el -> String in
            let f = frame(el)
            let name = (label(el) ?? "").replacingOccurrences(of: "\"", with: "")
            let id = (identifier(el) ?? "")
            return "{\"role\":\"\(role(el))\",\"label\":\"\(name)\",\"id\":\"\(id)\",\"x\":\(Int(f?.minX ?? 0)),\"y\":\(Int(f?.minY ?? 0)),\"w\":\(Int(f?.width ?? 0)),\"h\":\(Int(f?.height ?? 0))}"
        }
        print("[\(rows.joined(separator: ","))]")
    } else {
        if matches.isEmpty { print("no match for \(selector.description)") }
        for el in matches { print(describe(el, indent: 0, includeActions: includeActions)) }
    }
    exit(matches.isEmpty ? 3 : 0)

case "press":
    guard let raw = argv.first, let el = first(raw, pid: pid) else { exit(2) }
    let err = AXUIElementPerformAction(el, kAXPressAction as CFString)
    print(err == .success ? "pressed \(describe(el, indent: 0, includeActions: false))" : "press unsupported (\(err.rawValue))")

case "click":
    guard let raw = argv.first, let el = first(raw, pid: pid) else { exit(2) }
    let how = click(el, pid: pid)
    print("clicked via \(how) \(describe(el, indent: 0, includeActions: false))")

case "set":
    guard argv.count >= 3, let el = first(argv[0], pid: pid) else { print("set <selector> <AXAttr> <value>"); exit(2) }
    let raw = argv[2]
    let value: Any = raw == "true" ? 1 : raw == "false" ? 0 : (Int(raw).map { $0 as Any } ?? raw)
    let err = AXUIElementSetAttributeValue(el, argv[1] as CFString, value as CFTypeRef)
    print(err == .success ? "set \(argv[1])=\(value)" : "set failed (\(err.rawValue))")

case "focus":
    guard let raw = argv.first, let el = first(raw, pid: pid) else { exit(2) }
    AXUIElementSetAttributeValue(el, kAXFocusedAttribute as CFString, kCFBooleanTrue)
    print("focused \(describe(el, indent: 0, includeActions: false))")

case "read":
    guard let raw = argv.first, let el = first(raw, pid: pid) else { exit(2) }
    print(controlValue(el) ?? "")

case "select":
    guard let raw = argv.first, let el = first(raw, pid: pid) else { exit(2) }
    print(selectRow(el) ? "selected \(describe(el, indent: 0, includeActions: false))" : "not inside a selectable list")

case "adjust":
    // The primitive for custom controls: SwiftUI's accessibilityAdjustableAction
    // surfaces as AXIncrement/AXDecrement, and this is what drives it.
    guard argv.count >= 2, let el = first(argv[0], pid: pid) else { print("adjust <selector> up|down [--times N]"); exit(2) }
    let action = argv[1] == "up" ? "AXIncrement" : "AXDecrement"
    let times = max(1, Int(ProcessInfo.processInfo.environment["AXCTL_TIMES"] ?? "") ?? 1)
    var done = 0
    for _ in 0..<times where AXUIElementPerformAction(el, action as CFString) == .success { done += 1 }
    print(done > 0 ? "adjusted \(done)x \(action) \(describe(el, indent: 0, includeActions: false))" : "\(action) unsupported")

case "wait":
    guard let raw = argv.first else { print("wait <selector> [--value V] [--gone] [--timeout S]"); exit(2) }
    let selector = Selector(raw)
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        let matches = findAll(selector, pid: pid)
        if waitGone, matches.isEmpty { print("gone: \(selector.description)"); exit(0) }
        if !waitGone, let el = matches.first {
            if let expected = expectedValue {
                if controlValue(el) == expected { print("ready: \(selector.description) = \(expected)"); exit(0) }
            } else {
                print("ready: \(selector.description)")
                exit(0)
            }
        }
        usleep(100_000)
    }
    print("timeout after \(timeout)s: \(selector.description)")
    exit(5)

case "shot":
    guard let out = argv.first else { print("shot <out.png>"); exit(2) }
    guard let window = ((attr(app, kAXWindowsAttribute as String) as? [AXUIElement]) ?? []).first,
          let target = frame(window) else { print("no window"); exit(4) }
    // screencapture needs the CGWindowID; match the AX window to the window server copy.
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
        print("window list unavailable"); exit(4)
    }
    var windowID: Int?
    for entry in list {
        guard (entry[kCGWindowOwnerPID as String] as? Int32) == pid,
              let bounds = entry[kCGWindowBounds as String] as? [String: Any],
              let x = bounds["X"] as? Double, let y = bounds["Y"] as? Double,
              let w = bounds["Width"] as? Double, let h = bounds["Height"] as? Double,
              abs(x - target.minX) < 2, abs(y - target.minY) < 2,
              abs(w - target.width) < 2, abs(h - target.height) < 2
        else { continue }
        windowID = entry[kCGWindowNumber as String] as? Int
        break
    }
    guard let windowID else { print("window not on screen"); exit(4) }
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    task.arguments = ["-x", "-o", "-l", String(windowID), out]
    try? task.run()
    task.waitUntilExit()
    print(task.terminationStatus == 0 ? "shot: \(out)" : "screencapture failed \(task.terminationStatus)")

default:
    print("unknown command \(command)")
    exit(2)
}
