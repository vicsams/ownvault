#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Generates an Apple HIG compliant macOS squircle AppIcon.iconset (all 10 resolutions)
// plus a crisp 256x256 in-app preview PNG from a square source artwork.

let args = CommandLine.arguments
guard args.count >= 4 else {
    fputs("Usage: generate-icns.swift <source-image> <output-iconset-dir> <output-preview-png>\n", stderr)
    exit(1)
}

let sourceURL = URL(fileURLWithPath: args[1])
let iconsetURL = URL(fileURLWithPath: args[2], isDirectory: true)
let previewURL = URL(fileURLWithPath: args[3])

guard let nsImage = NSImage(contentsOf: sourceURL),
      let cgSource = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Error: Could not load image at \(sourceURL.path)\n", stderr)
    exit(1)
}

func renderSquircleIcon(canvasSize: Int, includeHIGPadding: Bool) -> CGImage {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: canvasSize,
        height: canvasSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let size = CGFloat(canvasSize)
    let inset: CGFloat = includeHIGPadding ? size * (100.0 / 1024.0) : 0
    let tileRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = tileRect.width * 0.225
    let path = CGPath(roundedRect: tileRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Subtle macOS Dock drop shadow
    if includeHIGPadding {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -size * 0.015),
            blur: size * 0.028,
            color: CGColor(red: 0.04, green: 0.08, blue: 0.18, alpha: 0.30)
        )
        ctx.addPath(path)
        ctx.setFillColor(CGColor(red: 0.06, green: 0.10, blue: 0.22, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()
    }

    // Clip artwork cleanly to squircle
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.draw(cgSource, in: tileRect)

    // Delicate inner luminous rim for crisp edge on both Light & Dark Docks
    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.setLineWidth(max(1.0, size * 0.0025))
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 2, userInfo: [NSLocalizedDescriptionKey: "PNG encoding failed"])
    }
    try data.write(to: url)
}

try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    let rendered = renderSquircleIcon(canvasSize: px, includeHIGPadding: true)
    try writePNG(rendered, to: iconsetURL.appendingPathComponent(filename))
}

let previewImage = renderSquircleIcon(canvasSize: 512, includeHIGPadding: false)
try writePNG(previewImage, to: previewURL)

print("✓ Generated \(specs.count) iconset PNGs and preview at \(previewURL.path)")
