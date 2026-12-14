import Foundation

public enum Player: String, Codable, Equatable, Sendable {
  case human
  case agent
}

public enum RoundResult: Equatable, Sendable {
  case humanWin
  case agentWin
  case draw
}

public struct SessionScore: Equatable, Sendable {
  public fileprivate(set) var human = 0
  public fileprivate(set) var agent = 0
  public fileprivate(set) var draws = 0

  public init() {}
}

public struct LearningData: Codable, Equatable, Sendable {
  public var qTable: [String: [String: Double]]
  public var completedGames: Int

  public init(qTable: [String: [String: Double]] = [:], completedGames: Int = 0) {
    self.qTable = qTable
    self.completedGames = max(0, completedGames)
  }
}

public enum MoveError: Error, Equatable {
  case wrongTurn
  case invalidCell
  case occupiedCell
  case gameFinished
}

public enum BoardRules {
  private static let winningLines = [
    [0, 1, 2], [3, 4, 5], [6, 7, 8],
    [0, 3, 6], [1, 4, 7], [2, 5, 8],
    [0, 4, 8], [2, 4, 6],
  ]

  public static func winner(on board: [Player?]) -> Player? {
    guard board.count == 9 else { return nil }
    return winningLines.first { line in
      guard let first = board[line[0]] else { return false }
      return line.dropFirst().allSatisfy { board[$0] == first }
    }.flatMap { board[$0[0]] }
  }

  static func winningMove(for player: Player, on board: [Player?]) -> Int? {
    for action in availableActions(on: board) {
      var nextBoard = board
      nextBoard[action] = player
      if winner(on: nextBoard) == player {
        return action
      }
    }
    return nil
  }

  static func availableActions(on board: [Player?]) -> [Int] {
    board.indices.filter { board[$0] == nil }
  }
}

enum AgentStrategy {
  static func chooseAction(
    on board: [Player?],
    qTable: [String: [String: Double]],
    shouldExplore: Bool,
    randomChoice: Int
  ) -> Int? {
    if let winningMove = BoardRules.winningMove(for: .agent, on: board) {
      return winningMove
    }
    if let blockingMove = BoardRules.winningMove(for: .human, on: board) {
      return blockingMove
    }

    let actions = BoardRules.availableActions(on: board)
    guard !actions.isEmpty else { return nil }
    if shouldExplore {
      return actions[randomChoice % actions.count]
    }

    let state = stateKey(for: board)
    let bestValue = actions.map { qValue(for: state, action: $0, in: qTable) }.max() ?? 0
    let bestActions = actions.filter { qValue(for: state, action: $0, in: qTable) == bestValue }
    return bestActions[randomChoice % bestActions.count]
  }

  private static func qValue(for state: String, action: Int, in qTable: [String: [String: Double]])
    -> Double
  {
    qTable[state]?[String(action)] ?? 0
  }

  private static func stateKey(for board: [Player?]) -> String {
    board.map { player in
      switch player {
      case .human: "X"
      case .agent: "O"
      case nil: "-"
      }
    }.joined()
  }
}

public struct GameSession: Sendable {
  public private(set) var board: [Player?] = Array(repeating: nil, count: 9)
  public private(set) var currentStarter: Player
  public private(set) var currentPlayer: Player
  public private(set) var result: RoundResult?
  public private(set) var score = SessionScore()
  public private(set) var round = 1
  public private(set) var learning: LearningData

  private var nextStarter: Player
  private var pendingTransition: (state: String, action: Int)?

  public init(learning: LearningData = LearningData(), firstStarter: Player? = nil) {
    let starter = firstStarter ?? (Bool.random() ? .human : .agent)
    self.learning = learning
    currentStarter = starter
    currentPlayer = starter
    nextStarter = starter
  }

  init(
    board: [Player?],
    currentStarter: Player,
    currentPlayer: Player,
    learning: LearningData = LearningData(),
    pendingTransition: (state: String, action: Int)? = nil
  ) {
    precondition(board.count == 9)
    self.board = board
    self.currentStarter = currentStarter
    self.currentPlayer = currentPlayer
    self.learning = learning
    self.pendingTransition = pendingTransition
    nextStarter = currentStarter
  }

  public var isFinished: Bool {
    result != nil
  }

  public mutating func playHuman(at action: Int) throws {
    try validateHumanMove(at: action)
    board[action] = .human

    if BoardRules.winner(on: board) == .human {
      finish(with: .humanWin)
    } else if BoardRules.availableActions(on: board).isEmpty {
      finish(with: .draw)
    } else {
      updatePendingTransition(reward: 0, nextBoard: board)
      currentPlayer = .agent
    }
  }

  public mutating func playAgentTurn() throws {
    guard result == nil else { throw MoveError.gameFinished }
    guard currentPlayer == .agent else { throw MoveError.wrongTurn }
    guard let action = chooseAgentAction() else { throw MoveError.gameFinished }

    let state = stateKey(for: board)
    board[action] = .agent
    pendingTransition = (state, action)

    if BoardRules.winner(on: board) == .agent {
      finish(with: .agentWin)
    } else if BoardRules.availableActions(on: board).isEmpty {
      finish(with: .draw)
    } else {
      currentPlayer = .human
    }
  }

  public mutating func startNewGame() {
    currentStarter = nextStarter
    currentPlayer = currentStarter
    board = Array(repeating: nil, count: 9)
    result = nil
    pendingTransition = nil
    round += 1
  }

  public mutating func resetLearning() {
    learning = LearningData()
  }

  private func validateHumanMove(at action: Int) throws {
    guard result == nil else { throw MoveError.gameFinished }
    guard currentPlayer == .human else { throw MoveError.wrongTurn }
    guard board.indices.contains(action) else { throw MoveError.invalidCell }
    guard board[action] == nil else { throw MoveError.occupiedCell }
  }

  private mutating func finish(with result: RoundResult) {
    self.result = result
    switch result {
    case .humanWin:
      score.human += 1
      nextStarter = .human
      updatePendingTransition(reward: -1)
    case .agentWin:
      score.agent += 1
      nextStarter = .agent
      updatePendingTransition(reward: 1)
    case .draw:
      score.draws += 1
      nextStarter = currentStarter == .human ? .agent : .human
      updatePendingTransition(reward: 0.2)
    }
    learning.completedGames += 1
  }

  private mutating func updatePendingTransition(reward: Double, nextBoard: [Player?]? = nil) {
    guard let transition = pendingTransition else { return }
    let oldValue = qValue(for: transition.state, action: transition.action)
    let futureValue =
      nextBoard.map { board in
        BoardRules.availableActions(on: board)
          .map { qValue(for: stateKey(for: board), action: $0) }
          .max() ?? 0
      } ?? 0
    let updatedValue = oldValue + 0.35 * (reward + 0.85 * futureValue - oldValue)
    learning.qTable[transition.state, default: [:]][String(transition.action)] = updatedValue
    pendingTransition = nil
  }

  private func chooseAgentAction() -> Int? {
    AgentStrategy.chooseAction(
      on: board,
      qTable: learning.qTable,
      shouldExplore: Double.random(in: 0..<1) < 0.08,
      randomChoice: Int.random(in: 0..<9)
    )
  }

  private func qValue(for state: String, action: Int) -> Double {
    learning.qTable[state]?[String(action)] ?? 0
  }

  private func stateKey(for board: [Player?]) -> String {
    board.map { player in
      switch player {
      case .human: "X"
      case .agent: "O"
      case nil: "-"
      }
    }.joined()
  }
}
