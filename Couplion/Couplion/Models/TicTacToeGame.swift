import Foundation

enum TTTMark: String, Equatable { case x = "X", o = "O"
    var other: TTTMark { self == .x ? .o : .x }
}

enum TTTResult: Equatable { case inProgress, win(TTTMark, line: [Int]), draw }

/// Pure Tic-Tac-Toe rules. TODO(backend): move move-validation to the server (authoritative moves).
struct TicTacToeGame: Equatable {
    private(set) var board: [TTTMark?] = Array(repeating: nil, count: 9)
    private(set) var current: TTTMark = .x

    static let lines = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]]

    var result: TTTResult {
        for l in Self.lines {
            if let m = board[l[0]], board[l[1]] == m, board[l[2]] == m { return .win(m, line: l) }
        }
        return board.allSatisfy { $0 != nil } ? .draw : .inProgress
    }

    var isOver: Bool { result != .inProgress }

    /// Returns true if the move was legal and applied.
    @discardableResult
    mutating func play(_ index: Int) -> Bool {
        guard board.indices.contains(index), board[index] == nil, !isOver else { return false }
        board[index] = current
        if !isOver { current = current.other }
        return true
    }

    mutating func reset() { self = TicTacToeGame() }
}

// MARK: - Online (server) state

/// Wire form of a Tic-Tac-Toe game stored in `game_sessions.state`. Cells are "X", "O" or "".
struct TTTState: Codable, Equatable {
    var board: [String]
    var current: String
}

extension TicTacToeGame {
    var state: TTTState {
        TTTState(board: board.map { $0?.rawValue ?? "" }, current: current.rawValue)
    }

    /// Restores a game from server state; returns nil if the payload is malformed.
    init?(state: TTTState) {
        guard state.board.count == 9, let cur = TTTMark(rawValue: state.current) else { return nil }
        var cells: [TTTMark?] = []
        for c in state.board {
            if c.isEmpty { cells.append(nil) } else if let m = TTTMark(rawValue: c) { cells.append(m) } else { return nil }
        }
        self.init()
        board = cells
        current = cur
    }
}
