import AppKit
import CoreGraphics
import CoreText
import Foundation

let outputDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Assets"

try FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

let canvasSize: CGFloat = 1024
let iconInset: CGFloat = 68
let iconRect = CGRect(x: iconInset, y: iconInset, width: canvasSize - iconInset * 2, height: canvasSize - iconInset * 2)

// MARK: - Color Helpers

func rgba(_ hex: UInt32, _ alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

func squirclePath(in rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width / 2.0
    let ry = rect.height / 2.0
    let n: Double = 4.8
    let steps = 360
    for i in 0...steps {
        let theta = (Double(i) / Double(steps)) * 2.0 * Double.pi
        let ct = cos(theta)
        let st = sin(theta)
        let x = cx + rx * CGFloat(copysign(pow(abs(ct), 2.0 / n), ct))
        let y = cy + ry * CGFloat(copysign(pow(abs(st), 2.0 / n), st))
        if i == 0 {
            path.move(to: CGPoint(x: x, y: y))
        } else {
            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
    path.closeSubpath()
    return path
}

func makeContext() -> CGContext {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: Int(canvasSize),
        height: Int(canvasSize),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    ctx.translateBy(x: 0, y: canvasSize)
    ctx.scaleBy(x: 1, y: -1)
    return ctx
}

func savePNG(_ ctx: CGContext, to fileName: String) {
    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to create CGImage for \(fileName)")
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: canvasSize, height: canvasSize)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for \(fileName)")
    }
    let url = URL(fileURLWithPath: outputDir).appendingPathComponent(fileName)
    try! data.write(to: url)
    print("Wrote \(url.path)")
}

enum BackgroundStyle {
    case solid(CGColor)
    case linearGradient(colors: [CGColor], start: CGPoint, end: CGPoint)
}

func drawSquircleBackground(_ ctx: CGContext, style: BackgroundStyle) {
    let sq = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 32, color: rgba(0x000000, 0.30))
    ctx.addPath(sq)
    ctx.setFillColor(rgba(0x000000, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    switch style {
    case .solid(let color):
        ctx.setFillColor(color)
        ctx.fill(iconRect)
    case .linearGradient(let colors, let start, let end):
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let grad = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()
}

func drawSquircleRim(_ ctx: CGContext, color: CGColor, lineWidth: CGFloat = 2.0) {
    let sq = squirclePath(in: iconRect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2))
    ctx.saveGState()
    ctx.addPath(sq)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(lineWidth)
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Typography (Original Menlo-Bold)

func wordmarkFont(size: CGFloat) -> CTFont {
    CTFontCreateWithName("Menlo-Bold" as CFString, size, nil)
}

func drawCenteredText(
    _ ctx: CGContext,
    text: String,
    font: CTFont,
    color: CGColor,
    center: CGPoint
) -> CGRect {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

    ctx.saveGState()
    ctx.textMatrix = .identity
    ctx.translateBy(x: center.x - bounds.midX, y: center.y + bounds.midY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()

    return CGRect(
        x: center.x - bounds.width / 2,
        y: center.y - bounds.height / 2,
        width: bounds.width,
        height: bounds.height
    )
}

func drawGlowingDot(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: CGColor, glowColor: CGColor, glowBlur: CGFloat = 18) {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: glowBlur, color: glowColor)
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    ctx.restoreGState()

    ctx.saveGState()
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    ctx.restoreGState()
}

func drawHorizontalWordmark(
    _ ctx: CGContext,
    centerY: CGFloat,
    fontSize: CGFloat,
    textColor: CGColor,
    dotColor: CGColor = rgba(0x37F499),
    dotGlow: CGColor = rgba(0x37F499, 0.85),
    letterSpacing: CGFloat = 6
) {
    let font = wordmarkFont(size: fontSize)
    let chars = ["D", "\u{0131}", "v", "e", "r"]
    let step = fontSize * 0.62 + letterSpacing
    let totalWidth = step * CGFloat(chars.count - 1)
    let startX = canvasSize / 2.0 - totalWidth / 2.0

    let dAttr = NSAttributedString(string: "D", attributes: [.font: font, .foregroundColor: textColor])
    let dBounds = CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(dAttr), [.useGlyphPathBounds])
    let baselineY = centerY + dBounds.height * 0.48

    for (idx, ch) in chars.enumerated() {
        let cx = startX + CGFloat(idx) * step
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor
        ]
        let attrStr = NSAttributedString(string: ch, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.translateBy(x: cx - bounds.midX, y: baselineY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(line, ctx)
        ctx.restoreGState()

        if idx == 1 {
            let dotRadius = fontSize * 0.132
            let dotCenter = CGPoint(x: cx + fontSize * 0.015, y: baselineY - dBounds.height * 1.01)
            drawGlowingDot(ctx, center: dotCenter, radius: dotRadius, color: dotColor, glowColor: dotGlow, glowBlur: 18)
        }
    }
}

func drawVerticalWordmark(
    _ ctx: CGContext,
    centerX: CGFloat,
    fontSize: CGFloat,
    textColor: CGColor,
    dotColor: CGColor = rgba(0x37F499),
    dotGlow: CGColor = rgba(0x37F499, 0.90)
) {
    let font = wordmarkFont(size: fontSize)
    let chars = ["D", "\u{0131}", "v", "e", "r"]
    let yPositions: [CGFloat] = [206, 370, 516, 660, 802]

    for (idx, ch) in chars.enumerated() {
        let rect = drawCenteredText(ctx, text: ch, font: font, color: textColor, center: CGPoint(x: centerX, y: yPositions[idx]))
        if idx == 1 {
            let dotRadius = fontSize * 0.132
            let dotCenter = CGPoint(x: centerX + fontSize * 0.012, y: rect.minY - fontSize * 0.23)
            drawGlowingDot(ctx, center: dotCenter, radius: dotRadius, color: dotColor, glowColor: dotGlow, glowBlur: 18)
        }
    }
}

// MARK: - Sculpted Swan Diver Mask Compositor

func loadSwanDiverMask() -> CGImage {
    let candidates = [
        URL(fileURLWithPath: outputDir).appendingPathComponent("SwanDiverMask.png").path,
        "Assets/SwanDiverMask.png"
    ]
    for path in candidates {
        if let img = NSImage(contentsOfFile: path),
           let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
    }
    fatalError("Could not find SwanDiverMask.png in \(candidates)")
}

func drawSculptedSwanDiver(
    _ ctx: CGContext,
    mask: CGImage,
    center: CGPoint,
    targetWidth: CGFloat,
    rotationDegrees: CGFloat,
    fillColors: [CGColor],
    shadowColor: CGColor,
    shadowOffset: CGSize,
    shadowBlur: CGFloat
) {
    let aspect = CGFloat(mask.height) / CGFloat(mask.width)
    let targetHeight = targetWidth * aspect
    let drawRect = CGRect(
        x: -targetWidth / 2,
        y: -targetHeight / 2,
        width: targetWidth,
        height: targetHeight
    )

    // Render colored gradient diver into an offscreen layer so drop shadow / neon glow follows the crisp alpha silhouette cleanly
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let layerCtx = CGContext(
        data: nil,
        width: Int(canvasSize),
        height: Int(canvasSize),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    layerCtx.interpolationQuality = .high
    layerCtx.translateBy(x: 0, y: canvasSize)
    layerCtx.scaleBy(x: 1, y: -1)

    layerCtx.saveGState()
    layerCtx.translateBy(x: center.x, y: center.y)
    layerCtx.rotate(by: rotationDegrees * .pi / 180.0)
    // Locally flip Y so CGContext.clip(to:mask:) places mask right-side-up in flipped canvas
    layerCtx.scaleBy(x: 1, y: -1)
    layerCtx.clip(to: drawRect, mask: mask)
    let grad = CGGradient(colorsSpace: cs, colors: fillColors as CFArray, locations: nil)!
    layerCtx.drawLinearGradient(
        grad,
        start: CGPoint(x: drawRect.minX, y: drawRect.maxY),
        end: CGPoint(x: drawRect.maxX, y: drawRect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    layerCtx.restoreGState()

    guard let coloredDiver = layerCtx.makeImage() else { return }

    ctx.saveGState()
    ctx.addPath(squirclePath(in: iconRect))
    ctx.clip()
    ctx.setShadow(offset: shadowOffset, blur: shadowBlur, color: shadowColor)
    // Flip locally when drawing CGImage into Y-flipped context
    ctx.translateBy(x: 0, y: canvasSize)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(coloredDiver, in: CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))
    ctx.restoreGState()
}

// MARK: - Scuba Helmet Vector Geometry

struct HelmetPaths {
    let strokePath: CGPath
    let shellFillPath: CGPath
    let portholeRect: CGRect
    let rivetRects: [CGRect]
}

func buildHelmetGeometry(center: CGPoint, radius R: CGFloat) -> HelmetPaths {
    let p = CGMutablePath()
    let shell = CGMutablePath()
    let cx = center.x
    let cy = center.y

    // 1. Main spherical dome
    let domeRect = CGRect(x: cx - R, y: cy - R, width: R * 2, height: R * 2)
    p.addEllipse(in: domeRect)
    shell.addEllipse(in: domeRect)

    // 2. Inner porthole / viewport ring
    let innerR = R * 0.48
    let portholeRect = CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2)
    p.addEllipse(in: portholeRect)

    // 3. Top valve / crown handle (clean open arch)
    let topHalfW = R * 0.275
    let topOut = R * 0.305
    let topR = R * 0.155
    let topSin = topHalfW / R
    let topCos = sqrt(max(0, 1 - topSin * topSin))
    let topJoinY = cy - R * topCos

    let topArch = CGMutablePath()
    topArch.move(to: CGPoint(x: cx - topHalfW, y: topJoinY))
    topArch.addLine(to: CGPoint(x: cx - topHalfW, y: cy - R - topOut + topR))
    topArch.addArc(
        center: CGPoint(x: cx - topHalfW + topR, y: cy - R - topOut + topR),
        radius: topR,
        startAngle: .pi,
        endAngle: -.pi / 2,
        clockwise: false
    )
    topArch.addLine(to: CGPoint(x: cx + topHalfW - topR, y: cy - R - topOut))
    topArch.addArc(
        center: CGPoint(x: cx + topHalfW - topR, y: cy - R - topOut + topR),
        radius: topR,
        startAngle: -.pi / 2,
        endAngle: 0,
        clockwise: false
    )
    topArch.addLine(to: CGPoint(x: cx + topHalfW, y: topJoinY))
    p.addPath(topArch)

    let topFill = topArch.mutableCopy()!
    topFill.closeSubpath()
    shell.addPath(topFill)

    // 4. Left & right ear-pods
    let earHalfH = R * 0.275
    let earOut = R * 0.305
    let earR = R * 0.155
    let earSin = earHalfH / R
    let earCos = sqrt(max(0, 1 - earSin * earSin))
    let joinX = R * earCos

    let leftEar = CGMutablePath()
    leftEar.move(to: CGPoint(x: cx - joinX, y: cy - earHalfH))
    leftEar.addLine(to: CGPoint(x: cx - R - earOut + earR, y: cy - earHalfH))
    leftEar.addArc(
        center: CGPoint(x: cx - R - earOut + earR, y: cy - earHalfH + earR),
        radius: earR,
        startAngle: -.pi / 2,
        endAngle: -.pi,
        clockwise: true
    )
    leftEar.addLine(to: CGPoint(x: cx - R - earOut, y: cy + earHalfH - earR))
    leftEar.addArc(
        center: CGPoint(x: cx - R - earOut + earR, y: cy + earHalfH - earR),
        radius: earR,
        startAngle: .pi,
        endAngle: .pi / 2,
        clockwise: true
    )
    leftEar.addLine(to: CGPoint(x: cx - joinX, y: cy + earHalfH))
    p.addPath(leftEar)

    let leftEarFill = leftEar.mutableCopy()!
    leftEarFill.closeSubpath()
    shell.addPath(leftEarFill)

    let rightEar = CGMutablePath()
    rightEar.move(to: CGPoint(x: cx + joinX, y: cy - earHalfH))
    rightEar.addLine(to: CGPoint(x: cx + R + earOut - earR, y: cy - earHalfH))
    rightEar.addArc(
        center: CGPoint(x: cx + R + earOut - earR, y: cy - earHalfH + earR),
        radius: earR,
        startAngle: -.pi / 2,
        endAngle: 0,
        clockwise: false
    )
    rightEar.addLine(to: CGPoint(x: cx + R + earOut, y: cy + earHalfH - earR))
    rightEar.addArc(
        center: CGPoint(x: cx + R + earOut - earR, y: cy + earHalfH - earR),
        radius: earR,
        startAngle: 0,
        endAngle: .pi / 2,
        clockwise: false
    )
    rightEar.addLine(to: CGPoint(x: cx + joinX, y: cy + earHalfH))
    p.addPath(rightEar)

    // 5. Bottom breastplate / collar
    let collarAngle: CGFloat = 0.90
    let collarStartX = cx - R * sin(collarAngle)
    let collarStartY = cy + R * cos(collarAngle)
    let collarEndX = cx + R * sin(collarAngle)
    let collarEndY = cy + R * cos(collarAngle)
    let collarBottomY = cy + R * 1.43

    p.move(to: CGPoint(x: collarStartX, y: collarStartY))
    p.addCurve(
        to: CGPoint(x: cx, y: collarBottomY),
        control1: CGPoint(x: cx - R * 1.04, y: cy + R * 1.24),
        control2: CGPoint(x: cx - R * 0.55, y: collarBottomY)
    )
    p.addCurve(
        to: CGPoint(x: collarEndX, y: collarEndY),
        control1: CGPoint(x: cx + R * 0.55, y: collarBottomY),
        control2: CGPoint(x: cx + R * 1.04, y: cy + R * 1.24)
    )

    let rivetR = R * 0.082
    let rivetY = cy + R * 1.145
    let rivetOffsetX = R * 0.34
    let rivets = [
        CGRect(x: cx - rivetOffsetX - rivetR, y: rivetY - rivetR, width: rivetR * 2, height: rivetR * 2),
        CGRect(x: cx + rivetOffsetX - rivetR, y: rivetY - rivetR, width: rivetR * 2, height: rivetR * 2)
    ]

    return HelmetPaths(strokePath: p, shellFillPath: shell, portholeRect: portholeRect, rivetRects: rivets)
}

func drawSolidHelmet(
    _ ctx: CGContext,
    center: CGPoint,
    radius: CGFloat,
    lineWidth: CGFloat,
    strokeColor: CGColor,
    glowColor: CGColor? = nil,
    glowBlur: CGFloat = 24
) {
    let geom = buildHelmetGeometry(center: center, radius: radius)

    func renderStrokeAndRivets() {
        ctx.addPath(geom.strokePath)
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.setFillColor(strokeColor)
        for r in geom.rivetRects {
            ctx.fillEllipse(in: r)
        }
    }

    if let glow = glowColor {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: glowBlur, color: glow)
        renderStrokeAndRivets()
        ctx.restoreGState()
    }

    ctx.saveGState()
    renderStrokeAndRivets()
    ctx.restoreGState()
}

func drawColorfulOversizedMask(
    _ ctx: CGContext,
    center: CGPoint,
    radius: CGFloat,
    lineWidth: CGFloat,
    shellFillColors: [CGColor],
    portholeFillColors: [CGColor],
    portholeSheenColor: CGColor,
    strokeColors: [CGColor],
    gradStart: CGPoint,
    gradEnd: CGPoint,
    glowColor: CGColor? = nil,
    glowBlur: CGFloat = 30
) {
    let geom = buildHelmetGeometry(center: center, radius: radius)
    let sq = squirclePath(in: iconRect)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    ctx.saveGState()
    ctx.addPath(sq)
    ctx.clip()

    // 1. Rich colored gradient fill inside the helmet shell + ear pod + top crown
    ctx.saveGState()
    ctx.addPath(geom.shellFillPath)
    ctx.clip()
    let shellGrad = CGGradient(colorsSpace: cs, colors: shellFillColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(shellGrad, start: gradStart, end: gradEnd, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()

    // 2. Luminous glass-lens fill inside the circular porthole
    ctx.saveGState()
    ctx.addEllipse(in: geom.portholeRect)
    ctx.clip()
    let lensGrad = CGGradient(colorsSpace: cs, colors: portholeFillColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(
        lensGrad,
        start: CGPoint(x: geom.portholeRect.minX, y: geom.portholeRect.minY),
        end: CGPoint(x: geom.portholeRect.maxX, y: geom.portholeRect.maxY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Specular glass highlight arc on upper-left of porthole lens
    let arcCenter = CGPoint(x: geom.portholeRect.midX, y: geom.portholeRect.midY)
    let arcR = geom.portholeRect.width * 0.34
    let sheen = CGMutablePath()
    sheen.addArc(center: arcCenter, radius: arcR, startAngle: .pi * 1.06, endAngle: .pi * 1.48, clockwise: false)
    ctx.addPath(sheen)
    ctx.setStrokeColor(portholeSheenColor)
    ctx.setLineWidth(lineWidth * 0.36)
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // 3. Bold gradient-stroked helmet outline + optional colored aura
    let stroked = geom.strokePath.copy(
        strokingWithWidth: lineWidth,
        lineCap: .round,
        lineJoin: .round,
        miterLimit: 10
    )
    let combined = CGMutablePath()
    combined.addPath(stroked)
    for r in geom.rivetRects {
        combined.addEllipse(in: r)
    }

    if let glow = glowColor {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: glowBlur, color: glow)
        ctx.addPath(combined)
        ctx.setFillColor(glow)
        ctx.fillPath()
        ctx.restoreGState()
    }

    ctx.saveGState()
    ctx.addPath(combined)
    ctx.clip()
    let strokeGrad = CGGradient(colorsSpace: cs, colors: strokeColors as CFArray, locations: nil)!
    ctx.drawLinearGradient(strokeGrad, start: gradStart, end: gradEnd, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()

    ctx.restoreGState()
}

// MARK: - Render All 6 Icons

let swanDiverMask = loadSwanDiverMask()

// 1. Swan Dive · Ocean (DiverIcon.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x28D1FA), rgba(0x45A6F5), rgba(0x706AE2)],
            start: CGPoint(x: iconRect.minX, y: iconRect.minY),
            end: CGPoint(x: iconRect.maxX, y: iconRect.maxY)
        )
    )

    drawSculptedSwanDiver(
        ctx,
        mask: swanDiverMask,
        center: CGPoint(x: 516, y: 504),
        targetWidth: 740,
        rotationDegrees: 10,
        fillColors: [rgba(0x1E385D), rgba(0x0D192E)],
        shadowColor: rgba(0x0B1528, 0.30),
        shadowOffset: CGSize(width: 0, height: -10),
        shadowBlur: 18
    )

    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.25), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon.png")
}

// 2. Swan Dive · Eldritch (DiverIcon-Eldritch.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x43485E), rgba(0x25283D), rgba(0x191B2C)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )

    drawSculptedSwanDiver(
        ctx,
        mask: swanDiverMask,
        center: CGPoint(x: 516, y: 504),
        targetWidth: 740,
        rotationDegrees: 10,
        fillColors: [rgba(0x63FFB5), rgba(0x37F499), rgba(0x12CA77)],
        shadowColor: rgba(0x37F499, 0.65),
        shadowOffset: .zero,
        shadowBlur: 30
    )

    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.14), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon-Eldritch.png")
}

// 3. Scuba Helmet · Coral (DiverIcon-HelmetCoral.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x16CCF5), rgba(0x88B9D6), rgba(0xF2848E)],
            start: CGPoint(x: iconRect.minX, y: iconRect.midY),
            end: CGPoint(x: iconRect.maxX, y: iconRect.midY)
        )
    )

    let navy = rgba(0x1B2B45)
    drawSolidHelmet(
        ctx,
        center: CGPoint(x: 512, y: 496),
        radius: 256,
        lineWidth: 50,
        strokeColor: navy,
        glowColor: rgba(0x0B1528, 0.14),
        glowBlur: 14
    )

    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.28), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon-HelmetCoral.png")
}

// 4. Scuba Helmet · Abyssal (DiverIcon-HelmetAbyssal.png)
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x3B536E), rgba(0x162C46), rgba(0x071424)],
            start: CGPoint(x: iconRect.maxX, y: iconRect.minY),
            end: CGPoint(x: iconRect.minX, y: iconRect.maxY)
        )
    )

    drawSolidHelmet(
        ctx,
        center: CGPoint(x: 512, y: 496),
        radius: 256,
        lineWidth: 50,
        strokeColor: rgba(0x08E5FF),
        glowColor: rgba(0x08E5FF, 0.58),
        glowBlur: 26
    )

    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.14), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon-HelmetAbyssal.png")
}

// 5. NEW Dark Oversized Mask (DiverIcon-MaskDark.png)
// Native macOS Dark Icon platter (#242428 -> #161619) + rich cyan -> #37F499 green -> vibrant hot pink gradient!
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0x27272B), rgba(0x1B1B1F), rgba(0x151518)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )

    drawColorfulOversizedMask(
        ctx,
        center: CGPoint(x: 682, y: 694),
        radius: 442,
        lineWidth: 66,
        shellFillColors: [rgba(0x37F499, 0.28), rgba(0x04D1F9, 0.24), rgba(0xA855F7, 0.30), rgba(0xFF2E93, 0.42)],
        portholeFillColors: [rgba(0x04D1F9, 0.46), rgba(0xA855F7, 0.48), rgba(0xFF2E93, 0.66)],
        portholeSheenColor: rgba(0xFFFFFF, 0.30),
        strokeColors: [rgba(0x37F499), rgba(0x04D1F9), rgba(0xA855F7), rgba(0xFF2E93)],
        gradStart: CGPoint(x: 170, y: 210),
        gradEnd: CGPoint(x: 900, y: 900),
        glowColor: rgba(0xF43F9E, 0.38),
        glowBlur: 34
    )

    drawSquircleRim(ctx, color: rgba(0xFFFFFF, 0.16), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon-MaskDark.png")
}

// 6. NEW Light Oversized Mask (DiverIcon-MaskLight.png)
// Native macOS Light Icon platter (#FAFAFC -> #ECECF0) + signature #37F499 green -> vivid royal purple gradient!
do {
    let ctx = makeContext()
    drawSquircleBackground(
        ctx,
        style: .linearGradient(
            colors: [rgba(0xFCFCFE), rgba(0xF3F3F7), rgba(0xEAEAEF)],
            start: CGPoint(x: iconRect.midX, y: iconRect.minY),
            end: CGPoint(x: iconRect.midX, y: iconRect.maxY)
        )
    )

    drawColorfulOversizedMask(
        ctx,
        center: CGPoint(x: 682, y: 694),
        radius: 442,
        lineWidth: 66,
        shellFillColors: [rgba(0x04D1F9, 0.20), rgba(0x37F499, 0.28), rgba(0x8B5CF6, 0.30)],
        portholeFillColors: [rgba(0x37F499, 0.50), rgba(0x04D1F9, 0.40), rgba(0x7C3AED, 0.52)],
        portholeSheenColor: rgba(0xFFFFFF, 0.68),
        strokeColors: [rgba(0x04D1F9), rgba(0x37F499), rgba(0x8B5CF6), rgba(0x6D28D9)],
        gradStart: CGPoint(x: 170, y: 210),
        gradEnd: CGPoint(x: 900, y: 900),
        glowColor: rgba(0x8B5CF6, 0.20),
        glowBlur: 22
    )

    drawSquircleRim(ctx, color: rgba(0x000000, 0.08), lineWidth: 2)
    savePNG(ctx, to: "DiverIcon-MaskLight.png")
}
