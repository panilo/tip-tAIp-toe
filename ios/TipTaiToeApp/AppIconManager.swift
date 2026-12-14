import Foundation

#if os(iOS)
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

enum AppIconError: LocalizedError {
  case alternateIconsUnavailable
  case missingAsset(String)

  var errorDescription: String? {
    switch self {
    case .alternateIconsUnavailable:
      "This device does not support alternate app icons."
    case .missingAsset(let name):
      "The app icon asset \(name) could not be loaded."
    }
  }
}

@MainActor
enum AppIconManager {
  static func update(for theme: String) async throws {
    #if os(iOS)
      let alternateIconName = theme == "light" ? "AppIcon-Light" : nil
      guard UIApplication.shared.supportsAlternateIcons else {
        throw AppIconError.alternateIconsUnavailable
      }
      guard UIApplication.shared.alternateIconName != alternateIconName else { return }
      try await UIApplication.shared.setAlternateIconName(alternateIconName)
    #elseif os(macOS)
      let assetName = theme == "light" ? "GameIcon-Light" : "GameIcon-Dark"
      guard let icon = NSImage(named: NSImage.Name(assetName)) else {
        throw AppIconError.missingAsset(assetName)
      }
      NSApplication.shared.applicationIconImage = icon
    #endif
  }
}
