import NonogramKit
import XCTest
@testable import Catgrid

@MainActor
final class KittenMergeModelTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "merge-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testRecordTracksHighestLevelOnce() {
        let model = KittenMergeModel(defaults: makeDefaults())
        var game = KittenMergeGame(levels: [1, 1, nil, nil] + Array(repeating: nil, count: 12))
        let move = game.move(.left)
        XCTAssertEqual(model.record(game: game, merges: move?.merges.count ?? 0), 2, "ilk Siyam: kutlama")
        XCTAssertNil(model.record(game: game, merges: 0), "aynı kedi ikinci kez kutlanmaz")
        XCTAssertEqual(model.highestLevel, 2)
        XCTAssertEqual(model.totalMerges, 1)
        XCTAssertEqual(model.bestScore, game.score)
    }

    func testSavedGameAndStatsPersist() {
        let defaults = makeDefaults()
        let model = KittenMergeModel(defaults: defaults)
        var game = KittenMergeGame(seed: 5)
        game.move(.left)
        game.move(.up)
        model.saveGame(game)
        model.record(game: game, merges: 3)
        let reloaded = KittenMergeModel(defaults: defaults)
        XCTAssertEqual(reloaded.savedGame, game)
        XCTAssertEqual(reloaded.bestCombo, 3)
        reloaded.recordFinishedGame(score: 500)
        XCTAssertNil(reloaded.savedGame)
        XCTAssertEqual(reloaded.gamesPlayed, 1)
        XCTAssertEqual(KittenMergeModel(defaults: defaults).bestScore, 500)
        reloaded.reset()
        XCTAssertEqual(KittenMergeModel(defaults: defaults).bestScore, 0)
    }

    func testBadgesFollowProgress() {
        var progress = BadgeProgress()
        progress.mergeHighestLevel = 10
        progress.mergeBestScore = 12_000
        progress.mergeBestCombo = 3
        XCTAssertTrue(Badge.mergeMaineCoon.isEarned(progress))
        XCTAssertFalse(Badge.mergeAngora.isEarned(progress))
        XCTAssertTrue(Badge.mergeScore10k.isEarned(progress))
        XCTAssertFalse(Badge.mergeScore25k.isEarned(progress))
        XCTAssertTrue(Badge.mergeTriple.isEarned(progress))
        XCTAssertEqual(Badge.all(in: .merge).count, 20)
    }

    func testLadderHasABreedForEveryLevel() {
        for level in 2...KittenMergeGame.maxLevel {
            XCTAssertNotNil(KittenMergeLadder.breed(level), "basamak \(level)")
        }
        XCTAssertEqual(KittenMergeLadder.breed(KittenMergeGame.goalLevel), "maine-coon")
        XCTAssertEqual(Set(KittenMergeLadder.breeds).count, KittenMergeLadder.breeds.count)
    }
}
