import XCTest
@testable import NonogramKit

final class YarnPopperTests: XCTestCase {
    private func cells(_ rows: [[YarnPopperCell.Kind?]]) -> [YarnPopperCell?] {
        var result = [YarnPopperCell?](repeating: nil, count: YarnPopperGame.maxRows * YarnPopperGame.columns)
        var id = 1
        for (row, kinds) in rows.enumerated() {
            for (column, kind) in kinds.enumerated() {
                guard let kind else { continue }
                result[row * YarnPopperGame.columns + column] = YarnPopperCell(id: id, kind: kind)
                id += 1
            }
        }
        return result
    }

    private func game(_ rows: [[YarnPopperCell.Kind?]], shots: Int = 20, pressure: Int? = nil) -> YarnPopperGame {
        YarnPopperGame(level: YarnPopperLevel(number: 1, cells: cells(rows), shots: shots, pressure: pressure, colorCount: 3), seed: 1)
    }

    /// Belirli bir yuvaya düşen açıyı bulur.
    private func angle(toLand slot: YarnSlot, in game: YarnPopperGame) -> Double? {
        stride(from: 10.0, through: 170, by: 0.25).first { game.trace(angle: $0).landing == slot }
    }

    func testNeighborsOnEvenAndOddRows() {
        XCTAssertEqual(Set(YarnPopperGame.neighbors(of: YarnSlot(1, 0))),
                       [YarnSlot(1, 1), YarnSlot(0, 0), YarnSlot(0, 1), YarnSlot(2, 0), YarnSlot(2, 1)])
        XCTAssertEqual(Set(YarnPopperGame.neighbors(of: YarnSlot(2, 3))),
                       [YarnSlot(2, 2), YarnSlot(2, 4), YarnSlot(1, 2), YarnSlot(1, 3), YarnSlot(3, 2), YarnSlot(3, 3)])
        // Komşular gerçekten bir çap uzaklıkta
        for slot in [YarnSlot(3, 3), YarnSlot(4, 0), YarnSlot(5, 6)] {
            for neighbor in YarnPopperGame.neighbors(of: slot) {
                let d = YarnPopperGame.center(of: slot, drops: 0).distance(to: YarnPopperGame.center(of: neighbor, drops: 0))
                XCTAssertEqual(d, 1, accuracy: 1e-9)
            }
        }
    }

    func testStraightShotLandsUnderTheBall() {
        let g = game([[.yarn(0), .yarn(0), .yarn(1), .yarn(1), .yarn(2), .yarn(2), .yarn(0), .yarn(1)]])
        let trace = g.trace(angle: 90)
        XCTAssertNotNil(trace.landing)
        XCTAssertEqual(trace.landing?.row, 1)
        XCTAssertEqual(trace.points.count, 2, "sekme yok")
    }

    func testWallBounce() {
        let g = game([[.yarn(0), nil, nil, nil, nil, nil, nil, nil]])
        let trace = g.trace(angle: 25)
        XCTAssertGreaterThan(trace.points.count, 2, "sağ duvardan sekmeli")
        XCTAssertNotNil(trace.landing)
    }

    func testEmptyBoardLandsOnCeiling() {
        var cellsRow = [YarnPopperCell.Kind?](repeating: nil, count: 8)
        cellsRow[0] = .stone
        let g = game([cellsRow])
        XCTAssertEqual(g.trace(angle: 90).landing?.row, 0)
    }

    func testThreeMatchPopsAndDetachedFall() {
        // Kırmızı (0) ikili tavanda; altında ona asılı mavi (1). Ortaya atılan kırmızı üçlü yapar.
        var g = game([
            [.yarn(2), .yarn(2), .yarn(0), .yarn(0), nil, .yarn(2), .yarn(2), .yarn(2)],
            [nil, nil, .yarn(1), nil, nil, nil, nil],
        ])
        g = YarnPopperGame(level: YarnPopperLevel(number: 1, cells: g.cells, shots: 20, pressure: nil, colorCount: 3), seed: 1)
        // Atış rengi kırmızı olsun
        while g.current != .yarn(0) { g = YarnPopperGame(level: YarnPopperLevel(number: 1, cells: g.cells, shots: 20, pressure: nil, colorCount: 3), seed: UInt64.random(in: 1...999)) }
        let target = YarnSlot(0, 4)
        guard let a = angle(toLand: target, in: g) else { return XCTFail("açı bulunamadı") }
        let result = g.shoot(angle: a)
        XCTAssertEqual(result?.popped.count, 3)
        XCTAssertEqual(result?.dropped.map(\.cell.kind), [.yarn(1)], "kırmızılara asılı mavi düşer")
    }

    func testKittenRescuedWhenSupportGoes() {
        let g0 = game([
            [nil, nil, nil, .yarn(0), .yarn(0), nil, nil, nil],
            [nil, nil, nil, .kitten, nil, nil, nil],
        ])
        var g = g0
        while g.current != .yarn(0) {
            g = YarnPopperGame(level: YarnPopperLevel(number: 1, cells: g0.cells, shots: 20, pressure: nil, colorCount: 3), seed: UInt64.random(in: 1...999))
        }
        XCTAssertEqual(g.kittensTotal, 1)
        guard let a = angle(toLand: YarnSlot(0, 5), in: g) ?? angle(toLand: YarnSlot(0, 2), in: g) else { return XCTFail("açı yok") }
        let result = g.shoot(angle: a)
        XCTAssertEqual(result?.rescued.count, 1)
        XCTAssertEqual(g.status, .won)
        XCTAssertGreaterThan(g.score, 150)
    }

    func testStoneDoesNotPopButFalls() {
        let g0 = game([
            [nil, nil, nil, .yarn(0), .yarn(0), nil, nil, nil],
            [nil, nil, nil, .stone, nil, nil, nil],
            [nil, nil, nil, .kitten, nil, nil, nil, nil],
        ])
        var g = g0
        while g.current != .yarn(0) {
            g = YarnPopperGame(level: YarnPopperLevel(number: 1, cells: g0.cells, shots: 20, pressure: nil, colorCount: 3), seed: UInt64.random(in: 1...999))
        }
        guard let a = angle(toLand: YarnSlot(0, 5), in: g) ?? angle(toLand: YarnSlot(0, 2), in: g) else { return XCTFail("açı yok") }
        let result = g.shoot(angle: a)
        XCTAssertEqual(result?.dropped.map(\.cell.kind), [.stone])
        XCTAssertEqual(result?.rescued.count, 1)
    }

    func testCeilingDropsAfterMisses() {
        var g = game([[.yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1)],
                      [nil, nil, nil, .kitten, nil, nil, nil]], pressure: 2)
        var dropped = false
        for _ in 0..<6 where g.status == .playing {
            if let r = g.shoot(angle: 30), r.ceilingDropped { dropped = true }
        }
        XCTAssertTrue(dropped || g.drops > 0 || g.status != .playing)
    }

    func testLostWhenShotsRunOut() {
        var g = game([[.yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1)],
                      [nil, nil, nil, .kitten, nil, nil, nil]], shots: 1)
        g.shoot(angle: 160)
        if g.status == .lost {
            g.addShots(5)
            XCTAssertEqual(g.status, .playing)
            XCTAssertEqual(g.shotsLeft, 5)
        }
    }

    func testSwapAndRainbow() {
        var g = game([[.yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1), .yarn(2), .yarn(0), .yarn(1)],
                      [nil, nil, nil, .kitten, nil, nil, nil]])
        let (a, b) = (g.current, g.next)
        g.swap()
        XCTAssertEqual(g.current, b)
        XCTAssertEqual(g.next, a)
        XCTAssertTrue(g.useRainbow())
        XCTAssertEqual(g.current, .rainbow)
        XCTAssertEqual(g.rainbowsUsed, 1)
    }

    func testCatalogLevelsAreValid() {
        for number in 1...YarnPopperCatalog.levelCount {
            let level = YarnPopperCatalog.level(number)
            let game = YarnPopperGame(level: level)
            let params = YarnPopperCatalog.parameters(number)
            XCTAssertGreaterThan(game.kittensTotal, 0, "bölüm \(number): yavru yok")
            XCTAssertLessThanOrEqual(game.kittensTotal, params.kittens)
            XCTAssertLessThan(game.lowestVisibleRow, YarnPopperGame.deadRow - 1, "bölüm \(number) çok derin")
            XCTAssertLessThanOrEqual(game.colorsOnBoard.count, params.colors)
            // Bütün yumaklar tavana bağlı
            var copy = game
            let detached = copy.removeDetached()
            XCTAssertTrue(detached.dropped.isEmpty && detached.rescued.isEmpty, "bölüm \(number): boşta yumak")
        }
    }

    func testLayoutIsDeterministic() {
        XCTAssertEqual(YarnPopperCatalog.layout(42, salt: 0), YarnPopperCatalog.layout(42, salt: 0))
        XCTAssertNotEqual(YarnPopperCatalog.layout(42, salt: 0), YarnPopperCatalog.layout(42, salt: 1))
    }

    func testCodable() throws {
        var g = YarnPopperGame(level: YarnPopperCatalog.level(5))
        g.shoot(angle: 80)
        let copy = try JSONDecoder().decode(YarnPopperGame.self, from: JSONEncoder().encode(g))
        XCTAssertEqual(copy, g)
    }

    func testBotWinsEarlyLevelsWithinBudget() {
        for number in [1, 2, 3, 10] {
            let level = YarnPopperCatalog.level(number)
            let used = YarnPopperBot.play(level, seed: 3)
            XCTAssertNotNil(used, "bölüm \(number)")
        }
    }

    /// Ölçülmüş tablo: her bölümün girdisi var ve örnek bölümler tablodaki atışla botla kazanılır.
    func testTunedLevelsAreWinnableWithTheirShots() {
        XCTAssertEqual(YarnPopperTuning.table.count, YarnPopperCatalog.levelCount)
        for number in [1, 15, 45, 90, 120, 150] {
            let level = YarnPopperCatalog.level(number)
            let seeds: [UInt64] = [UInt64(number) &* 7919 &+ 17, 11, 23]
            let wins = seeds.filter { seed in
                guard let used = YarnPopperBot.play(YarnPopperCatalog.level(number, salt: YarnPopperTuning.entry(number).salt, shots: 400), seed: seed) else { return false }
                return used <= level.shots
            }.count
            XCTAssertGreaterThanOrEqual(wins, 2, "bölüm \(number)")
        }
    }
}
