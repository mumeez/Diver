import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 3 else {
    fatalError("usage: prepare-icon <input-image> <output-png>")
}

let inputPath = args[1]
let outputPath = args[2]

guard let source = NSImage(contentsOfFile: inputPath)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Could not load \(inputPath)")
}

let w = source.width
let h = source.height

let context = CGContext(
    data: nil,
    width: w,
    height: h,
    bitsPerComponent: 8,
    bytesPerRow: w * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
context.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))
let pixels = context.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)

func sourceIndex(_ x: Int, _ y: Int) -> Int { (y * w + x) * 4 }
func minChannel(_ i: Int) -> Int { Int(min(pixels[i], pixels[i + 1], pixels[i + 2])) }

var minX = w
var minY = h
var maxX = -1
var maxY = -1

for y in 0..<h {
    for x in 0..<w {
        let i = sourceIndex(x, y)
        let alpha = pixels[i + 3]
        let isContent = alpha > 0 && (alpha < 255 || minChannel(i) < 245)
        guard isContent else { continue }
        minX = min(minX, x)
        minY = min(minY, y)
        maxX = max(maxX, x)
        maxY = max(maxY, y)
    }
}

guard maxX >= 0 else {
    fatalError("No visible content found in \(inputPath)")
}

let cw = maxX - minX + 1
let ch = maxY - minY + 1
var cropped = [UInt8](repeating: 0, count: cw * ch * 4)

for y in 0..<ch {
    for x in 0..<cw {
        let si = sourceIndex(minX + x, minY + y)
        let di = (y * cw + x) * 4
        for c in 0..<4 { cropped[di + c] = pixels[si + c] }
    }
}

func cropIndex(_ x: Int, _ y: Int) -> Int { (y * cw + x) * 4 }
func cropMinChannel(_ i: Int) -> Int { Int(min(cropped[i], cropped[i + 1], cropped[i + 2])) }
func isBackground(_ x: Int, _ y: Int) -> Bool {
    let i = cropIndex(x, y)
    return cropped[i + 3] == 0 || cropMinChannel(i) >= 230
}

var visited = [Bool](repeating: false, count: cw * ch)
var queue: [Int] = []

for x in 0..<cw {
    for y in [0, ch - 1] {
        let p = y * cw + x
        if !visited[p] && isBackground(x, y) {
            visited[p] = true
            queue.append(p)
        }
    }
}
for y in 0..<ch {
    for x in [0, cw - 1] {
        let p = y * cw + x
        if !visited[p] && isBackground(x, y) {
            visited[p] = true
            queue.append(p)
        }
    }
}

var head = 0
while head < queue.count {
    let p = queue[head]
    head += 1
    let x = p % cw
    let y = p / cw
    let i = p * 4
    cropped[i] = 0
    cropped[i + 1] = 0
    cropped[i + 2] = 0
    cropped[i + 3] = 0

    let neighbors = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
    for (nx, ny) in neighbors {
        guard nx >= 0, nx < cw, ny >= 0, ny < ch else { continue }
        let np = ny * cw + nx
        if !visited[np] && isBackground(nx, ny) {
            visited[np] = true
            queue.append(np)
        }
    }
}

var outputPixels = cropped
let outputContext = CGContext(
    data: &outputPixels,
    width: cw,
    height: ch,
    bitsPerComponent: 8,
    bytesPerRow: cw * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
guard let outputImage = outputContext.makeImage() else {
    fatalError("Could not create output image")
}

guard let destination = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: outputPath) as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    fatalError("Could not create output file \(outputPath)")
}
CGImageDestinationAddImage(destination, outputImage, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Could not write \(outputPath)")
}

print("Prepared \(cw)x\(ch) transparent icon from \(inputPath) -> \(outputPath)")
