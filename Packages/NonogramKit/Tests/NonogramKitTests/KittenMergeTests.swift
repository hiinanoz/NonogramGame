import XCTest
@testable import NonogramKit

final class KittenMergeTests: XCTestCase {
    private func levels(_ game: KittenMergeGame) -> [Int?] { game.cells.map { $0?.level } }

    private func board(_ rows: [[Int?]]) -> KittenMergeGame {
        KittenMergeGame(levels: rows.flatMap { $0 })
    }

    func testNewGameHasTwoTiles() {
        let game = KittenMergeGame(seed: 42)
        XCTAssertEqual(game.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(game.score, 0)
        XCTAssertFalse(game.isOver)
    }

    func testSameSeedSameGame() {
        var a = KittenMergeGame(seed: 7)
        var b = KittenMergeGame(seed: 7)
        for direction in [KittenMergeDirection.left, .up, .right, .down, .left, .left] {
            a.move(direction)
            b.move(direction)
        }
        XCTAssertEqual(a, b)
    }

    func testFourEqualMergeIntoTwoPairs() {
        var game = board([[0, 0, 0, 0], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        let move = game.move(.left)
        XCTAssertEqual(Array(levels(game)[0..<2]), [1, 1])
        XCTAssertEqual(move?.merges.count, 2)
        // İki birleşme: (4 + 4) × 1,5
        XCTAssertEqual(move?.points, 12)
        XCTAssertEqual(game.score, 12)
    }

    func testMergeStartsFromLeadingEdge() {
        var game = board([[0, 0, 0, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        game.move(.left)
        XCTAssertEqual(levels(game)[0], 1)
        XCTAssertEqual(levels(game)[1], 0)
        var other = board([[0, 0, 0, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        other.move(.right)
        XCTAssertEqual(levels(other)[3], 1)
        XCTAssertEqual(levels(other)[2], 0)
    }

    func testMergedTileDoesNotMergeAgain() {
        var game = board([[1, 0, 0, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        game.move(.left)
        XCTAssertEqual(levels(game)[0], 1)
        XCTAssertEqual(levels(game)[1], 1)
    }

    func testVerticalMoves() {
        var game = board([[0, nil, nil, nil], [nil, nil, nil, nil], [0, nil, nil, nil], [2, nil, nil, nil]])
        game.move(.up)
        XCTAssertEqual(levels(game)[0], 1)
        XCTAssertEqual(levels(game)[4], 2)
        var down = board([[2, nil, nil, nil], [nil, nil, nil, nil], [0, nil, nil, nil], [0, nil, nil, nil]])
        down.move(.down)
        XCTAssertEqual(levels(down)[12], 1)
        XCTAssertEqual(levels(down)[8], 2)
    }

    func testNoChangeMeansNoMoveAndNoSpawn() {
        var game = board([[0, 1, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        let before = game
        XCTAssertNil(game.move(.left))
        XCTAssertEqual(game, before)
        XCTAssertEqual(game.moves, 0)
    }

    func testMoveSpawnsOneTileWithNextLevel() {
        var game = board([[0, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        let preview = game.nextLevel
        let move = game.move(.right)
        XCTAssertEqual(move?.spawned?.level, preview)
        XCTAssertEqual(game.cells.compactMap { $0 }.count, 2)
    }

    func testSlidesAndMergesTrackIDs() {
        var game = board([[nil, 0, nil, 0], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        let first = game[0, 1]!.id
        let second = game[0, 3]!.id
        let move = game.move(.left)!
        XCTAssertEqual(move.merges, [.init(survivorID: first, consumedID: second, index: 0, level: 1)])
        XCTAssertTrue(move.slides.contains(.init(id: first, from: 1, to: 0)))
        XCTAssertTrue(move.slides.contains(.init(id: second, from: 3, to: 0)))
        XCTAssertEqual(game[0, 0]?.id, first)
    }

    func testGameOverWhenFullWithoutPairs() {
        let game = board([[0, 1, 0, 1], [1, 0, 1, 0], [0, 1, 0, 1], [1, 0, 1, 0]])
        XCTAssertTrue(game.isOver)
        let open = board([[0, 1, 0, 1], [1, 0, 1, 0], [0, 1, 0, 1], [1, 0, 1, 1]])
        XCTAssertFalse(open.isOver)
    }

    func testBestLevelAndGoal() {
        var game = board([[9, 9, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        let move = game.move(.left)
        XCTAssertEqual(move?.newBestLevel, 10)
        XCTAssertTrue(game.reachedGoal)
        XCTAssertEqual(KittenMergeGame.value(of: 10), 2048)
    }

    func testMaxLevelDoesNotMerge() {
        let top = KittenMergeGame.maxLevel
        var game = board([[top, top, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        XCTAssertFalse(game.canMove(.left))
        XCTAssertNil(game.move(.left))
    }

    func testBrushRemovesTileButNotLast() {
        var game = board([[0, 1, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil], [nil, nil, nil, nil]])
        XCTAssertNotNil(game.brush(at: 0))
        XCTAssertNil(game.brush(at: 1))
        XCTAssertEqual(game.brushesUsed, 1)
    }

    func testSpawnRatioRoughlyNinetyTen() {
        var game = KittenMergeGame(seed: 99)
        var high = 0
        var total = 0
        var directions = KittenMergeDirection.allCases.makeIterator()
        for _ in 0..<4000 {
            if game.isOver { game = KittenMergeGame(seed: UInt64(total + 1)) }
            guard let direction = directions.next() else {
                directions = KittenMergeDirection.allCases.makeIterator()
                continue
            }
            if let spawn = game.move(direction)?.spawned {
                total += 1
                if spawn.level == 1 { high += 1 }
            }
        }
        let ratio = Double(high) / Double(total)
        XCTAssertGreaterThan(ratio, 0.06)
        XCTAssertLessThan(ratio, 0.14)
    }

    func testCodableRoundTrip() throws {
        var game = KittenMergeGame(seed: 3)
        game.move(.left)
        game.move(.up)
        let data = try JSONEncoder().encode(game)
        var copy = try JSONDecoder().decode(KittenMergeGame.self, from: data)
        XCTAssertEqual(copy, game)
        // Rastgelelik de devam eder
        game.move(.right)
        copy.move(.right)
        XCTAssertEqual(copy, game)
    }

    func testCornerStrategyReachesHighLevels() {
        // Basit köşe stratejisi bir kediye (basamak 6+) ulaşabilmeli: oyun oynanabilir.
        var best = 0
        for seed in 1...5 {
            var game = KittenMergeGame(seed: UInt64(seed))
            while !game.isOver {
                if game.move(.down) != nil || game.move(.left) != nil || game.move(.right) != nil { continue }
                game.move(.up)
            }
            best = max(best, game.bestLevel)
        }
        XCTAssertGreaterThanOrEqual(best, 6)
    }
}
