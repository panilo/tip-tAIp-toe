// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TipTaiToe",
  platforms: [
    .iOS(.v17),
    .macOS(.v14),
  ],
  products: [
    .library(name: "TipTaiToeCore", targets: ["TipTaiToeCore"])
  ],
  targets: [
    .target(name: "TipTaiToeCore"),
    .testTarget(name: "TipTaiToeCoreTests", dependencies: ["TipTaiToeCore"]),
  ]
)
