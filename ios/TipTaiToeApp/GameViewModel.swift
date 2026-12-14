import Foundation
import Observation

@MainActor
@Observable
final class GameViewModel {
  private(set) var game: GameSession
  private(set) var isThinking = false
  private(set) var isResultVisible = true
  private(set) var message: String?

  private let defaults: UserDefaults
  private var agentTask: Task<Void, Never>?

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    let learning: LearningData
    if let savedData = defaults.data(forKey: Self.learningKey) {
      do {
        learning = try JSONDecoder().decode(LearningData.self, from: savedData)
      } catch {
        learning = LearningData()
        message = "Saved learning could not be read. TAI will start fresh."
      }
    } else {
      learning = LearningData()
    }
    game = GameSession(learning: learning)
  }

  var status: String {
    if game.result != nil {
      return "Round complete"
    }
    if isThinking {
      return "TAI is thinking..."
    }
    return game.currentPlayer == .human ? "Your move. Pick a square." : "TAI starts this round."
  }

  var starterHint: String {
    game.currentStarter == .human
      ? "You start this round"
      : "TAI starts this round"
  }

  func beginIfNeeded() {
    if game.currentPlayer == .agent && !game.isFinished {
      scheduleAgentTurn()
    }
  }

  func playHuman(at index: Int) {
    do {
      try game.playHuman(at: index)
      if game.isFinished {
        isResultVisible = true
      }
      saveLearning()
      if !game.isFinished {
        scheduleAgentTurn()
      }
    } catch {
      message = "That move could not be played: \(error.localizedDescription)"
    }
  }

  func startNewGame() {
    agentTask?.cancel()
    isThinking = false
    game.startNewGame()
    isResultVisible = true
    message = nil
    beginIfNeeded()
  }

  func dismissResult() {
    isResultVisible = false
  }

  func resetLearning() {
    game.resetLearning()
    saveLearning()
  }

  func dismissMessage() {
    message = nil
  }

  func updateAppIcon(for theme: String, reportFailure: Bool = true) async {
    do {
      try await AppIconManager.update(for: theme)
    } catch is CancellationError {
      return
    } catch {
      guard reportFailure else { return }
      message = "The app icon could not be updated: \(error.localizedDescription)"
    }
  }

  private func scheduleAgentTurn() {
    guard !isThinking, !game.isFinished else { return }
    isThinking = true
    agentTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(420))
      guard !Task.isCancelled, let self else { return }
      do {
        try game.playAgentTurn()
        isThinking = false
        if game.isFinished {
          isResultVisible = true
        }
        saveLearning()
      } catch {
        isThinking = false
        message = "TAI could not make a move: \(error.localizedDescription)"
      }
    }
  }

  private func saveLearning() {
    do {
      let data = try JSONEncoder().encode(game.learning)
      defaults.set(data, forKey: Self.learningKey)
      message = nil
    } catch {
      message = "TAI learned this round, but its progress could not be saved."
    }
  }

  private static let learningKey = "tip-taip-toe-native-learning-v1"
}
