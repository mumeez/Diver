import AppKit

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write("usage: make-icon.swift <iconset-directory>\n".data(using: .utf8)!)
    exit(2)
}

let iconset = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ s: CGFloat) -> NSRect {
    NSRect(x: x * s, y: y * s, width: w * s, height: h * s)
}

func oval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ s: CGFloat) -> NSRect {
    NSRect(x: (cx - rx) * s, y: (cy - ry) * s, width: 2 * rx * s, height: 2 * ry * s)
}

func fill(_ path: NSBezierPath, _ c: NSColor) {
    c.setFill()
    path.fill()
}

func stroke(_ path: NSBezierPath, _ c: NSColor, _ width: CGFloat) {
    c.setStroke()
    path.lineWidth = width
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.stroke()
}

func line(_ from: NSPoint, to: NSPoint) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: from)
    path.line(to: to)
    return path
}

func drawIcon(_ s: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()
    defer { image.unlockFocus() }

    NSGraphicsContext.current?.shouldAntialias = true
    NSGraphicsContext.current?.imageInterpolation = .high

    let oceanTop = color(11, 91, 190)
    let oceanBottom = color(29, 205, 195)
    let navy = color(18, 31, 63)
    let yellow = color(255, 199, 61)
    let cyan = color(111, 235, 245)
    let orange = color(255, 119, 77)
    let white = color(255, 255, 255)

    let background = NSBezierPath(
        roundedRect: rect(0.02, 0.02, 0.96, 0.96, s),
        xRadius: s * 0.22,
        yRadius: s * 0.22
    )
    NSGradient(colors: [oceanTop, oceanBottom])?.draw(in: background, angle: 270)
    white.withAlphaComponent(0.20).setStroke()
    background.lineWidth = s * 0.012
    background.stroke()

    let bubbles: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (0.18, 0.79, 0.036, 0.55),
        (0.25, 0.87, 0.022, 0.45),
        (0.15, 0.67, 0.016, 0.40),
        (0.80, 0.74, 0.025, 0.35),
    ]
    for bubble in bubbles {
        fill(
            NSBezierPath(ovalIn: oval(bubble.0, bubble.1, bubble.2, bubble.2, s)),
            white.withAlphaComponent(bubble.3)
        )
    }

    // Air tank behind the diver.
    fill(
        NSBezierPath(
            roundedRect: rect(0.40, 0.28, 0.20, 0.38, s),
            xRadius: s * 0.075,
            yRadius: s * 0.075
        ),
        orange
    )
    fill(
        NSBezierPath(roundedRect: rect(0.455, 0.655, 0.09, 0.045, s), xRadius: s * 0.018, yRadius: s * 0.018),
        navy
    )

    // Fins and legs.
    fill(NSBezierPath(ovalIn: oval(0.34, 0.11, 0.105, 0.045, s)), cyan)
    fill(NSBezierPath(ovalIn: oval(0.66, 0.11, 0.105, 0.045, s)), cyan)
    stroke(
        line(NSPoint(x: 0.44 * s, y: 0.30 * s), to: NSPoint(x: 0.36 * s, y: 0.14 * s)),
        navy,
        s * 0.075
    )
    stroke(
        line(NSPoint(x: 0.56 * s, y: 0.30 * s), to: NSPoint(x: 0.64 * s, y: 0.14 * s)),
        navy,
        s * 0.075
    )

    // Arms and gloves.
    stroke(
        line(NSPoint(x: 0.39 * s, y: 0.43 * s), to: NSPoint(x: 0.27 * s, y: 0.35 * s)),
        navy,
        s * 0.065
    )
    stroke(
        line(NSPoint(x: 0.61 * s, y: 0.43 * s), to: NSPoint(x: 0.73 * s, y: 0.35 * s)),
        navy,
        s * 0.065
    )
    fill(NSBezierPath(ovalIn: oval(0.26, 0.34, 0.045, 0.045, s)), yellow)
    fill(NSBezierPath(ovalIn: oval(0.74, 0.34, 0.045, 0.045, s)), yellow)

    // Wetsuit body.
    fill(
        NSBezierPath(
            roundedRect: rect(0.37, 0.23, 0.26, 0.28, s),
            xRadius: s * 0.10,
            yRadius: s * 0.10
        ),
        navy
    )
    fill(NSBezierPath(roundedRect: rect(0.42, 0.335, 0.16, 0.045, s), xRadius: s * 0.02, yRadius: s * 0.02), orange)

    // Mask strap, head, visor, regulator, and hose.
    fill(NSBezierPath(roundedRect: rect(0.31, 0.615, 0.38, 0.055, s), xRadius: s * 0.025, yRadius: s * 0.025), navy)
    fill(NSBezierPath(ovalIn: oval(0.50, 0.64, 0.185, 0.165, s)), yellow)
    fill(NSBezierPath(ovalIn: oval(0.50, 0.665, 0.140, 0.100, s)), cyan)
    fill(NSBezierPath(ovalIn: oval(0.45, 0.705, 0.035, 0.018, s)), white.withAlphaComponent(0.80))
    fill(NSBezierPath(ovalIn: oval(0.50, 0.575, 0.052, 0.042, s)), navy)
    fill(NSBezierPath(ovalIn: oval(0.50, 0.572, 0.024, 0.019, s)), orange)

    let hose = NSBezierPath()
    hose.move(to: NSPoint(x: 0.53 * s, y: 0.58 * s))
    hose.curve(
        to: NSPoint(x: 0.61 * s, y: 0.45 * s),
        controlPoint1: NSPoint(x: 0.66 * s, y: 0.57 * s),
        controlPoint2: NSPoint(x: 0.66 * s, y: 0.48 * s)
    )
    stroke(hose, navy, s * 0.024)

    return image
}

func writePNG(_ image: NSImage, named name: String) throws {
    guard
        let tiff = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "DiverIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "PNG conversion failed"])
    }
    try png.write(to: iconset.appendingPathComponent(name))
}

let entries: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

for entry in entries {
    try writePNG(drawIcon(CGFloat(entry.0)), named: entry.1)
}

print("Wrote \(entries.count) icon sizes to \(iconset.path)")
