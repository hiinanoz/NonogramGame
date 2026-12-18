import NonogramKit
import XCTest
@testable import Catgrid

@MainActor
final class YarnPopperModelTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "popper-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testProgressAndSavedGamePersist() {
        let defaults = makeDefaults()
        let model = YarnPopperModel(defaults: defaults)
        XCTAssertEqual(model.currentLevel, 1)
        model.recordWin(level: 1, stars: 3)
        model.recordWin(level: 1, stars: 1)
        model.recordShot(rescued: 2, cleared: 12)
        var game = YarnPopperGame(level: YarnPopperCatalog.level(2))
        game.shoot(angle: 90)
        model.saveGame(game)
        let reloaded = YarnPopperModel(defaults: defaults)
        XCTAssertEqual(reloaded.stars(for: 1), 3, "en iyi yıldız kalır")
        XCTAssertEqual(reloaded.currentLevel, 2)
        XCTAssertEqual(reloaded.progress.kittensRescued, 2)
        XCTAssertEqual(reloaded.progress.bestShot, 12)
        if game.status == .playing {
            XCTAssertEqual(reloaded.savedGame(for: 2), game)
        }
        XCTAssertNil(reloaded.savedGame(for: 3))
        reloaded.reset()
        XCTAssertEqual(YarnPopperModel(defaults: defaults).completedCount, 0)
    }

    func testBadges() {
        var progress = BadgeProgress()
        progress.popperLevelsSolved = 25
        progress.popperKittensRescued = 60
        progress.popperBestShot = 21
        XCTAssertTrue(Badge.popper25.isEarned(progress))
        XCTAssertFalse(Badge.popper50.isEarned(progress))
        XCTAssertTrue(Badge.popperKittens50.isEarned(progress))
        XCTAssertTrue(Badge.popperShot20.isEarned(progress))
        XCTAssertFalse(Badge.popperAll.isEarned(progress), "toplam bilinmeden hepsi sayılmaz")
        XCTAssertEqual(Badge.all(in: .popper).count, 20)
    }
}
