// Generates every Best Block icon PNG. Run: swift Scripts/make-icons.swift
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)

func render(size: Int, rounded: Bool, toolbar: Bool = false) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let rect = NSRect(x: 0, y: 0, width: s, height: s)

    if !toolbar {
        let path = rounded ? NSBezierPath(roundedRect: rect.insetBy(dx: s * 0.1, dy: s * 0.1), xRadius: s * 0.18, yRadius: s * 0.18)
                           : NSBezierPath(rect: rect)
        NSGradient(starting: NSColor(red: 0.20, green: 0.84, blue: 0.47, alpha: 1),
                   ending: NSColor(red: 0.02, green: 0.55, blue: 0.42, alpha: 1))!.draw(in: path, angle: -90)
    }

    let pointSize = toolbar ? s * 0.9 : (rounded ? s * 0.5 : s * 0.6)
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        .applying(.init(paletteColors: toolbar ? [.black] : [NSColor(red: 0.02, green: 0.55, blue: 0.42, alpha: 1), .white]))
    let symbol = NSImage(systemSymbolName: toolbar ? "checkmark.shield" : "checkmark.shield.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    let sz = symbol.size
    symbol.draw(in: NSRect(x: (s - sz.width) / 2, y: (s - sz.height) / 2, width: sz.width, height: sz.height))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func write(_ data: Data, _ path: String) {
    let url = root.appendingPathComponent(path)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! data.write(to: url)
}

// iOS app icon (single 1024, full-bleed; iOS applies the mask).
write(render(size: 1024, rounded: false), "App/iOS/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
try! """
{ "images": [ { "filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024" } ],
  "info": { "author": "xcode", "version": 1 } }
""".write(to: root.appendingPathComponent("App/iOS/Assets.xcassets/AppIcon.appiconset/Contents.json"), atomically: true, encoding: .utf8)

// macOS app icon set.
var images: [String] = []
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let name = "icon-\(base)@\(scale)x.png"
        write(render(size: px, rounded: true), "App/macOS/Assets.xcassets/AppIcon.appiconset/\(name)")
        images.append(#"{ "filename": "\#(name)", "idiom": "mac", "scale": "\#(scale)x", "size": "\#(base)x\#(base)" }"#)
    }
}
try! """
{ "images": [ \(images.joined(separator: ",\n")) ], "info": { "author": "xcode", "version": 1 } }
""".write(to: root.appendingPathComponent("App/macOS/Assets.xcassets/AppIcon.appiconset/Contents.json"), atomically: true, encoding: .utf8)
for dir in ["App/iOS/Assets.xcassets", "App/macOS/Assets.xcassets"] {
    try! #"{ "info": { "author": "xcode", "version": 1 } }"#.write(to: root.appendingPathComponent("\(dir)/Contents.json"), atomically: true, encoding: .utf8)
}

// Web extension icons.
for ext in ["Extensions/WebExtension/Resources/images", "Extensions/AdvancedExtension/Resources/images"] {
    for px in [48, 96, 128, 256, 512] { write(render(size: px, rounded: true), "\(ext)/icon-\(px).png") }
}
for px in [16, 19, 32, 38, 48] {
    write(render(size: px, rounded: false, toolbar: true), "Extensions/WebExtension/Resources/images/toolbar-\(px).png")
}
print("Icons written.")
