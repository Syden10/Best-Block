// Composes captioned App Store screenshots from raw captures.
//
//     swift design/appstore/compose.swift <raw dir> <output dir>
//
// <raw dir> holds iphone/, ipad/ and mac/ captures (see README.md next to this file). Output sizes
// are the ones App Store Connect asks for: iPhone 6.9" 1320x2868, iPad 13" 2752x2064 (landscape),
// Mac 2880x1800. Colours are the app's own (Theme.swift): the keyboard case and brand magenta.
import AppKit

struct Shot {
    let raw: String          // file in the platform's raw folder, without .png
    let headline: String
    let subline: String
    var sheet: String? = nil // Mac only: a sheet drawn over the window, as Safari Setup is
}

let shots: [Shot] = [
    Shot(raw: "protection-dark", headline: "Blocks ads, trackers\nand malware",
         subline: "One key protects all of Safari."),
    Shot(raw: "site-detail-dark", headline: "You decide,\nsite by site",
         subline: "Allow a site you want to support, or switch off only what it needs."),
    Shot(raw: "sites-light", headline: "Every exception\nin one place",
         subline: "See what you've allowed, and undo it anytime."),
    Shot(raw: "settings-dark", headline: "Private by design",
         subline: "Safari applies the rules itself. No accounts, no analytics, no tracking."),
    Shot(raw: "setup-dark", headline: "Ready in a minute",
         subline: "Switch on Best Block in Safari's settings. That's it.", sheet: "setup-dark-sheet"),
    Shot(raw: "protection-light", headline: "Light or dark",
         subline: "A keyboard you'll want to press, in either look."),
]

struct Platform {
    let name: String
    let size: CGSize
    let headline: CGFloat    // font sizes in pixels
    let subline: CGFloat
    let top: CGFloat         // caption's top margin
    let gap: CGFloat         // caption to device
    let bottom: CGFloat
    let bezel: CGFloat       // 0: no bezel (Mac windows)
    let corner: CGFloat      // screen corner radius, as a fraction of the device's width
    let singleLine: Bool     // wide canvases put the headline on one line
}

let platforms = [
    Platform(name: "iphone", size: CGSize(width: 1320, height: 2868), headline: 108, subline: 50,
             top: 170, gap: 90, bottom: 110, bezel: 26, corner: 0.135, singleLine: false),
    Platform(name: "ipad", size: CGSize(width: 2752, height: 2064), headline: 104, subline: 50,
             top: 120, gap: 80, bottom: 100, bezel: 30, corner: 0.022, singleLine: true),
    Platform(name: "mac", size: CGSize(width: 2880, height: 1800), headline: 96, subline: 46,
             top: 110, gap: 74, bottom: 90, bezel: 0, corner: 0.0115, singleLine: true),
]

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

struct Palette {
    let top, bottom, headline, subline, bezel: NSColor
    let glow: CGFloat
    var isLight = false
}
let dark = Palette(top: rgb(0x2E3138), bottom: rgb(0x1E2025), headline: rgb(0xF2F3F5),
                   subline: rgb(0xA3A7AF), bezel: rgb(0x0E0F12), glow: 0.18)
let light = Palette(top: rgb(0xF3F4F7), bottom: rgb(0xDDE1E6), headline: rgb(0x15181E),
                    subline: rgb(0x4A4F58), bezel: rgb(0x15181E), glow: 0.10, isLight: true)

func load(_ url: URL) -> CGImage? {
    guard let image = NSImage(contentsOf: url) else { return nil }
    return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
}

func paragraph() -> NSMutableParagraphStyle {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.lineHeightMultiple = 0.98
    return style
}

/// Draws text centred under `top` (in a flipped, top-left space) and returns its bottom.
func drawText(_ text: String, font: NSFont, color: NSColor, top: CGFloat, width: CGFloat,
              canvas: CGSize, tracking: CGFloat = 0) -> CGFloat {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color,
                                                     .paragraphStyle: paragraph(), .kern: tracking]
    let string = NSAttributedString(string: text, attributes: attributes)
    let bounds = string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                     options: [.usesLineFragmentOrigin, .usesFontLeading])
    let rect = CGRect(x: (canvas.width - width) / 2, y: top, width: width, height: ceil(bounds.height))
    string.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    return rect.maxY
}

func compose(_ shot: Shot, on platform: Platform, raw: URL, out: URL) throws {
    let folder = raw.appendingPathComponent(platform.name)
    guard let screen = load(folder.appendingPathComponent("\(shot.raw).png")) else {
        print("skip \(platform.name)/\(shot.raw): no capture"); return
    }
    let palette = shot.raw.hasSuffix("-light") ? light : dark
    let size = platform.size
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let cg = context.cgContext
    // Work top-down, like a layout.
    cg.translateBy(x: 0, y: size.height)
    cg.scaleBy(x: 1, y: -1)
    let flipped = NSGraphicsContext(cgContext: cg, flipped: true)
    NSGraphicsContext.current = flipped

    // The keyboard case, with the main key's backlight behind the device.
    let canvas = CGRect(origin: .zero, size: size)
    NSGradient(starting: palette.top, ending: palette.bottom)!.draw(in: canvas, angle: 90 + 180)
    let glowColor = rgb(0xFF3D9A, palette.glow).cgColor
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [glowColor, rgb(0xFF3D9A, 0).cgColor] as CFArray, locations: [0, 1])!
    let center = CGPoint(x: size.width / 2, y: size.height * 0.62)
    cg.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center,
                          endRadius: max(size.width, size.height) * 0.55, options: [])


    // Caption.
    let headlineText = platform.singleLine ? shot.headline.replacingOccurrences(of: "\n", with: " ") : shot.headline
    let textWidth = size.width * 0.86
    var y = drawText(headlineText, font: .systemFont(ofSize: platform.headline, weight: .bold),
                     color: palette.headline, top: platform.top, width: textWidth, canvas: size,
                     tracking: -platform.headline * 0.012)
    y += platform.headline * 0.28
    y = drawText(shot.subline, font: .systemFont(ofSize: platform.subline, weight: .regular),
                 color: palette.subline, top: y, width: textWidth * 0.92, canvas: size)
    y += platform.gap

    // Device: the capture scaled to fit what's left, in a bezel.
    let available = CGSize(width: size.width * 0.9, height: size.height - y - platform.bottom)
    let screenSize = CGSize(width: screen.width, height: screen.height)
    let scale = min((available.width - platform.bezel * 2) / screenSize.width,
                    (available.height - platform.bezel * 2) / screenSize.height)
    let screenRect = CGRect(x: (size.width - screenSize.width * scale) / 2, y: y + platform.bezel,
                            width: screenSize.width * scale, height: screenSize.height * scale)
    let screenRadius = screenRect.width * platform.corner
    let deviceRect = screenRect.insetBy(dx: -platform.bezel, dy: -platform.bezel)
    let deviceRadius = screenRadius + platform.bezel

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: size.width * 0.012), blur: size.width * 0.04,
                 color: NSColor.black.withAlphaComponent(palette.isLight ? 0.22 : 0.55).cgColor)
    let devicePath = CGPath(roundedRect: deviceRect, cornerWidth: deviceRadius, cornerHeight: deviceRadius, transform: nil)
    cg.addPath(devicePath)
    cg.setFillColor(platform.bezel > 0 ? palette.bezel.cgColor : NSColor.black.cgColor)
    cg.fillPath()
    cg.restoreGState()

    cg.saveGState()
    cg.addPath(CGPath(roundedRect: screenRect, cornerWidth: screenRadius, cornerHeight: screenRadius, transform: nil))
    cg.clip()
    drawImage(screen, in: screenRect, context: cg)
    if let sheetName = shot.sheet, platform.name == "mac",
       let sheet = load(folder.appendingPathComponent("\(sheetName).png")) {
        // A Mac sheet: the window dims behind it and the sheet hangs from under the toolbar.
        cg.setFillColor(NSColor.black.withAlphaComponent(0.25).cgColor)
        cg.fill(screenRect)
        let sheetRect = CGRect(x: screenRect.midX - CGFloat(sheet.width) * scale / 2,
                               y: screenRect.minY + 104 * scale,
                               width: CGFloat(sheet.width) * scale, height: CGFloat(sheet.height) * scale)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: 10 * scale), blur: 60 * scale,
                     color: NSColor.black.withAlphaComponent(0.45).cgColor)
        let sheetRadius = 26 * scale
        cg.addPath(CGPath(roundedRect: sheetRect, cornerWidth: sheetRadius, cornerHeight: sheetRadius, transform: nil))
        cg.setFillColor(NSColor.black.cgColor)
        cg.fillPath()
        cg.restoreGState()
        cg.addPath(CGPath(roundedRect: sheetRect, cornerWidth: sheetRadius, cornerHeight: sheetRadius, transform: nil))
        cg.clip()
        drawImage(sheet, in: sheetRect, context: cg)
    }
    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    // App Store Connect rejects images with an alpha channel: flatten to RGB.
    let opaque = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                           bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    opaque.draw(rep.cgImage!, in: canvas)
    let flat = NSBitmapImageRep(cgImage: opaque.makeImage()!)
    let index = shots.firstIndex { $0.raw == shot.raw }! + 1
    let name = String(format: "%02d-%@.png", index, shot.raw)
    let destination = out.appendingPathComponent(platform.name).appendingPathComponent(name)
    try flat.representation(using: .png, properties: [:])!.write(to: destination)
    print("wrote \(platform.name)/\(name)")
}

/// Draws an image the right way up in the flipped context.
func drawImage(_ image: CGImage, in rect: CGRect, context: CGContext) {
    context.saveGState()
    context.translateBy(x: rect.minX, y: rect.maxY)
    context.scaleBy(x: 1, y: -1)
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(origin: .zero, size: rect.size))
    context.restoreGState()
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    print("usage: swift compose.swift <raw dir> <output dir>"); exit(1)
}
let raw = URL(fileURLWithPath: arguments[1])
let out = URL(fileURLWithPath: arguments[2])
for platform in platforms {
    try FileManager.default.createDirectory(at: out.appendingPathComponent(platform.name), withIntermediateDirectories: true)
    for shot in shots { try compose(shot, on: platform, raw: raw, out: out) }
}
