import XCTest
@testable import NonogramKit

final class CatTilesTests: XCTestCase {
    private func tile(_ id: Int, _ kind: Int, layer: Int = 0, x: Int, y: Int = 0) -> CatTile {
        CatTile(id: id, kind: kind, layer: layer, x: x, y: y)
    }

    func testCoveredTileCannotBeTapped() {
        var game = CatTilesGame(levelNumber: 1, tiles: [tile(1, 0, x: 0), tile(2, 1, layer: 1, x: 1, y: 1)])
        XCTAssertFalse(game.isFree(game.board[0]))
        XCTAssertNil(game.tap(1))
        let result = game.tap(2)
        XCTAssertEqual(result?.uncovered.map(\.id), [1])
        XCTAssertNotNil(game.tap(1))
    }

    func testThreeOfAKindClearAndWin() {
        var game = CatTilesGame(levelNumber: 1, tiles: (0..<3).map { tile($0 + 1, 4, x: $0 * 2) })
        game.tap(1)
        game.tap(2)
        XCTAssertEqual(game.tray.count, 2)
        let result = game.tap(3)
        XCTAssertEqual(result?.cleared.count, 3)
        XCTAssertEqual(game.status, .won)
        XCTAssertEqual(game.stars, 3)
    }

    func testTrayKeepsSameKindsTogether() {
        var game = CatTilesGame(levelNumber: 1, tiles: [tile(1, 0, x: 0), tile(2, 1, x: 2), tile(3, 0, x: 4), tile(4, 9, x: 6)])
        game.tap(1)
        game.tap(2)
        let result = game.tap(3)
        XCTAssertEqual(result?.trayIndex, 1)
        XCTAssertEqual(game.tray.map(\.kind), [0, 0, 1])
    }

    func testFullTrayLosesAndPopOutContinues() {
        let tiles = (0..<8).map { tile($0 + 1, $0, x: $0 * 2) }
        var game = CatTilesGame(levelNumber: 1, tiles: tiles)
        for id in 1...7 { game.tap(id) }
        XCTAssertEqual(game.status, .lost)
        XCTAssertNil(game.tap(8))
        XCTAssertEqual(game.popOut().count, 3)
        XCTAssertEqual(game.status, .playing)
        XCTAssertEqual(game.tray.count, 4)
        XCTAssertNotNil(game.tap(game.stash[0].id))
        XCTAssertEqual(game.stars, 2)
    }

    func testUndoReturnsTile() {
        var game = CatTilesGame(levelNumber: 1, tiles: [tile(1, 0, x: 0), tile(2, 1, x: 2)])
        game.tap(1)
        XCTAssertTrue(game.canUndo)
        XCTAssertEqual(game.undo()?.id, 1)
        XCTAssertEqual(game.board.count, 2)
        XCTAssertTrue(game.tray.isEmpty)
        XCTAssertFalse(game.canUndo)
    }

    func testShuffleKeepsKindsAndPlaces() {
        var game = CatTilesCatalog.game(for: CatTilesCatalog.level(30))
        let before = game.board
        game.shuffle()
        XCTAssertEqual(game.board.map(\.kind).sorted(), before.map(\.kind).sorted())
        XCTAssertEqual(game.board.map(\.id), before.map(\.id))
        XCTAssertEqual(game.board.map(\.x), before.map(\.x))
    }

    func testSavedGameRoundTrip() throws {
        var game = CatTilesCatalog.game(for: CatTilesCatalog.level(12))
        if let hint = game.hint { game.tap(hint.id) }
        let data = try JSONEncoder().encode(game)
        XCTAssertEqual(try JSONDecoder().decode(CatTilesGame.self, from: data), game)
    }

    /// Her bölümün taş sayısı 3'ün katı, her kediden 3'ün katı kadar taş var, ilk bölüm kolay.
    func testLevelsAreWellFormed() {
        for number in 1...CatTilesCatalog.levelCount {
            let level = CatTilesCatalog.level(number)
            let game = CatTilesCatalog.game(for: level)
            XCTAssertEqual(game.board.count % 3, 0, "\(number)")
            XCTAssertGreaterThanOrEqual(game.board.count, 9, "\(number)")
            var counts: [Int: Int] = [:]
            for tile in game.board { counts[tile.kind, default: 0] += 1 }
            XCTAssertTrue(counts.values.allSatisfy { $0 % 3 == 0 }, "\(number)")
            XCTAssertEqual(Set(game.board.map(\.id)).count, game.board.count)
            XCTAssertTrue(game.board.allSatisfy { $0.x >= 0 && $0.x <= 2 * level.columns - 2 && $0.y >= 0 && $0.y <= 2 * level.rows - 2 },
                          "\(number)")
        }
        XCTAssertEqual(CatTilesCatalog.game(for: CatTilesCatalog.level(1)).board.count, 9)
    }

    /// Çözücü her bölümü güçlendiricisiz bitirir (ipucu bu çözümü izler).
    func testHintPlayerWinsEveryLevel() {
        var report: [String] = []
        var failed: [Int] = []
        for number in 1...CatTilesCatalog.levelCount {
            let start = CatTilesCatalog.game(for: CatTilesCatalog.level(number))
            var game = start
            let solution = CatTilesSolver.solve(start)
            for id in solution?.tiles ?? [] { game.tap(id) }
            if game.status != .won { failed.append(number) }
            var greedy = start
            while greedy.status == .playing, let hint = greedy.hint { greedy.tap(hint.id) }
            let random = Self.randomRate(number, runs: 40)
            report.append(String(format: "%3d taş %3d kedi %2d kat %d rastgele %.2f basit %@ arama %5d %@", number, game.totalTiles,
                                 CatTilesCatalog.level(number).kinds, CatTilesCatalog.level(number).layers, random,
                                 greedy.status == .won ? "+" : "-", solution?.explored ?? -1,
                                 game.status == .won ? "" : "ÇÖZÜLEMEDİ"))
        }
        print(report.joined(separator: "\n"))
        XCTAssertTrue(failed.isEmpty, "İpucuyla kazanılamayan: \(failed)")
    }

    static func randomRate(_ number: Int, runs: Int) -> Double {
        var wins = 0
        for seed in 0..<runs {
            var random = CrushRandom(seed: UInt64(seed) &+ 5)
            var game = CatTilesCatalog.game(for: CatTilesCatalog.level(number))
            while game.status == .playing, let pick = game.freeTiles.randomElement(using: &random) { game.tap(pick.id) }
            if game.status == .won { wins += 1 }
        }
        return Double(wins) / Double(runs)
    }
}
