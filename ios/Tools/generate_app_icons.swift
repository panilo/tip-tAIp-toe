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
private let faviconCanvas = 64
/// macOS icons follow Apple's template: an 824 pt rounded square on a 1024 pt canvas.
private let macOSInset: CGFloat = 100
private let macOSRadius: CGFloat = 185

/// The marks sit on one row, with an even gap between them and equal margins
/// inside the tile.
private let markOffset: CGFloat = 188
private let markHalfSize: CGFloat = 107
private let markLineWidth: CGFloat = 92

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
  let offset = markOffset
  let halfSize = markHalfSize
  let lineWidth = markLineWidth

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

/// The favicon has no system mask, so the SVG draws the corner that an iOS icon
/// gets. The value is the corner radius of an iOS icon divided by its size.
private let iOSMaskRadiusRatio: CGFloat = 0.2237

/// The favicon is the iOS icon at a small size. It samples the colors of the
/// rendered image, not the palette values, because the drawing space shifts
/// them. The browser tab then shows the same pixels as the Home Screen.
private func faviconSVG(from icon: CGImage) -> String {
  let scale = CGFloat(faviconCanvas) / canvas
  let radius = canvas * iOSMaskRadiusRatio * scale
  let offset = markOffset * scale
  let halfSize = markHalfSize * scale
  let lineWidth = markLineWidth * scale
  let center = CGFloat(faviconCanvas) / 2
  let crossX = center - offset
  let circleX = center + offset

  let cross = [
    "M\(coordinate(crossX - halfSize)) \(coordinate(center - halfSize))",
    "L\(coordinate(crossX + halfSize)) \(coordinate(center + halfSize))",
    "M\(coordinate(crossX - halfSize)) \(coordinate(center + halfSize))",
    "L\(coordinate(crossX + halfSize)) \(coordinate(center - halfSize))",
  ].joined(separator: " ")

  return """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(faviconCanvas) \(faviconCanvas)">
      <defs>
        <linearGradient id="background" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color="\(icon.hexColor(x: 0, y: canvas))"/>
          <stop offset="1" stop-color="\(icon.hexColor(x: canvas, y: 0))"/>
        </linearGradient>
      </defs>
      <rect width="\(faviconCanvas)" height="\(faviconCanvas)" rx="\(coordinate(radius))" fill="url(#background)"/>
      <path d="\(cross)" fill="none" stroke="\(icon.hexColor(x: canvas / 2 - markOffset, y: canvas / 2))" stroke-width="\(coordinate(lineWidth))" stroke-linecap="round"/>
      <circle cx="\(coordinate(circleX))" cy="\(coordinate(center))" r="\(coordinate(halfSize))" fill="none" stroke="\(icon.hexColor(x: canvas / 2 + markOffset - markHalfSize, y: canvas / 2))" stroke-width="\(coordinate(lineWidth))"/>
    </svg>

    """
}

/// Formats a length the way the SVG needs it, without trailing zeros.
private func coordinate(_ value: CGFloat) -> String {
  var text = String(format: "%.3f", Double(value))
  while text.last == "0" {
    text.removeLast()
  }
  if text.last == "." {
    text.removeLast()
  }
  return text == "-0" ? "0" : text
}

extension CGImage {
  /// Reads a color at a point in the icon canvas. The point uses the 1024 pt
  /// canvas and the Core Graphics axis, with y pointing up.
  fileprivate func hexColor(x: CGFloat, y: CGFloat) -> String {
    guard let data = dataProvider?.data as Data? else {
      return "#000000"
    }
    let column = min(width - 1, max(0, Int(x)))
    let row = min(height - 1, max(0, Int(CGFloat(height) - 1 - y)))
    let offset = row * bytesPerRow + column * 4
    return String(format: "#%02x%02x%02x", data[offset], data[offset + 1], data[offset + 2])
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

let repositoryRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

private func writeText(_ text: String, to url: URL) throws {
  try text.write(to: url, atomically: true, encoding: .utf8)
}

do {
  let darkIcon = drawIcon(palette: darkPalette, shape: .fullBleed)
  try writePNG(darkIcon, to: appIconSet.appendingPathComponent("AppIcon-iOS.png"))
  try writeText(
    faviconSVG(from: darkIcon),
    to: repositoryRoot.appendingPathComponent("favicon.svg")
  )

  let lightIcon = drawIcon(palette: lightPalette, shape: .fullBleed)
  try writePNG(
    lightIcon,
    to: assetCatalog.appendingPathComponent("AppIcon-Light.appiconset/AppIcon-Light.png")
  )
  try writeText(
    faviconSVG(from: lightIcon),
    to: repositoryRoot.appendingPathComponent("favicon-light.svg")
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

  print("Generated the app icons in \(assetCatalog.path)")
  print("Generated the favicons in \(repositoryRoot.path)")
} catch {
  fputs("Could not generate app icons: \(error.localizedDescription)\n", stderr)
  exit(EXIT_FAILURE)
}
