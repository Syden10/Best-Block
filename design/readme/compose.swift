// Draws the README's images from the raw App Store captures and the app icon.
//
//     swift design/readme/compose.swift design/appstore/raw docs/images
//
// Writes icon.png (rounded, 256 px) and hero.png (Mac window with an iPhone in front).
import AppKit

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func load(_ path: String) -> CGImage {
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        print("missing \(path)"); exit(1)
    }
    return image
}

/// A transparent sRGB canvas with a top-left origin.
func canvas(_ width: Int, _ height: Int) -> CGContext {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    context.interpolationQuality = .high
    return context
}

func draw(_ image: CGImage, in rect: CGRect, _ context: CGContext) {
    context.saveGState()
    context.translateBy(x: rect.minX, y: rect.maxY)
    context.scaleBy(x: 1, y: -1)
    context.draw(image, in: CGRect(origin: .zero, size: rect.size))
    context.restoreGState()
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func save(_ context: CGContext, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("wrote \(url.lastPathComponent)")
}

/// Image with a shadow and rounded corners; `bezel` > 0 draws a phone frame around it.
func device(_ image: CGImage, in screen: CGRect, radius: CGFloat, bezel: CGFloat, shadow: CGFloat, _ context: CGContext) {
    let frame = screen.insetBy(dx: -bezel, dy: -bezel)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: shadow * 0.3), blur: shadow, color: rgb(0x000000, 0.6))
    context.addPath(rounded(frame, radius + bezel))
    context.setFillColor(bezel > 0 ? rgb(0x0E0F12) : rgb(0x000000))
    context.fillPath()
    context.restoreGState()
    if bezel > 0 {
        // A thin edge so the dark frame reads against the dark background.
        context.addPath(rounded(frame.insetBy(dx: 1.5, dy: 1.5), radius + bezel - 1.5))
        context.setStrokeColor(rgb(0x4A4F58))
        context.setLineWidth(3)
        context.strokePath()
    }
    context.saveGState()
    context.addPath(rounded(screen, radius))
    context.clip()
    draw(image, in: screen, context)
    context.restoreGState()
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else { print("usage: swift compose.swift <raw dir> <output dir>"); exit(1) }
let raw = arguments[1]
let out = URL(fileURLWithPath: arguments[2])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

// Icon: the light app icon with the iOS corner radius.
do {
    let size = 256
    let context = canvas(size, size)
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    context.addPath(rounded(rect, CGFloat(size) * 0.2237))
    context.clip()
    draw(load(root.appendingPathComponent("icons/final/png/ios-light.png").path), in: rect, context)
    try save(context, to: out.appendingPathComponent("icon.png"))
}

// Hero: the Mac app in dark, an iPhone in light in front of it, on the keyboard case colours.
do {
    let size = CGSize(width: 2400, height: 1320)
    let context = canvas(Int(size.width), Int(size.height))
    let full = CGRect(origin: .zero, size: size)
    context.addPath(rounded(full, 48))
    context.clip()
    let background = CGGradient(colorsSpace: nil, colors: [rgb(0x2E3138), rgb(0x1E2025)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(background, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
    let glow = CGGradient(colorsSpace: nil, colors: [rgb(0xFF3D9A, 0.22), rgb(0xFF3D9A, 0)] as CFArray, locations: [0, 1])!
    let center = CGPoint(x: size.width * 0.42, y: size.height * 0.55)
    context.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center,
                               endRadius: size.width * 0.5, options: [])

    let mac = load("\(raw)/mac/protection-dark.png")
    let macWidth: CGFloat = 1720
    let macRect = CGRect(x: 150, y: 150, width: macWidth, height: macWidth * CGFloat(mac.height) / CGFloat(mac.width))
    device(mac, in: macRect, radius: macWidth * 0.0115, bezel: 0, shadow: 90, context)

    let phone = load("\(raw)/iphone/protection-light.png")
    let phoneHeight: CGFloat = 1040
    let phoneWidth = phoneHeight * CGFloat(phone.width) / CGFloat(phone.height)
    let phoneRect = CGRect(x: size.width - phoneWidth - 190, y: size.height - phoneHeight - 110,
                           width: phoneWidth, height: phoneHeight)
    device(phone, in: phoneRect, radius: phoneWidth * 0.135, bezel: 16, shadow: 80, context)
    try save(context, to: out.appendingPathComponent("hero.png"))
}
