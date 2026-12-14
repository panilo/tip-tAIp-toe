import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private struct IconPalette {
  let backgroundTop: CGColor
  let backgroundBottom: CGColor
  let edge: CGColor
  let human: CGColor
  let agent: CGColor
}

private enum IconShape {
  /// iOS and iPadOS mask the icon themselves, so the artwork fills the canvas.
  case fullBleed
  /// macOS shows the artwork as it is, so the icon draws its own rounded square.
  case roundedSquare
}

private let canvas: CGFloat = 1024
/// macOS icons follow Apple's template: an 824 pt rounded square on a 1024 pt canvas.
private let macOSInset: CGFloat = 100
private let macOSRadius: CGFloat = 185

private func color(_ red: UInt8, _ green: UInt8, _ blue: UInt8, alpha: CGFloat = 1) -> CGColor {
  CGColor(
    red: CGFloat(red) / 255,
    green: CGFloat(green) / 255,
    blue: CGFloat(blue) / 255,
    alpha: alpha
  )
}

private func makeContext(size: Int, opaque: Bool) -> CGContext {
  let alphaInfo: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
  return CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: alphaInfo.rawValue
  )!
}

private func drawMarks(in context: CGContext, palette: IconPalette) {
  let center = CGPoint(x: canvas / 2, y: canvas / 2)
  // The two marks keep an even gap and equal margins inside the tile.
  let offset: CGFloat = 188
  let halfSize: CGFloat = 107
  let lineWidth: CGFloat = 92

  let crossCenter = CGPoint(x: center.x - offset, y: center.y)
  context.setStrokeColor(palette.human)
  context.setLineWidth(lineWidth)
  context.setLineCap(.round)
  context.move(to: CGPoint(x: crossCenter.x - halfSize, y: crossCenter.y - halfSize))
  context.addLine(to: CGPoint(x: crossCenter.x + halfSize, y: crossCenter.y + halfSize))
  context.move(to: CGPoint(x: crossCenter.x - halfSize, y: crossCenter.y + halfSize))
  context.addLine(to: CGPoint(x: crossCenter.x + halfSize, y: crossCenter.y - halfSize))
  context.strokePath()

  let circleCenter = CGPoint(x: center.x + offset, y: center.y)
  context.setStrokeColor(palette.agent)
  context.setLineWidth(lineWidth)
  context.strokeEllipse(
    in: CGRect(
      x: circleCenter.x - halfSize,
      y: circleCenter.y - halfSize,
      width: halfSize * 2,
      height: halfSize * 2
    )
  )
}

private func drawIcon(palette: IconPalette, shape: IconShape, size: Int = 1024) -> CGImage {
  let context = makeContext(size: size, opaque: shape == .fullBleed)
  let scale = CGFloat(size) / canvas
  context.scaleBy(x: scale, y: scale)
  context.setAllowsAntialiasing(true)

  let inset = shape == .roundedSquare ? macOSInset : 0
  let radius = shape == .roundedSquare ? macOSRadius : 0
  let shapeRect = CGRect(
    x: inset,
    y: inset,
    width: canvas - inset * 2,
    height: canvas - inset * 2
  )
  let shapePath = CGPath(
    roundedRect: shapeRect,
    cornerWidth: radius,
    cornerHeight: radius,
    transform: nil
  )
  let gradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [palette.backgroundTop, palette.backgroundBottom] as CFArray,
    locations: [0, 1]
  )!

  if shape == .roundedSquare {
    context.saveGState()
    context.setShadow(
      offset: CGSize(width: 0, height: -10),
      blur: 26,
      color: color(0, 0, 0, alpha: 0.24)
    )
    context.addPath(shapePath)
    context.setFillColor(palette.backgroundBottom)
    context.fillPath()
    context.restoreGState()
  }

  context.saveGState()
  if shape == .roundedSquare {
    context.addPath(shapePath)
    context.clip()
  }
  context.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: canvas),
    end: CGPoint(x: canvas, y: 0),
    options: []
  )
  context.restoreGState()

  if shape == .roundedSquare {
    context.saveGState()
    context.addPath(shapePath)
    context.clip()
    context.addPath(shapePath)
    context.setStrokeColor(palette.edge)
    context.setLineWidth(6)
    context.strokePath()
    context.restoreGState()
  }

  drawMarks(in: context, palette: palette)

  return context.makeImage()!
}

private func resized(_ image: CGImage, to size: Int) -> CGImage {
  let context = makeContext(size: size, opaque: false)
  context.interpolationQuality = .high
  context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
  return context.makeImage()!
}

private func writePNG(_ image: CGImage, to url: URL) throws {
  try FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(),
    withIntermediateDirectories: true
  )
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL,
      UTType.png.identifier as CFString,
      1,
      nil
    )
  else {
    throw CocoaError(.fileWriteUnknown)
  }
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else {
    throw CocoaError(.fileWriteUnknown)
  }
}

private let darkPalette = IconPalette(
  backgroundTop: color(43, 46, 74),
  backgroundBottom: color(12, 13, 22),
  edge: color(255, 255, 255, alpha: 0.12),
  human: color(211, 243, 107),
  agent: color(168, 149, 255)
)
private let lightPalette = IconPalette(
  backgroundTop: color(251, 252, 254),
  backgroundBottom: color(211, 222, 242),
  edge: color(0, 0, 0, alpha: 0.08),
  human: color(226, 58, 72),
  agent: color(40, 98, 232)
)

let assetCatalog = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
  .appendingPathComponent("ios/Assets.xcassets")
let appIconSet = assetCatalog.appendingPathComponent("AppIcon.appiconset")

do {
  try writePNG(
    drawIcon(palette: darkPalette, shape: .fullBleed),
    to: appIconSet.appendingPathComponent("AppIcon-iOS.png")
  )
  try writePNG(
    drawIcon(palette: lightPalette, shape: .fullBleed),
    to:
      assetCatalog
      .appendingPathComponent("AppIcon-Light.appiconset")
      .appendingPathComponent("AppIcon-Light.png")
  )

  let runtimeIcons = [("Dark", darkPalette), ("Light", lightPalette)]
  for (name, palette) in runtimeIcons {
    try writePNG(
      drawIcon(palette: palette, shape: .roundedSquare),
      to:
        assetCatalog
        .appendingPathComponent("GameIcon-\(name).imageset")
        .appendingPathComponent("GameIcon-\(name).png")
    )
  }

  let macOSIcon = drawIcon(palette: darkPalette, shape: .roundedSquare)
  for (points, scale) in [
    (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
    (256, 1), (256, 2), (512, 1), (512, 2),
  ] {
    let suffix = scale == 1 ? "" : "@2x"
    try writePNG(
      resized(macOSIcon, to: points * scale),
      to: appIconSet.appendingPathComponent("AppIcon-mac-\(points)\(suffix).png")
    )
  }

  print("Generated dark and light app icons in \(assetCatalog.path)")
} catch {
  fputs("Could not generate app icons: \(error.localizedDescription)\n", stderr)
  exit(EXIT_FAILURE)
}
