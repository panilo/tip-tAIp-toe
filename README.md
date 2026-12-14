# tip-tAIp-toe

A small, responsive tic-tac-toe game for one person and a learning agent. You play as **X** and TAI plays as **O**. TAI uses Q-learning to improve from game outcomes and saves its learned Q-table in your browser.

The project was inspired by [NinjaDuel](https://github.com/DeveloperPuneet/NinjaDuel).

## Play

No build step or package install is required.

1. Clone the repository or download its files.
2. Open `index.html` in a modern browser.
3. The first player is chosen at random. If either player wins, they start the next round. After a draw, the other player starts.
4. After a round ends, select **See the board** to dismiss the result animation and review the final position.
5. Play more rounds. TAI keeps its learning between visits in the same browser.
6. Use the theme switch in the header to change between dark and light mode. Your choice is saved in this browser. Light mode gives X a red finish and O a blue finish.

The starter rotation applies to consecutive rounds in the same page session. Refreshing the page begins a new match with a random starter.
If you press **Play again** before a round ends, the same player keeps the opening move.

You can also serve the folder with any static web server, for example:

```sh
python3 -m http.server 8000
```

Then open <http://localhost:8000>.

## How the learning works

TAI stores a Q-value for each board position and available move. After your move, it updates the value for its previous move using the reward and the best estimated value of the next position:

```text
Q(s, a) = Q(s, a) + learning_rate × (reward + discount_factor × best_next_Q - Q(s, a))
```

An agent win gives a positive reward, a human win gives a negative reward, and a draw gives a small positive reward. TAI uses an exploration rate to occasionally try another legal move; immediate wins and blocks take priority. Its Q-table is saved to `localStorage`, so learning is specific to the browser and device you use. The session scoreboard resets when the page is refreshed; the learned game count and Q-table persist.

Use **Reset what TAI learned** to clear its stored Q-table and learning count. This does not reset the current session's scoreboard.

## Project files

- `index.html` — page structure and accessible game controls.
- `style.css` — responsive layout, colors, and visual design.
- `game.js` — tic-tac-toe rules, Q-learning, and browser persistence.
- `favicon.svg` — the X/O icon shown in browser tabs. Generated from the iOS app icon.
- `favicon-light.svg` — the red-and-blue X/O icon used in light mode. Generated from the iOS app icon.
- `ios/` — native SwiftUI apps for iPhone, iPad, and Mac, plus the shared game engine and tests.

This project uses plain HTML, CSS, and JavaScript. The fonts are loaded from Google Fonts; the game itself has no runtime dependencies.

## Native Apple apps

The `ios/` folder contains the native SwiftUI apps. The iOS app runs on iPhone
and iPad. A separate target builds the Mac app.

Both apps use the same game engine. They save TAI's learning and the theme on
the device. The session score resets when you close an app.

The app icon shows X and O inside a rounded square. On iPhone and iPad, the
theme changes the Home Screen icon. iOS asks for confirmation when it changes.
On Mac, the theme changes the Dock icon while the app runs. The Mac app file in
Finder keeps the dark icon.

### Requirements

- macOS with Xcode 16 or newer.
- The iOS Simulator runtime for the iOS build and simulator runs.
- iOS 17 or newer, iPadOS 17 or newer, or macOS 14 or newer to run the apps.

The project has two schemes. Use `TipTaiToe-iOS` for iPhone and iPad. Use
`TipTaiToe-macOS` for Mac.

### Build and run in Xcode

1. Open `ios/TipTaiToe.xcodeproj` in Xcode.
2. Select the `TipTaiToe-iOS` or `TipTaiToe-macOS` scheme in the toolbar.
3. Choose a simulator for the iOS scheme. Choose **My Mac** for the macOS
   scheme.
4. Select **Product > Run** (`⌘R`). Xcode builds the app and starts it.
5. Select **Product > Build** (`⌘B`) to build without starting the app.

### Build and run from the terminal

You do not need the Xcode interface. Run all commands from the repository root.
The `-derivedDataPath build` option puts the app in a known folder. Git ignores
the `build/` folder.

Build and start the Mac app:

```sh
xcodebuild \
  -project ios/TipTaiToe.xcodeproj \
  -scheme TipTaiToe-macOS \
  -destination 'platform=macOS' \
  -derivedDataPath build \
  build

open 'build/Build/Products/Debug/TipTaiToe macOS.app'
```

Build, install, and start the iPhone or iPad app on a simulator:

```sh
xcrun simctl list devices available

xcodebuild \
  -project ios/TipTaiToe.xcodeproj \
  -scheme TipTaiToe-iOS \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build \
  build

xcrun simctl boot 'iPhone 17'
xcrun simctl install booted 'build/Build/Products/Debug-iphonesimulator/TipTaiToe iOS.app'
xcrun simctl launch booted com.panilo.tiptaiptoe.ios
```

Change `iPhone 17` to the device name from the first command. If two
simulators use the same name, use `-destination 'id=<UDID>'` and pass the UDID
to `simctl`. The `boot` command prints an error when the simulator already
runs. The install and launch commands still work.

These commands do not show the app on screen. To play the game, build and run
the app from Xcode. To check the result without a window, take a screenshot:

```sh
xcrun simctl io booted screenshot ~/Desktop/simulator.png
```

Build, install, and start the app on a connected iPhone or iPad:

```sh
xcrun devicectl list devices

xcodebuild \
  -project ios/TipTaiToe.xcodeproj \
  -scheme TipTaiToe-iOS \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  build

xcrun devicectl device install app \
  --device '<UDID>' \
  'build/Build/Products/Debug-iphoneos/TipTaiToe iOS.app'

xcrun devicectl device process launch \
  --device '<UDID>' \
  com.panilo.tiptaiptoe.ios
```

A physical device needs a signing identity. Make sure that the signing
settings of the target contain your development team. You can change the
development team in Xcode.

The iOS target supports both iPhone and iPad (`TARGETED_DEVICE_FAMILY` 1 and 2).
The layout adapts to narrow and wide windows. Both app targets compile the game
engine in `ios/Sources/TipTaiToeCore/`. The package in `ios/` runs its tests.

### Run the tests

The game-engine tests run on macOS. You do not need a simulator to run them.
Run this command from the repository root:

```sh
swift test --package-path ios
```

The tests cover win detection, agent win and block choices, learning updates,
starter rotation, reset behavior, data saving, and invalid moves. To run them
in Xcode, open `ios/Package.swift` and select **Product > Test** (`⌘U`).

### Format Swift files

Swift files use two spaces for each indentation level. The root `.editorconfig`
sets this rule. Xcode includes the `swift-format` tool.

Run this command from the repository root to format the Swift files:

```sh
xcrun swift-format format --in-place \
  ios/Package.swift \
  ios/Sources/TipTaiToeCore/GameSession.swift \
  ios/Tests/TipTaiToeCoreTests/GameSessionTests.swift \
  ios/Tools/generate_app_icons.swift \
  ios/TipTaiToeApp/*.swift
```

Run this command to check the formatting:

```sh
xcrun swift-format lint --strict \
  ios/Package.swift \
  ios/Sources/TipTaiToeCore/GameSession.swift \
  ios/Tests/TipTaiToeCoreTests/GameSessionTests.swift \
  ios/Tools/generate_app_icons.swift \
  ios/TipTaiToeApp/*.swift
```

### Generate the app icons

The iOS icon is the source of the artwork. All other icons come from it.

The asset catalog in `ios/Assets.xcassets` stores the app icons. The PNG files
and the web favicons come from `ios/Tools/generate_app_icons.swift`. Run this
command from the repository root after you change the artwork code:

```sh
swift ios/Tools/generate_app_icons.swift
```

The command writes these files:

- `ios/Assets.xcassets/AppIcon.appiconset` and `AppIcon-Light.appiconset`,
  with the iOS icon and every macOS size.
- `ios/Assets.xcassets/GameIcon-Dark.imageset` and `GameIcon-Light.imageset`,
  which set the Mac Dock icon at run time.
- `favicon.svg` and `favicon-light.svg` in the repository root.

Commit the new files with the change to the generator. Do not edit the
favicons by hand, because the next run of the command replaces them.

The generator draws two shapes of the same artwork. iOS and iPadOS icons fill
the whole canvas, because the system applies the rounded mask. Mac icons draw
their own rounded square on a transparent canvas, because the Dock shows the
image as it is.

A favicon has no system mask, so the SVG draws the rounded corners itself. It
uses the same corner fraction as an iOS icon. The generator samples the colors
from the rendered iOS icon, so the browser tab shows the same pixels as the
Home Screen.

### Debug the apps

1. Open `ios/TipTaiToe.xcodeproj` in Xcode.
2. Select `TipTaiToe-iOS` or `TipTaiToe-macOS`. Choose a simulator or **My Mac**.
3. Add breakpoints in `ios/Sources/TipTaiToeCore/GameSession.swift` to pause during game rules.
4. Add breakpoints in `ios/TipTaiToeApp/GameViewModel.swift` to pause during app actions.
5. Select **Product > Run** (`⌘R`) to start the app.
6. If the app is already running, select **Debug > Attach to Process**.
7. When the debugger pauses, inspect `game.board`, `game.currentPlayer`, or `game.learning.completedGames`.

To check the app by hand, play a round and start another one. Change the theme,
close the app, and open it again. Make sure that TAI keeps its learning and
theme, then use **Reset what TAI learned**. Make sure that the reset keeps the
current session score.
