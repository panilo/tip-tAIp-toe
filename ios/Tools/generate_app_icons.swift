import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private struct IconPalette {
  let backgroundTop: CGColor
  let backgroundBottom: CGColor
  let tile: CGColor
  let border: CGColor
  let human: CGColor
  let agent: CGColor
}

private func color(_ red: UInt8, _ green: UInt8, _ blue: UInt8) -> CGColor {
  CGColor(
    red: CGFloat(red) / 255,
    green: CGFloat(green) / 255,
    blue: CGFloat(blue) / 255,
    alpha: 1
  )
}

private func drawIcon(palette: IconPalette, size: Int = 1024) -> CGImage {
  let colorSpace = CGColorSpaceCreateDeviceRGB()
  let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
  )!
  let scale = CGFloat(size) / 1024
  context.scaleBy(x: scale, y: scale)

  let gradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [palette.backgroundTop, palette.backgroundBottom] as CFArray,
    locations: [0, 1]
  )!
  context.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: 0),
    end: CGPoint(x: 1024, y: 1024),
    options: []
  )

  let tile = CGRect(x: 180, y: 180, width: 664, height: 664)
  let tilePath = CGPath(
    roundedRect: tile,
    cornerWidth: 150,
    cornerHeight: 150,
    transform: nil
  )
  context.addPath(tilePath)
  context.setFillColor(palette.tile)
  context.fillPath()
  context.addPath(tilePath)
  context.setStrokeColor(palette.border)
  context.setLineWidth(22)
  context.strokePath()

  let markHalfSize: CGFloat = 54
  let xCenter = CGPoint(x: 412, y: 512)
  context.setStrokeColor(palette.human)
  context.setLineWidth(34)
  context.setLineCap(.round)
  context.move(to: CGPoint(x: xCenter.x - markHalfSize, y: xCenter.y - markHalfSize))
  context.addLine(to: CGPoint(x: xCenter.x + markHalfSize, y: xCenter.y + markHalfSize))
  context.move(to: CGPoint(x: xCenter.x - markHalfSize, y: xCenter.y + markHalfSize))
  context.addLine(to: CGPoint(x: xCenter.x + markHalfSize, y: xCenter.y - markHalfSize))
  context.strokePath()

  let agentCenter = CGPoint(x: 612, y: 512)
  context.setStrokeColor(palette.agent)
  context.setLineWidth(34)
  context.strokeEllipse(
    in: CGRect(
      x: agentCenter.x - markHalfSize,
      y: agentCenter.y - markHalfSize,
      width: markHalfSize * 2,
      height: markHalfSize * 2
    )
  )

  return context.makeImage()!
}

private func resized(_ image: CGImage, to size: Int) -> CGImage {
  let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
  )!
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

private func writeIconSet(
  _ image: CGImage,
  directory: URL,
  filename: String
) throws {
  try writePNG(image, to: directory.appendingPathComponent(filename))
}

private let darkPalette = IconPalette(
  backgroundTop: color(16, 17, 29),
  backgroundBottom: color(35, 38, 60),
  tile: color(28, 31, 49),
  border: color(65, 69, 94),
  human: color(211, 243, 107),
  agent: color(168, 149, 255)
)
private let lightPalette = IconPalette(
  backgroundTop: color(244, 246, 251),
  backgroundBottom: color(225, 232, 244),
  tile: color(255, 255, 255),
  border: color(203, 212, 227),
  human: color(229, 45, 58),
  agent: color(40, 98, 232)
)

let assetCatalog = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
  .appendingPathComponent("ios/Assets.xcassets")
let darkIcon = drawIcon(palette: darkPalette)
let lightIcon = drawIcon(palette: lightPalette)

do {
  let appIconSet = assetCatalog.appendingPathComponent("AppIcon.appiconset")
  try writeIconSet(darkIcon, directory: appIconSet, filename: "AppIcon-iOS.png")
  for (points, scale) in [
    (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
    (256, 1), (256, 2), (512, 1), (512, 2),
  ] {
    let pixels = points * scale
    let suffix = scale == 1 ? "" : "@2x"
    let filename = "AppIcon-mac-\(points)\(suffix).png"
    try writePNG(
      resized(darkIcon, to: pixels),
      to: appIconSet.appendingPathComponent(filename)
    )
  }

  try writeIconSet(
    lightIcon,
    directory: assetCatalog.appendingPathComponent("AppIcon-Light.appiconset"),
    filename: "AppIcon-Light.png"
  )
  try writeIconSet(
    darkIcon,
    directory: assetCatalog.appendingPathComponent("GameIcon-Dark.imageset"),
    filename: "GameIcon-Dark.png"
  )
  try writeIconSet(
    lightIcon,
    directory: assetCatalog.appendingPathComponent("GameIcon-Light.imageset"),
    filename: "GameIcon-Light.png"
  )
  print("Generated dark and light app icons in \(assetCatalog.path)")
} catch {
  fputs("Could not generate app icons: \(error.localizedDescription)\n", stderr)
  exit(EXIT_FAILURE)
}
