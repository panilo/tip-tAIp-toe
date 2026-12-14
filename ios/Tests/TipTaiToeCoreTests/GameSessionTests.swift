import XCTest

@testable import TipTaiToeCore

final class GameSessionTests: XCTestCase {
  func testWinnerDetectionForRowsColumnsAndDiagonals() {
    let winningBoards: [[Player?]] = [
      [.human, .human, .human, .agent, nil, .agent, nil, nil, nil],
      [.agent, .human, .agent, .agent, .human, nil, nil, .human, nil],
      [.human, .agent, .agent, nil, .human, nil, nil, nil, .human],
    ]

    XCTAssertTrue(winningBoards.allSatisfy { BoardRules.winner(on: $0) == .human })
    XCTAssertNil(BoardRules.winner(on: Array(repeating: nil, count: 9)))
  }

  func testAgentTakesWinningMoveBeforeOtherMoves() {
    let board: [Player?] = [.agent, .agent, nil, .human, .human, nil, nil, nil, nil]
    XCTAssertEqual(
      AgentStrategy.chooseAction(on: board, qTable: [:], shouldExplore: true, randomChoice: 0),
      2
    )
  }

  func testAgentBlocksHumanWinningMove() {
    let board: [Player?] = [.human, .human, nil, .agent, nil, nil, .agent, nil, nil]
    XCTAssertEqual(
      AgentStrategy.chooseAction(on: board, qTable: [:], shouldExplore: true, randomChoice: 0),
      2
    )
  }

  func testHumanWinIsSavedAndHumanStartsNextGame() throws {
    var game = GameSession(
      board: [.human, .human, nil, .agent, .agent, .human, .human, .agent, nil],
      currentStarter: .human,
      currentPlayer: .human,
      learning: LearningData(completedGames: 3),
      pendingTransition: (state: "---------", action: 0)
    )
    try game.playHuman(at: 2)

    XCTAssertEqual(game.result, .humanWin)
    XCTAssertEqual(game.score.human, 1)
    XCTAssertEqual(game.learning.completedGames, 4)
    XCTAssertFalse(game.learning.qTable.isEmpty)

    game.startNewGame()
    XCTAssertEqual(game.currentStarter, .human)
    XCTAssertEqual(game.round, 2)
  }

  func testDrawAlternatesStarterAndUpdatesDrawScore() throws {
    var game = GameSession(
      board: [.human, .agent, .human, .human, .agent, .agent, .agent, .human, nil],
      currentStarter: .human,
      currentPlayer: .human
    )
    try game.playHuman(at: 8)

    XCTAssertEqual(game.result, .draw)
    XCTAssertEqual(game.score.draws, 1)
    game.startNewGame()
    XCTAssertEqual(game.currentStarter, .agent)
  }

  func testResetLearningLeavesSessionScoreIntact() throws {
    var game = GameSession(
      board: [.human, .human, nil, .agent, .agent, .human, .human, .agent, nil],
      currentStarter: .human,
      currentPlayer: .human,
      learning: LearningData(qTable: ["state": ["0": 1]], completedGames: 3)
    )
    try game.playHuman(at: 2)
    let scoreBeforeReset = game.score

    game.resetLearning()

    XCTAssertEqual(game.learning, LearningData())
    XCTAssertEqual(game.score, scoreBeforeReset)
  }

  func testLearningDataCanBePersistedAsJSON() throws {
    let learning = LearningData(qTable: ["X--------": ["4": 0.35]], completedGames: 7)
    let encoded = try JSONEncoder().encode(learning)

    XCTAssertEqual(try JSONDecoder().decode(LearningData.self, from: encoded), learning)
  }

  func testInvalidHumanMoveReportsWhyItFailed() throws {
    var game = GameSession(firstStarter: .agent)
    XCTAssertThrowsError(try game.playHuman(at: 0)) {
      XCTAssertEqual($0 as? MoveError, .wrongTurn)
    }

    try game.playAgentTurn()
    XCTAssertThrowsError(try game.playHuman(at: 99)) {
      XCTAssertEqual($0 as? MoveError, .invalidCell)
    }
  }
}
