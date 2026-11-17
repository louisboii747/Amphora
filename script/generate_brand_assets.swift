import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let svg = try String(contentsOf: root.appendingPathComponent("docs/assets/logo.svg"), encoding: .utf8)
let imagePattern = #/data:image/webp;base64,([^"]+)/#
let pathPattern = #/<path d="M ([^Z]+) Z"/#
guard let imageMatch = svg.firstMatch(of: imagePattern),
      let imageData = Data(base64Encoded: String(imageMatch.1)),
      let image = NSImage(data: imageData),
      let pathMatch = svg.firstMatch(of: pathPattern) else {
    fatalError("The brand source must contain the embedded WebP and polygon clip path.")
}

let points = pathMatch.1.split(separator: " ").map { pair in
    pair.split(separator: ",").compactMap { Double($0) }
}
guard points.allSatisfy({ $0.count == 2 }) else {
    fatalError("The brand clip path must contain coordinate pairs.")
}

let assets = root.appendingPathComponent("Amphora/Resources/Assets.xcassets")
let info: [String: Any] = ["author": "xcode", "version": 1]

func writeJSON(_ object: [String: Any], at url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        .write(to: url)
}

func render(size: Int, to url: URL) throws {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Unable to create the brand bitmap.")
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let scale = CGFloat(size) / 256
    context.cgContext.scaleBy(x: scale, y: scale)
    context.imageInterpolation = .high
    let path = NSBezierPath()
    for (index, point) in points.enumerated() {
        let position = NSPoint(x: point[0], y: 256 - point[1])
        if index == 0 {
            path.move(to: position)
        } else {
            path.line(to: position)
        }
    }
    path.close()
    path.addClip()
    image.draw(in: NSRect(x: 0, y: 0, width: 256, height: 256))
    NSGraphicsContext.restoreGraphicsState()
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Unable to encode the brand bitmap.")
    }
    try data.write(to: url)
}

var icons: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let filename = "icon_\(size)x\(size)@\(scale)x.png"
        try render(size: size * scale, to: assets.appendingPathComponent("AppIcon.appiconset/\(filename)"))
        icons.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": filename])
    }
}
try render(size: 256, to: assets.appendingPathComponent("BrandMark.imageset/BrandMark.png"))
try writeJSON(["images": icons, "info": info], at: assets.appendingPathComponent("AppIcon.appiconset/Contents.json"))
try writeJSON([
    "images": [["idiom": "universal", "filename": "BrandMark.png"]], "info": info
], at: assets.appendingPathComponent("BrandMark.imageset/Contents.json"))
