import SwiftUI

@main
struct TipTaiToeApp: App {
  var body: some Scene {
    WindowGroup {
      ContentView()
        #if os(macOS)
          .frame(minWidth: 720, minHeight: 760)
        #endif
    }
  }
}
