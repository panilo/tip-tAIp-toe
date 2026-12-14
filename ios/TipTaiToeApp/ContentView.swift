import SwiftUI

struct ContentView: View {
  @State private var model = GameViewModel()
  @State private var selectedTab = 0
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("tip-taip-toe-native-theme-v1") private var theme = "dark"
  @State private var confirmsLearningReset = false

  private var isLight: Bool { theme == "light" }

  var body: some View {
    TabView(selection: $selectedTab) {
      gameScreen
        .tabItem { Label("Play", systemImage: "gamecontroller") }
        .tag(0)
      statsScreen
        .tabItem { Label("Stats", systemImage: "chart.bar") }
        .tag(1)
      settingsScreen
        .tabItem { Label("Settings", systemImage: "gearshape") }
        .tag(2)
      aboutScreen
        .tabItem { Label("About", systemImage: "info.circle") }
        .tag(3)
    }
    .background(palette.background.ignoresSafeArea())
    .foregroundStyle(palette.text)
    .preferredColorScheme(isLight ? .light : .dark)
    .alert("Reset TAI's learning?", isPresented: $confirmsLearningReset) {
      Button("Cancel", role: .cancel) {}
      Button("Reset Learning", role: .destructive) {
        model.resetLearning()
      }
    } message: {
      Text(
        "TAI's saved learning and game count will be cleared. The current score will stay the same."
      )
    }
    .alert(
      "Could Not Complete Action",
      isPresented: Binding(
        get: { model.message != nil },
        set: { if !$0 { model.dismissMessage() } }
      )
    ) {
      Button("OK") { model.dismissMessage() }
    } message: {
      Text(model.message ?? "")
    }
    .onChange(of: theme) { _, newTheme in
      Task {
        await model.updateAppIcon(for: newTheme)
      }
    }
    .task {
      model.beginIfNeeded()
      #if os(macOS)
        await model.updateAppIcon(for: theme, reportFailure: false)
      #endif
    }
    #if os(macOS)
      .onChange(of: scenePhase) { _, newPhase in
        guard newPhase == .active else { return }
        Task {
          await model.updateAppIcon(for: theme, reportFailure: false)
        }
      }
    #endif
  }

  private var gameScreen: some View {
    ScrollView {
      VStack(spacing: 22) {
        header
        gamePanel
      }
      .frame(maxWidth: 540)
      .padding(.horizontal, 20)
      .padding(.vertical, 22)
      .frame(maxWidth: .infinity)
    }
    .background(palette.background.ignoresSafeArea())
  }

  private var statsScreen: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        screenHeader("STATS", title: "Your stats")
        scoreCard
        learningCard
      }
      .frame(maxWidth: 640, alignment: .leading)
      .padding(22)
      .frame(maxWidth: .infinity)
    }
    .background(palette.background.ignoresSafeArea())
  }

  private var settingsScreen: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        screenHeader("SETTINGS", title: "Make it yours")
        VStack(alignment: .leading, spacing: 12) {
          Text("APPEARANCE")
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(palette.muted)
          Toggle(
            isOn: Binding(
              get: { isLight },
              set: { theme = $0 ? "light" : "dark" }
            )
          ) {
            Label(isLight ? "Light theme" : "Dark theme", systemImage: isLight ? "sun.max" : "moon")
          }
          .tint(palette.accent)
          Text("Your theme choice is saved on this device.")
            .font(.system(size: 12))
            .foregroundStyle(palette.muted)
          #if os(macOS)
            Text("The Dock icon follows this theme while the app runs.")
              .font(.system(size: 12))
              .foregroundStyle(palette.muted)
          #else
            Text("The Home Screen icon follows this theme.")
              .font(.system(size: 12))
              .foregroundStyle(palette.muted)
          #endif
        }
        .padding(20)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.line, lineWidth: 1))

        VStack(alignment: .leading, spacing: 12) {
          Text("LEARNING DATA")
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(palette.muted)
          Text("Reset what TAI learned")
            .font(.system(size: 18, weight: .semibold, design: .rounded))
          Text("Clear TAI's saved moves and game count. This does not change your current score.")
            .font(.system(size: 12))
            .foregroundStyle(palette.muted)
          Button("Reset learning", role: .destructive) {
            confirmsLearningReset = true
          }
          .buttonStyle(.bordered)
        }
        .padding(20)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.line, lineWidth: 1))
      }
      .frame(maxWidth: 640, alignment: .leading)
      .padding(22)
      .frame(maxWidth: .infinity)
    }
    .background(palette.background.ignoresSafeArea())
  }

  private var aboutScreen: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        screenHeader("ABOUT", title: "A game that learns")
        Text(
          "Tip-tAIp-toe is a classic game against TAI, a small agent that learns from each round."
        )
        .font(.system(size: 14))
        .foregroundStyle(palette.muted)
        howItWorks
        footer
      }
      .frame(maxWidth: 640, alignment: .leading)
      .padding(22)
      .frame(maxWidth: .infinity)
    }
    .background(palette.background.ignoresSafeArea())
  }

  private var header: some View {
    ViewThatFits(in: .horizontal) {
      HStack {
        headerBrand
        Spacer()
        Text("A LITTLE GAME THAT GETS BETTER")
          .font(.system(size: 10, weight: .medium, design: .monospaced))
          .foregroundStyle(palette.muted)
        Spacer()
      }
      HStack {
        headerBrand
      }
    }
    .padding(.bottom, 14)
    .overlay(alignment: .bottom) {
      Rectangle().fill(palette.line).frame(height: 1)
    }
  }

  private func screenHeader(_ section: String, title: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(section)
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(palette.muted)
      Text(title)
        .font(.system(size: 30, weight: .semibold, design: .rounded))
    }
    .padding(.bottom, 6)
  }

  private var headerBrand: some View {
    HStack(spacing: 10) {
      HStack(spacing: 4) {
        Image(systemName: "xmark")
          .foregroundStyle(palette.human)
        Image(systemName: "circle")
          .foregroundStyle(palette.agent)
      }
      .font(.system(size: 12, weight: .heavy))
      .frame(width: 40, height: 40)
      .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.line, lineWidth: 1))
      .accessibilityHidden(true)
      Text("tip-tAIp-toe")
        .font(.system(size: 18, weight: .bold, design: .rounded))
    }
  }

  private var gamePanel: some View {
    VStack(spacing: 18) {
      HStack {
        playerLabel(mark: "X", name: "YOU", description: "human player", color: palette.human)
        Spacer()
        Text("VS")
          .font(.system(size: 10, design: .monospaced))
          .foregroundStyle(palette.muted)
        Spacer()
        playerLabel(mark: "O", name: "TAI", description: "Q-learning agent", color: palette.agent)
      }
      .padding(.bottom, 14)
      .overlay(alignment: .bottom) {
        Rectangle().fill(palette.line).frame(height: 1)
      }

      HStack(spacing: 9) {
        Circle()
          .fill(model.isThinking ? palette.agent : palette.human)
          .frame(width: 7, height: 7)
        Text(model.status)
          .font(.system(size: 13))
          .accessibilityAddTraits(.updatesFrequently)
        Spacer()
        Text("ROUND \(String(format: "%02d", model.game.round))")
          .font(.system(size: 10, weight: .medium, design: .monospaced))
          .foregroundStyle(palette.muted)
      }

      ZStack {
        board
        if let result = model.game.result, model.isResultVisible {
          resultCard(for: result)
            .padding(18)
            .transition(.scale.combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.2), value: model.isResultVisible)

      HStack {
        Button(action: model.startNewGame) {
          Label("Play again", systemImage: "arrow.up.right")
        }
        .buttonStyle(.borderedProminent)
        .tint(palette.accent)

        Spacer()
        Text(model.starterHint)
          .font(.system(size: 11))
          .foregroundStyle(palette.muted)
          .multilineTextAlignment(.trailing)
      }
    }
    .padding(22)
    .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
    .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.line, lineWidth: 1))
  }

  private var board: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
      ForEach(0..<9, id: \.self) { index in
        let player = model.game.board[index]
        Button {
          model.playHuman(at: index)
        } label: {
          GeometryReader { geometry in
            ZStack {
              RoundedRectangle(cornerRadius: 13)
                .fill(palette.cell)
              if let player {
                Text(player == .human ? "X" : "O")
                  .font(
                    .system(
                      size: min(64, geometry.size.width * 0.55), weight: .semibold, design: .rounded
                    )
                  )
                  .foregroundStyle(player == .human ? palette.human : palette.agent)
              }
            }
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(palette.line, lineWidth: 1))
            .frame(width: geometry.size.width, height: geometry.size.height)
            .contentShape(Rectangle())
          }
          .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
        .disabled(player != nil || model.game.currentPlayer != .human || model.game.isFinished)
        .accessibilityLabel(
          "Row \(index / 3 + 1), column \(index % 3 + 1), \(player == .human ? "X" : player == .agent ? "O" : "empty")"
        )
      }
    }
    .frame(maxWidth: 400)
  }

  private func resultCard(for result: RoundResult) -> some View {
    VStack(spacing: 12) {
      Text("ROUND COMPLETE")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(palette.accent)
      Text(resultTitle(result))
        .font(.system(size: 28, weight: .semibold, design: .rounded))
      Text(resultCopy(result))
        .font(.system(size: 13))
        .foregroundStyle(palette.muted)
        .multilineTextAlignment(.center)
      Button("See the board") {
        model.dismissResult()
      }
      .buttonStyle(.bordered)
      .tint(palette.accent)
    }
    .padding(22)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(palette.resultSurface.opacity(0.97), in: RoundedRectangle(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.line, lineWidth: 1))
  }

  private var scoreCard: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        eyebrow("01", "THE TALLY")
        Spacer()
        Text("THIS SESSION")
          .font(.system(size: 9, design: .monospaced))
          .foregroundStyle(palette.muted)
      }
      Text("Scoreboard")
        .font(.system(size: 22, weight: .semibold, design: .rounded))
      HStack {
        scoreItem("YOU", value: model.game.score.human, color: palette.human)
        scoreItem("TAI", value: model.game.score.agent, color: palette.agent)
        scoreItem("DRAW", value: model.game.score.draws, color: palette.muted)
      }
      Text("Scores reset when you close the app.")
        .font(.system(size: 11))
        .foregroundStyle(palette.muted)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(20)
    .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
    .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.line, lineWidth: 1))
  }

  private var learningCard: some View {
    VStack(alignment: .leading, spacing: 14) {
      Label("LEARNING IN PROGRESS", systemImage: "sparkles")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(palette.accent)
      Text("Getting to know your moves.")
        .font(.system(size: 21, weight: .semibold, design: .rounded))
      Text("TAI updates its strategy after every game. Its learning is saved on this device.")
        .font(.system(size: 12))
        .foregroundStyle(palette.muted)
      HStack {
        Text("EXPERIENCE")
        Spacer()
        Text("\(model.game.learning.completedGames) GAMES")
      }
      .font(.system(size: 9, weight: .medium, design: .monospaced))
      .foregroundStyle(palette.muted)
      ProgressView(value: min(Double(model.game.learning.completedGames) / 10, 1))
        .tint(palette.accent)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(20)
    .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
    .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.line, lineWidth: 1))
  }

  private var howItWorks: some View {
    VStack(alignment: .leading, spacing: 18) {
      eyebrow("03", "BEHIND THE MOVES")
      Text("A smarter kind of trial and error.")
        .font(.system(size: 25, weight: .semibold, design: .rounded))
      Text(
        "TAI uses Q-learning. It gives each possible move a score, then adjusts those scores based on what happens next."
      )
      .font(.system(size: 13))
      .foregroundStyle(palette.muted)
      HStack(alignment: .top, spacing: 22) {
        step(
          "01", title: "Try a move",
          detail: "TAI explores while choosing from its learned move scores.")
        step(
          "02", title: "See what happens",
          detail: "A win earns a reward. A loss teaches it what to avoid.")
        step(
          "03", title: "Remember", detail: "Its Q-table is saved on this device for your next game."
        )
      }
    }
    .padding(.vertical, 12)
  }

  private var footer: some View {
    HStack {
      Text("MADE FOR ONE MORE ROUND.")
      Spacer()
      Text("NO TRAINING DATA. JUST YOU.")
    }
    .font(.system(size: 9, weight: .medium, design: .monospaced))
    .foregroundStyle(palette.muted)
    .padding(.top, 14)
    .overlay(alignment: .top) {
      Rectangle().fill(palette.line).frame(height: 1)
    }
  }

  private var palette: Palette { Palette(light: isLight) }

  private func playerLabel(mark: String, name: String, description: String, color: Color)
    -> some View
  {
    HStack(spacing: 9) {
      Text(mark)
        .font(.system(size: 18, weight: .semibold, design: .rounded))
        .foregroundStyle(color)
        .frame(width: 34, height: 34)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
      VStack(alignment: .leading, spacing: 2) {
        Text(name).font(.system(size: 10, weight: .medium, design: .monospaced))
        Text(description).font(.system(size: 9)).foregroundStyle(palette.muted)
      }
    }
  }

  private func scoreItem(_ label: String, value: Int, color: Color) -> some View {
    VStack(spacing: 5) {
      Text("\(value)")
        .font(.system(size: 27, weight: .semibold, design: .rounded))
        .foregroundStyle(color)
      Text(label)
        .font(.system(size: 9, weight: .medium, design: .monospaced))
        .foregroundStyle(palette.muted)
    }
    .frame(maxWidth: .infinity)
  }

  private func eyebrow(_ number: String, _ text: String) -> some View {
    HStack(spacing: 7) {
      Text(number).foregroundStyle(palette.accent)
      Text(text).foregroundStyle(palette.muted)
    }
    .font(.system(size: 9, weight: .medium, design: .monospaced))
  }

  private func step(_ number: String, title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(number)
        .font(.system(size: 10, design: .monospaced))
        .foregroundStyle(palette.accent)
      Text(title).font(.system(size: 13, weight: .semibold))
      Text(detail)
        .font(.system(size: 11))
        .foregroundStyle(palette.muted)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func resultTitle(_ result: RoundResult) -> String {
    return switch result {
    case .humanWin: "You won!"
    case .agentWin: "TAI takes this round"
    case .draw: "It's a draw!"
    }
  }

  private func resultCopy(_ result: RoundResult) -> String {
    return switch result {
    case .humanWin: "TAI will remember this one."
    case .agentWin: "Ready to run it back?"
    case .draw: "Neither of you gave in."
    }
  }
}

private struct Palette {
  let light: Bool

  var background: Color {
    light ? Color(red: 0.96, green: 0.97, blue: 0.99) : Color(red: 0.06, green: 0.07, blue: 0.12)
  }
  var surface: Color { light ? .white : Color(red: 0.10, green: 0.11, blue: 0.16) }
  var resultSurface: Color {
    light ? Color(red: 0.98, green: 0.99, blue: 1) : Color(red: 0.08, green: 0.09, blue: 0.14)
  }
  var cell: Color {
    light ? Color(red: 0.92, green: 0.94, blue: 0.97) : Color(red: 0.12, green: 0.13, blue: 0.19)
  }
  var line: Color {
    light ? Color(red: 0.84, green: 0.87, blue: 0.92) : Color(red: 0.17, green: 0.18, blue: 0.25)
  }
  var text: Color {
    light ? Color(red: 0.10, green: 0.13, blue: 0.20) : Color(red: 0.94, green: 0.94, blue: 0.97)
  }
  var muted: Color {
    light ? Color(red: 0.38, green: 0.42, blue: 0.49) : Color(red: 0.59, green: 0.60, blue: 0.68)
  }
  var accent: Color {
    light ? Color(red: 0.83, green: 0.15, blue: 0.21) : Color(red: 0.83, green: 0.95, blue: 0.42)
  }
  var human: Color { accent }
  var agent: Color {
    light ? Color(red: 0.16, green: 0.36, blue: 0.83) : Color(red: 0.66, green: 0.58, blue: 1)
  }
}

#Preview {
  ContentView()
}
