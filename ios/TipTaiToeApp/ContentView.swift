import SwiftUI

struct ContentView: View {
  @State private var model = GameViewModel()
  @State private var selectedTab = 0
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("tip-taip-toe-native-theme-v1") private var theme = "dark"
  @AppStorage("tip-taip-toe-native-style-v1") private var uiStyle = "neon"
  @AppStorage("tip-taip-toe-native-particles-v1") private var particlesEnabled = true
  @State private var confirmsLearningReset = false
  @State private var boardRotationX: CGFloat = 6
  @State private var boardRotationY: CGFloat = -3
  @State private var dragOffset = CGSize.zero
  @State private var showParticles = true

  private var isLight: Bool { theme == "light" }
  private var activeStyle: String { Palette.validStyles.contains(uiStyle) ? uiStyle : "neon" }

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
    .onChange(of: particlesEnabled) { _, enabled in
      withAnimation(.easeInOut(duration: 0.2)) {
        showParticles = enabled
      }
    }
    .task {
      #if os(iOS)
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
      #else
        let reduceMotion = false
      #endif
      showParticles = particlesEnabled && !reduceMotion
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

          Text("Visual style")
            .font(.system(size: 14, weight: .semibold))
            .padding(.top, 8)
          HStack(spacing: 10) {
            ForEach(Palette.validStyles, id: \.self) { style in
              Button {
                uiStyle = style
              } label: {
                Text(style.capitalized)
                  .font(.system(size: 13, weight: activeStyle == style ? .semibold : .medium))
                  .padding(.horizontal, 14)
                  .padding(.vertical, 7)
                  .background(activeStyle == style ? palette.playerXBackground : palette.surface, in: Capsule())
                  .overlay(Capsule().stroke(activeStyle == style ? palette.human : palette.line, lineWidth: 1))
                  .foregroundStyle(activeStyle == style ? palette.human : palette.text)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("\(style.capitalized) style")
            }
          }

          Toggle(
            isOn: Binding(
              get: { particlesEnabled },
              set: { particlesEnabled = $0 }
            )
          ) {
            Text("Particles")
          }
          .tint(palette.accent)
          .padding(.top, 8)

          Text("Particles pause automatically when Reduce Motion is on.")
            .font(.system(size: 12))
            .foregroundStyle(palette.muted)
        }
        .padding(20)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(animatedBorder)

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
        .overlay(animatedBorder)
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
        NeonXMark(color: palette.human, size: 16)
        NeonOMark(color: palette.agent, size: 16)
      }
      .font(.system(size: 12, weight: .heavy))
      .frame(width: 40, height: 40)
      .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.line, lineWidth: 1))
      .shadow(color: palette.human.opacity(0.25), radius: 8)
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
          .shadow(color: (model.isThinking ? palette.agent : palette.human).opacity(0.7), radius: 6)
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
            .transition(.asymmetric(insertion: .scale(scale: 0.85).combined(with: .opacity), removal: .opacity))
        }
      }
      .animation(.spring(response: 0.38, dampingFraction: 0.72), value: model.isResultVisible)

      HStack {
        Button(action: model.startNewGame) {
          Label("Play again", systemImage: "arrow.up.right")
        }
        .buttonStyle(.borderedProminent)
        .tint(palette.accent)
        .shadow(color: palette.accent.opacity(0.35), radius: 12)

        Spacer()
        Text(model.starterHint)
          .font(.system(size: 11))
          .foregroundStyle(palette.muted)
          .multilineTextAlignment(.trailing)
      }
    }
    .padding(22)
    .background(palette.surface, in: RoundedRectangle(cornerRadius: 18))
    .overlay(animatedBorder)
    .shadow(color: Color.black.opacity(0.25), radius: 24, x: 0, y: 16)
  }

  private var animatedBorder: some View {
    RoundedRectangle(cornerRadius: 18)
      .stroke(palette.neonBorder, style: StrokeStyle(lineWidth: 1.5))
  }

  private var particleOverlay: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: false)) { _ in
      Canvas { ctx, size in
        guard particlesEnabled else { return }
        let colors = [palette.human, palette.agent]
        let count = 24
        let seed = CGSize(width: size.width, height: size.height)
        for i in 0..<count {
          let t = Date().timeIntervalSinceReferenceDate
          let speed = 0.2 + Double(i % 7) * 0.05
          let x = (sin(t * speed + Double(i)) * 0.5 + 0.5) * seed.width
          let y = (cos(t * speed * 0.7 + Double(i) * 1.3) * 0.5 + 0.5) * seed.height
          let opacity = 0.25 + sin(t * 2 + Double(i)) * 0.15
          let rect = CGRect(x: x, y: y, width: 5, height: 5)
          let path = Path(ellipseIn: rect)
          ctx.fill(path, with: .color(colors[i % colors.count].opacity(opacity)))
        }
      }
    }
    .allowsHitTesting(false)
    .opacity(showParticles ? 1 : 0)
  }

  private var board: some View {
    GeometryReader { geometry in
      let cellSize = (geometry.size.width - 2 * 10) / 3
      let isFinished = model.game.isFinished
      let winningLine = isFinished ? winningIndices() : nil

      ZStack {
        RoundedRectangle(cornerRadius: 18)
          .fill(palette.boardSurface)
          .overlay(
            RoundedRectangle(cornerRadius: 18)
              .stroke(palette.boardRim, lineWidth: 1)
          )
          .shadow(color: palette.agent.opacity(0.22), radius: 22, x: 0, y: 0)

        particleOverlay
          .clipShape(RoundedRectangle(cornerRadius: 18))

        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
          ForEach(0..<9, id: \.self) { index in
            let player = model.game.board[index]
            cellView(index: index, player: player, size: cellSize, isWinning: winningLine?.contains(index) ?? false)
          }
        }
        .padding(14)
      }
      .rotation3DEffect(
        .degrees(boardRotationX + dragOffset.height * 0.15),
        axis: (x: 1.0, y: 0.0, z: 0.0)
      )
      .rotation3DEffect(
        .degrees(boardRotationY + dragOffset.width * 0.15),
        axis: (x: 0.0, y: 1.0, z: 0.0)
      )
      .gesture(
        DragGesture()
          .onChanged { value in
            withAnimation(.interactiveSpring(response: 0.15, dampingFraction: 0.8)) {
              dragOffset = value.translation
            }
          }
          .onEnded { _ in
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
              dragOffset = .zero
            }
          }
      )
    }
    .aspectRatio(1, contentMode: .fit)
    .frame(maxWidth: 400)
  }

  private func cellView(index: Int, player: Player?, size: CGFloat, isWinning: Bool) -> some View {
    Button {
      model.playHuman(at: index)
      hapticImpact()
    } label: {
      ZStack {
        RoundedRectangle(cornerRadius: 13)
          .fill(palette.cell)
          .overlay(
            RoundedRectangle(cornerRadius: 13)
              .stroke(isWinning ? (player == .human ? palette.human : palette.agent) : palette.line, lineWidth: isWinning ? 2 : 1)
          )
          .shadow(color: isWinning ? (player == .human ? palette.human : palette.agent).opacity(0.55) : Color.clear, radius: 12)

        if let player {
          Group {
            if player == .human {
              NeonXMark(color: palette.human, size: size * 0.55)
            } else {
              NeonOMark(color: palette.agent, size: size * 0.55)
            }
          }
          .transition(.scale(scale: 0.4).combined(with: .opacity))
        }
      }
      .frame(width: size, height: size)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(player != nil || model.game.currentPlayer != .human || model.game.isFinished)
    .accessibilityLabel(
      "Row \(index / 3 + 1), column \(index % 3 + 1), \(player == .human ? "X" : player == .agent ? "O" : "empty")"
    )
  }

  private func winningIndices() -> [Int]? {
    let lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8],
      [0, 3, 6], [1, 4, 7], [2, 5, 8],
      [0, 4, 8], [2, 4, 6]
    ]
    for line in lines {
      if let first = model.game.board[line[0]],
         line.allSatisfy({ model.game.board[$0] == first }) {
        return line
      }
    }
    return nil
  }

  private func resultCard(for result: RoundResult) -> some View {
    VStack(spacing: 12) {
      Text("ROUND COMPLETE")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(resultColor(result))
      Text(resultTitle(result))
        .font(.system(size: 28, weight: .semibold, design: .rounded))
        .foregroundStyle(resultColor(result))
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
    .shadow(color: resultColor(result).opacity(0.25), radius: 24)
  }

  private func resultColor(_ result: RoundResult) -> Color {
    switch result {
    case .humanWin: return palette.human
    case .agentWin: return palette.agent
    case .draw: return palette.text
    }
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
    .overlay(animatedBorder)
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
    .overlay(animatedBorder)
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

  private var palette: Palette { Palette(style: activeStyle, light: isLight) }

  private func playerLabel(mark: String, name: String, description: String, color: Color)
    -> some View
  {
    HStack(spacing: 9) {
      Text(mark)
        .font(.system(size: 18, weight: .semibold, design: .rounded))
        .foregroundStyle(color)
        .frame(width: 34, height: 34)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(color.opacity(0.35), lineWidth: 1))
        .shadow(color: color.opacity(0.25), radius: 8)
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
        .shadow(color: color.opacity(0.25), radius: 10)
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
    case .agentWin: "You lost..."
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

  private func hapticImpact() {
    #if os(iOS)
      let generator = UIImpactFeedbackGenerator(style: .light)
      generator.impactOccurred()
    #endif
  }
}

private struct NeonXMark: View {
  let color: Color
  let size: CGFloat

  var body: some View {
    ZStack {
      XBar()
        .fill(color)
        .shadow(color: color.opacity(0.6), radius: size * 0.12)
        .overlay(XBar().stroke(Color.white.opacity(0.5), lineWidth: size * 0.02))
      XBar()
        .fill(color.opacity(0.4))
        .offset(x: size * 0.04, y: size * 0.04)
    }
    .frame(width: size, height: size)
  }

  private struct XBar: Shape {
    func path(in rect: CGRect) -> Path {
      let thickness = rect.width * 0.18
      var path = Path()
      path.addPath(bar(in: rect, thickness: thickness, angle: 45))
      path.addPath(bar(in: rect, thickness: thickness, angle: -45))
      return path
    }

    private func bar(in rect: CGRect, thickness: CGFloat, angle: Double) -> Path {
      var path = Path()
      let length = rect.width * 1.15
      let center = CGPoint(x: rect.midX, y: rect.midY)
      let rad = angle * .pi / 180
      let dx = cos(rad) * length / 2
      let dy = sin(rad) * length / 2
      let perpX = -sin(rad) * thickness / 2
      let perpY = cos(rad) * thickness / 2
      path.move(to: CGPoint(x: center.x - dx + perpX, y: center.y - dy + perpY))
      path.addLine(to: CGPoint(x: center.x + dx + perpX, y: center.y + dy + perpY))
      path.addLine(to: CGPoint(x: center.x + dx - perpX, y: center.y + dy - perpY))
      path.addLine(to: CGPoint(x: center.x - dx - perpX, y: center.y - dy - perpY))
      path.closeSubpath()
      return path
    }
  }
}

private struct NeonOMark: View {
  let color: Color
  let size: CGFloat

  var body: some View {
    ZStack {
      Circle()
        .stroke(color, lineWidth: size * 0.16)
        .shadow(color: color.opacity(0.6), radius: size * 0.12)
      Circle()
        .stroke(Color.white.opacity(0.45), lineWidth: size * 0.03)
        .padding(size * 0.02)
      Circle()
        .stroke(color.opacity(0.35), lineWidth: size * 0.16)
        .offset(x: size * 0.04, y: size * 0.04)
    }
    .frame(width: size, height: size)
  }
}

private struct Palette {
  static let validStyles = ["neon", "glass", "toy"]
  let style: String
  let light: Bool

  var playerXBackground: Color {
    human.opacity(light ? 0.12 : 0.16)
  }

  var background: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.93, green: 0.95, blue: 0.97) : Color(red: 0.05, green: 0.06, blue: 0.10)
    case "toy":
      return light ? Color(red: 1.0, green: 0.969, blue: 0.941) : Color(red: 0.102, green: 0.11, blue: 0.169)
    default:
      return light ? Color(red: 0.96, green: 0.97, blue: 0.99) : Color(red: 0.04, green: 0.045, blue: 0.08)
    }
  }

  var surface: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.98, green: 0.99, blue: 1).opacity(0.72) : Color(red: 0.12, green: 0.13, blue: 0.18).opacity(0.45)
    case "toy":
      return light ? Color(red: 1.0, green: 1.0, blue: 1.0) : Color(red: 0.145, green: 0.153, blue: 0.259)
    default:
      return light ? Color(red: 0.98, green: 0.99, blue: 1) : Color(red: 0.08, green: 0.09, blue: 0.14)
    }
  }

  var resultSurface: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.98, green: 0.99, blue: 1).opacity(0.78) : Color(red: 0.10, green: 0.11, blue: 0.16).opacity(0.55)
    case "toy":
      return light ? Color(red: 1.0, green: 1.0, blue: 1.0) : Color(red: 0.157, green: 0.169, blue: 0.282)
    default:
      return light ? Color(red: 0.98, green: 0.99, blue: 1) : Color(red: 0.06, green: 0.07, blue: 0.11)
    }
  }

  var boardSurface: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.96, green: 0.97, blue: 0.99).opacity(0.60) : Color(red: 0.14, green: 0.15, blue: 0.21).opacity(0.55)
    case "toy":
      return light ? Color(red: 0.953, green: 0.922, blue: 0.894) : Color(red: 0.239, green: 0.216, blue: 0.361)
    default:
      return light ? Color(red: 0.94, green: 0.96, blue: 0.99) : Color(red: 0.10, green: 0.11, blue: 0.18)
    }
  }

  var cell: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.98, green: 0.99, blue: 1).opacity(0.75) : Color(red: 0.18, green: 0.19, blue: 0.25).opacity(0.55)
    case "toy":
      return light ? Color(red: 1.0, green: 0.957, blue: 0.922) : Color(red: 0.204, green: 0.216, blue: 0.361)
    default:
      return light ? Color(red: 0.95, green: 0.97, blue: 1) : Color(red: 0.13, green: 0.14, blue: 0.22)
    }
  }

  var line: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.75, green: 0.80, blue: 0.88) : Color(red: 0.25, green: 0.27, blue: 0.36)
    case "toy":
      return light ? Color(red: 0.878, green: 0.839, blue: 0.808) : Color(red: 0.235, green: 0.247, blue: 0.388)
    default:
      return light ? Color(red: 0.80, green: 0.85, blue: 0.95) : Color(red: 0.18, green: 0.19, blue: 0.30)
    }
  }

  var boardRim: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.65, green: 0.72, blue: 0.85) : Color(red: 0.30, green: 0.32, blue: 0.42)
    case "toy":
      return light ? Color(red: 0.82, green: 0.78, blue: 0.75) : Color(red: 0.294, green: 0.306, blue: 0.459)
    default:
      return light ? Color(red: 0.70, green: 0.78, blue: 0.92) : Color(red: 0.22, green: 0.24, blue: 0.38)
    }
  }

  var text: Color {
    switch style {
    case "toy":
      return light ? Color(red: 0.165, green: 0.129, blue: 0.239) : Color(red: 1.0, green: 0.973, blue: 0.941)
    default:
      return light ? Color(red: 0.08, green: 0.10, blue: 0.17) : Color(red: 0.95, green: 0.95, blue: 0.98)
    }
  }

  var muted: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.36, green: 0.40, blue: 0.50) : Color(red: 0.60, green: 0.62, blue: 0.75)
    case "toy":
      return light ? Color(red: 0.49, green: 0.435, blue: 0.561) : Color(red: 0.69, green: 0.659, blue: 0.784)
    default:
      return light ? Color(red: 0.38, green: 0.42, blue: 0.52) : Color(red: 0.55, green: 0.57, blue: 0.72)
    }
  }

  var accent: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.77, green: 0.29, blue: 0.23) : Color(red: 0.83, green: 0.88, blue: 1)
    case "toy":
      return light ? Color(red: 1.0, green: 0.624, blue: 0.11) : Color(red: 1.0, green: 0.812, blue: 0.369)
    default:
      return light ? Color(red: 0.90, green: 0.10, blue: 0.22) : Color(red: 0.78, green: 1.0, blue: 0.24)
    }
  }

  var human: Color { accent }

  var agent: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.18, green: 0.37, blue: 0.95) : Color(red: 0.73, green: 0.52, blue: 1)
    case "toy":
      return light ? Color(red: 0.91, green: 0.243, blue: 0.549) : Color(red: 1.0, green: 0.541, blue: 0.78)
    default:
      return light ? Color(red: 0.18, green: 0.37, blue: 0.95) : Color(red: 0.73, green: 0.52, blue: 1)
    }
  }

  var neonBorder: Color {
    switch style {
    case "glass":
      return light ? Color(red: 0.77, green: 0.29, blue: 0.23).opacity(0.30) : Color(red: 0.83, green: 0.88, blue: 1).opacity(0.35)
    case "toy":
      return light ? Color(red: 1.0, green: 0.624, blue: 0.11).opacity(0.35) : Color(red: 1.0, green: 0.812, blue: 0.369).opacity(0.45)
    default:
      return light ? Color(red: 0.90, green: 0.10, blue: 0.22).opacity(0.45) : Color(red: 0.78, green: 1.0, blue: 0.24).opacity(0.45)
    }
  }
}

#Preview {
  ContentView()
}
