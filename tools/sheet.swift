// Compose PNGs into one labelled grid so a design round is reviewed in a single look.
// Images are fitted inside a fixed cell, so mixed portrait/landscape never collide.
// usage: swift sheet.swift <out.png> <cols> <cellW> <cellH> img1 "Label 1" [img "Label"]...
import AppKit
import Foundation

var argv = CommandLine.arguments.dropFirst().map { $0 }
guard argv.count >= 5 else {
    print("usage: sheet <out.png> <cols> <cellW> <cellH> img \"label\" [img \"label\"]...")
    exit(2)
}
let outPath = argv.removeFirst()
let cols = Int(argv.removeFirst()) ?? 2
let cellW = CGFloat(Double(argv.removeFirst()) ?? 640)
let cellH = CGFloat(Double(argv.removeFirst()) ?? 400)
let labelH: CGFloat = 24
let gap: CGFloat = 14

var cells: [(NSImage, String)] = []
while argv.count >= 2 {
    let path = argv.removeFirst(), label = argv.removeFirst()
    guard let img = NSImage(contentsOfFile: path) else { print("skip \(path)"); continue }
    cells.append((img, label))
}
guard !cells.isEmpty else { print("no images"); exit(1) }

/// Pixel aspect: preview PNGs and 2x window captures disagree on `NSImage.size`.
func aspect(_ img: NSImage) -> CGFloat {
    if let rep = img.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
        return CGFloat(rep.pixelsHigh) / CGFloat(rep.pixelsWide)
    }
    return img.size.height / max(img.size.width, 1)
}

let rows = Int(ceil(Double(cells.count) / Double(cols)))
let W = gap + CGFloat(cols) * (cellW + gap)
let H = gap + CGFloat(rows) * (cellH + labelH + gap)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()

for (i, cell) in cells.enumerated() {
    let c = i % cols, r = i / cols
    let x = gap + CGFloat(c) * (cellW + gap)
    let cellTop = H - gap - CGFloat(r) * (cellH + labelH + gap)
    // Fit the image inside the cell box, centred.
    let a = aspect(cell.0)
    var drawW = cellW, drawH = cellW * a
    if drawH > cellH { drawH = cellH; drawW = cellH / a }
    let imgRect = NSRect(x: x + (cellW - drawW) / 2, y: cellTop - drawH, width: drawW, height: drawH)
    cell.0.draw(in: imgRect, from: .zero, operation: .sourceOver, fraction: 1)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium),
        .foregroundColor: NSColor(calibratedWhite: 0.8, alpha: 1),
    ]
    NSAttributedString(string: cell.1, attributes: attrs)
        .draw(at: NSPoint(x: x + 2, y: cellTop - cellH - labelH + 5))
}
NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { print("encode failed"); exit(1) }
try? png.write(to: URL(fileURLWithPath: outPath))
print("\(outPath)  \(Int(W))x\(Int(H))  \(cells.count) cells")
