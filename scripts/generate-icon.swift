#!/usr/bin/env swift
import AppKit
import Foundation

guard (2...3).contains(CommandLine.arguments.count) else {
  fputs("Usage: generate-icon.swift OUTPUT.icns [IOS_OUTPUT.png]\n", stderr)
  exit(2)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let fileManager = FileManager.default
let temporaryRoot = fileManager.temporaryDirectory
  .appendingPathComponent("BatteryBoardIcon-\(UUID().uuidString)", isDirectory: true)
let iconsetURL = temporaryRoot.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? fileManager.removeItem(at: temporaryRoot) }

func drawIcon(pixels: Int, opaqueBackground: Bool = false) throws -> Data {
  guard
    let representation = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: pixels,
      pixelsHigh: pixels,
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .deviceRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0
    ),
    let context = NSGraphicsContext(bitmapImageRep: representation)
  else { throw CocoaError(.fileWriteUnknown) }

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer { NSGraphicsContext.restoreGraphicsState() }

  if opaqueBackground {
    NSColor(calibratedRed: 0.88, green: 0.96, blue: 0.94, alpha: 1).setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: pixels, height: pixels)).fill()
  }

  NSGraphicsContext.current?.imageInterpolation = .high
  let scale = CGFloat(pixels) / 1024
  func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSRect {
    NSRect(x: x * scale, y: y * scale, width: width * scale, height: height * scale)
  }

  let shadow = NSShadow()
  shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
  shadow.shadowBlurRadius = 42 * scale
  shadow.shadowOffset = NSSize(width: 0, height: -20 * scale)
  shadow.set()

  let body = NSBezierPath(
    roundedRect: rect(142, 122, 740, 748), xRadius: 126 * scale, yRadius: 126 * scale)
  NSColor(calibratedRed: 0.06, green: 0.46, blue: 0.39, alpha: 1).setFill()
  body.fill()

  NSGraphicsContext.current?.saveGraphicsState()
  NSShadow().set()
  let terminal = NSBezierPath(
    roundedRect: rect(402, 864, 220, 66), xRadius: 25 * scale, yRadius: 25 * scale)
  NSColor(calibratedRed: 0.05, green: 0.35, blue: 0.30, alpha: 1).setFill()
  terminal.fill()

  let slots: [(CGFloat, CGFloat)] = [(676, 0.42), (496, 0.68), (316, 0.88)]
  for (y, fillAmount) in slots {
    let outline = NSBezierPath(
      roundedRect: rect(252, y, 520, 104), xRadius: 30 * scale, yRadius: 30 * scale)
    outline.lineWidth = 18 * scale
    NSColor.white.withAlphaComponent(0.94).setStroke()
    outline.stroke()

    let inset: CGFloat = 17
    let available = (520 - inset * 2) * fillAmount
    let fill = NSBezierPath(
      roundedRect: rect(252 + inset, y + inset, available, 104 - inset * 2), xRadius: 14 * scale,
      yRadius: 14 * scale)
    NSColor.white.withAlphaComponent(0.94).setFill()
    fill.fill()
  }
  NSGraphicsContext.current?.restoreGraphicsState()

  guard let png = representation.representation(using: .png, properties: [:]) else {
    throw CocoaError(.fileWriteUnknown)
  }
  return png
}

let variants: [(name: String, pixels: Int)] = [
  ("icon_16x16.png", 16),
  ("icon_16x16@2x.png", 32),
  ("icon_32x32.png", 32),
  ("icon_32x32@2x.png", 64),
  ("icon_128x128.png", 128),
  ("icon_128x128@2x.png", 256),
  ("icon_256x256.png", 256),
  ("icon_256x256@2x.png", 512),
  ("icon_512x512.png", 512),
  ("icon_512x512@2x.png", 1024),
]

for variant in variants {
  try drawIcon(pixels: variant.pixels).write(to: iconsetURL.appendingPathComponent(variant.name))
}

try fileManager.createDirectory(
  at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["--convert", "icns", "--output", outputURL.path, iconsetURL.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else { exit(process.terminationStatus) }

if CommandLine.arguments.count == 3 {
  let iOSOutputURL = URL(fileURLWithPath: CommandLine.arguments[2])
  try fileManager.createDirectory(
    at: iOSOutputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
  try drawIcon(pixels: 1024, opaqueBackground: true).write(to: iOSOutputURL)
}
