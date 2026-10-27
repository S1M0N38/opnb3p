// Renders styleguide/symbols.json to mock-light.png and mock-dark.png.
// Run with `make mock` (or `swift styleguide/render.swift`) from the repo root.
// Symbol names are checked against this Mac's SF Symbols catalog: an unknown
// name draws as "missing" in red, which is the signal that the JSON is stale.

import AppKit

struct Row: Decodable {
    let role: String
    let symbol: String
    let label: String
    let value: String
    let note: String?
}

struct Spec: Decodable {
    let device: String
    let footer: String
    let rows: [Row]
}

let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: dir.appending(path: "symbols.json")))

let panelW = 430, pad = 18, rowH = 30, headerH = 52, footerH = 30
let panelH = headerH + spec.rows.count * rowH + footerH
let width = panelW, height = panelH

func render(background: NSColor, foreground: NSColor, secondary: NSColor, to name: String) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    background.setFill()
    NSRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)).fill()

    NSAttributedString(string: spec.device, attributes: [
        .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: foreground,
    ]).draw(at: NSPoint(x: CGFloat(pad), y: CGFloat(panelH - 26)))
    NSAttributedString(string: "symbol set — styleguide/symbols.json", attributes: [
        .font: NSFont.systemFont(ofSize: 10), .foregroundColor: secondary,
    ]).draw(at: NSPoint(x: CGFloat(pad), y: CGFloat(panelH - 42)))

    let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        .applying(NSImage.SymbolConfiguration(paletteColors: [foreground]))

    for (index, row) in spec.rows.enumerated() {
        let y = CGFloat(panelH - headerH - (index + 1) * rowH) + 6
        var missing = false
        if let image = NSImage(systemSymbolName: row.symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) {
            let size = image.size
            image.draw(in: NSRect(x: CGFloat(pad), y: y + (CGFloat(rowH) - 10 - size.height) / 2,
                                  width: size.width, height: size.height))
        } else {
            missing = true
        }

        NSAttributedString(string: row.label, attributes: [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: missing ? .systemRed : foreground,
        ]).draw(at: NSPoint(x: CGFloat(pad) + 30, y: y + 3))

        let trailing = missing ? "missing: \(row.symbol)" : row.value
        if !trailing.isEmpty {
            let text = NSAttributedString(string: trailing, attributes: [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: missing ? .systemRed : secondary,
            ])
            text.draw(at: NSPoint(x: CGFloat(panelW - pad) - text.size().width, y: y + 4))
        }
    }

    NSAttributedString(string: spec.footer, attributes: [
        .font: NSFont.systemFont(ofSize: 10), .foregroundColor: secondary,
    ]).draw(at: NSPoint(x: CGFloat(pad), y: CGFloat(footerH) - 18))

    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!
        .write(to: dir.appending(path: name))
    print("wrote styleguide/\(name)")
}

try render(background: .white, foreground: NSColor(white: 0.12, alpha: 1),
           secondary: NSColor(white: 0.45, alpha: 1), to: "mock-light.png")
try render(background: NSColor(white: 0.11, alpha: 1), foreground: NSColor(white: 0.95, alpha: 1),
           secondary: NSColor(white: 0.6, alpha: 1), to: "mock-dark.png")
