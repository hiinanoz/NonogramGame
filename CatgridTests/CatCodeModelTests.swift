import NonogramKit
import XCTest
@testable import Catgrid

@MainActor
final class CatCodeModelTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "catcode-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func solved(level: Int, wrongFirst: Bool) -> CatCodeGame {
        var game = CatCodeCatalog.game(level: level)
        if wrongFirst {
            let wrong = (0..<game.rules.slots).map { (game.code[$0] + 1) % game.rules.cats }
            if game.isValid(wrong) { game.submit(wrong) }
        }
        game.submit(game.code)
        return game
    }

    func testWinsAndSavedGamePersist() {
        let defaults = makeDefaults()
        let model = CatCodeModel(defaults: defaults)
        XCTAssertEqual(model.currentLevel, 1)
        let first = solved(level: 1, wrongFirst: false)
        XCTAssertEqual(first.status, .won)
        model.recordWin(game: first, day: nil)
        var playing = CatCodeCatalog.game(level: 2)
        playing.revealBox()
        model.saveGame(playing, day: nil)

        let reloaded = CatCodeModel(defaults: defaults)
        XCTAssertEqual(reloaded.stars(for: 1), 3)
        XCTAssertEqual(reloaded.currentLevel, 2)
        XCTAssertEqual(reloaded.progress.solvedFirstTry, 1)
        XCTAssertEqual(reloaded.progress.solvedInThree, 1)
        XCTAssertEqual(reloaded.progress.solvedWithoutHints, 1)
        XCTAssertEqual(reloaded.savedGame(level: 2, day: nil), playing)
        XCTAssertNil(reloaded.savedGame(level: 3, day: nil))
        XCTAssertNil(reloaded.savedGame(level: 2, day: 5), "günlük kayıt bölüm kaydına karışmaz")
    }

    func testSuggestionDoesNotCountAsHintFree() {
        let model = CatCodeModel(defaults: makeDefaults())
        model.recordWin(game: solved(level: 1, wrongFirst: true), day: nil, usedSuggestion: true)
        XCTAssertEqual(model.progress.solvedWithoutHints, 0)
        XCTAssertEqual(model.progress.solvedFirstTry, 0)
    }

    func testDailyStreak() {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        let model = CatCodeModel(defaults: makeDefaults(), today: { date })
        for _ in 0..<3 {
            var daily = CatCodeCatalog.daily(dayNumber: model.todayNumber)
            daily.submit(daily.code)
            model.recordWin(game: daily, day: model.todayNumber)
            XCTAssertTrue(model.isTodaySolved)
            date = date.addingTimeInterval(86_400)
        }
        XCTAssertFalse(model.isTodaySolved)
        XCTAssertEqual(model.dailyStreak, 3, "bugün henüz çözülmediyse dünkü seri sürer")
        XCTAssertEqual(model.bestDailyStreak, 3)
        date = date.addingTimeInterval(86_400 * 2)
        XCTAssertEqual(model.dailyStreak, 0)
        XCTAssertEqual(model.bestDailyStreak, 3)
        XCTAssertEqual(model.completedCount, 0, "günlük şifre bölüm sayılmaz")
    }

    func testTierRangesCoverCatalog() {
        let all = (0..<4).flatMap { Array(CatCodeModel.tierRange($0)) }
        XCTAssertEqual(all, Array(1...CatCodeCatalog.levelCount))
        for tier in 0..<4 {
            for level in CatCodeModel.tierRange(tier) {
                XCTAssertEqual(CatCodeCatalog.tier(of: level), tier)
            }
        }
    }

    func testResetClearsEverything() {
        let model = CatCodeModel(defaults: makeDefaults())
        model.recordWin(game: solved(level: 1, wrongFirst: false), day: nil)
        model.markRulesSeen()
        model.reset()
        XCTAssertEqual(model.completedCount, 0)
        XCTAssertFalse(model.hasSeenRules)
        XCTAssertNil(model.savedGame)
    }
}
