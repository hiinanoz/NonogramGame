import NonogramKit
import XCTest
@testable import Catgrid

@MainActor
final class CatTilesModelTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "tiles-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testProgressAndSavedGamePersist() {
        let defaults = makeDefaults()
        let model = CatTilesModel(defaults: defaults)
        XCTAssertEqual(model.currentLevel, 1)
        model.recordWin(level: 1, stars: 3, tiles: 9)
        model.recordWin(level: 1, stars: 1, tiles: 9)
        model.recordWin(level: 2, stars: 2, tiles: 126)
        model.recordTriple()
        var game = CatTilesCatalog.game(for: CatTilesCatalog.level(3))
        if let id = CatTilesSolver.hint(game) { game.tap(id) }
        model.saveGame(game)
        let reloaded = CatTilesModel(defaults: defaults)
        XCTAssertEqual(reloaded.stars(for: 1), 3, "en iyi yıldız kalır")
        XCTAssertEqual(reloaded.currentLevel, 3)
        XCTAssertEqual(reloaded.progress.triples, 1)
        XCTAssertEqual(reloaded.progress.bigWins, 1)
        XCTAssertEqual(reloaded.savedGame(for: 3), game)
        XCTAssertNil(reloaded.savedGame(for: 4))
        reloaded.reset()
        XCTAssertEqual(CatTilesModel(defaults: defaults).completedCount, 0)
    }

    func testBadges() {
        var progress = BadgeProgress()
        progress.tilesLevelsSolved = 25
        progress.tilesTriples = 120
        progress.tilesBigWins = 1
        XCTAssertTrue(Badge.tiles25.isEarned(progress))
        XCTAssertFalse(Badge.tiles50.isEarned(progress))
        XCTAssertTrue(Badge.tilesTriples100.isEarned(progress))
        XCTAssertTrue(Badge.tilesBigBoard.isEarned(progress))
        XCTAssertFalse(Badge.tilesAll.isEarned(progress), "toplam bilinmeden hepsi sayılmaz")
        XCTAssertEqual(Badge.all(in: .tiles).count, 20)
        XCTAssertEqual(Badge.all(in: .tiles).first, .tilesFirst)
    }

    /// Her bölümün kedileri kart portrelerinden; aynı bölümde iki farklı tür aynı resmi almaz.
    func testBreedsAreDistinctPerLevel() {
        for number in [1, 40, 120] {
            let level = CatTilesCatalog.level(number)
            let ids = (0..<level.kinds).map { CatTilesBreed.id(kind: $0, offset: level.paletteOffset) }
            XCTAssertEqual(Set(ids).count, level.kinds)
        }
        XCTAssertEqual(CatTilesBreed.ids.count, CatTilesCatalog.paletteSize)
    }
}
