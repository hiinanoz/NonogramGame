import NonogramKit
import XCTest
@testable import Catgrid

@MainActor
final class AppModelTests: XCTestCase {
    func makeModel() throws -> AppModel {
        let catalog = try LevelCatalog(chapters: [
            Chapter(id: "tutorial", kind: .tutorial, title: ["en": "School"], expectedPuzzleCount: 2,
                    puzzles: [Puzzle(id: "t1", pattern: ["#"]), Puzzle(id: "t2", pattern: ["#"])]),
            Chapter(id: "siamese", kind: .breed, title: ["en": "Siamese"], expectedPuzzleCount: 30,
                    puzzles: [Puzzle(id: "s1", pattern: ["#"])],
                    card: BreedCard(number: 1, rarity: .common, origin: ["en": "Thailand"], lifespan: "15",
                                    coat: ["en": "Short"], stats: .init(energy: 1, affection: 1, playfulness: 1, grooming: 1),
                                    fact: ["en": "Talkative"]),
                    premiumPuzzles: [Puzzle(id: "sp1", pattern: ["#"]), Puzzle(id: "sp2", pattern: ["#"])]),
        ])
        return AppModel(catalog: catalog, progress: .inMemory())
    }

    func completion(_ id: String) -> PuzzleCompletion {
        PuzzleCompletion(puzzleID: id, completedAt: Date(), elapsed: 10, mistakes: 0)
    }

    func testSummarizesProgress() throws {
        let model = try makeModel()
        XCTAssertEqual(model.completedCount, 0)
        XCTAssertEqual(model.progression.nextPlayable?.id, "t1")

        model.record(completion("t1"))
        XCTAssertEqual(model.completedCount, 1)
        XCTAssertEqual(model.progression.nextPlayable?.id, "t2")
    }

    func testResumesMostRecentSavedGame() throws {
        let model = try makeModel()
        model.record(completion("t1"))
        XCTAssertEqual(model.resumablePuzzle?.id, "t2")

        // t1 tekrar oynanıp yarım bırakılırsa "Devam Et" ona döner
        let t1 = try XCTUnwrap(model.catalog.puzzle(withID: "t1"))
        var game = NonogramGame(puzzle: t1, rules: GameRules(checksMoves: false))
        game.mark(.crossed, at: GridPosition(row: 0, column: 0))
        model.progress.saveGame(game.snapshot)
        XCTAssertEqual(model.resumablePuzzle?.id, "t1")
    }

    func testCollectsBreedWhenAllPuzzlesSolved() throws {
        let model = try makeModel()
        XCTAssertEqual(model.breeds.map(\.id), ["siamese"])
        XCTAssertTrue(model.collectedBreeds.isEmpty)

        model.record(completion("t1"))
        model.record(completion("t2"))
        XCTAssertTrue(model.collectedBreeds.isEmpty) // eğitim koleksiyona sayılmaz

        model.record(completion("s1"))
        XCTAssertEqual(model.collectedBreeds.map(\.id), ["siamese"])
        XCTAssertFalse(model.hasUnmetBreeds)
    }

    func testGoldenCardNeedsEveryPremiumPuzzle() throws {
        let model = try makeModel()
        let siamese = try XCTUnwrap(model.chapter(withID: "siamese"))
        model.record(completion("sp1"))
        XCTAssertFalse(model.isGoldenCollected(siamese))
        XCTAssertEqual(model.completedCount, 0, "Premium bulmacalar normal ilerlemeye sayılmaz")

        model.record(completion("sp2"))
        XCTAssertTrue(model.isGoldenCollected(siamese))
        // Normal kart henüz yokken de Altın Kart koleksiyonda görünür
        XCTAssertEqual(model.collectedCards.map(\.id), ["siamese#golden"])

        model.record(completion("t1"))
        model.record(completion("t2"))
        model.record(completion("s1"))
        XCTAssertEqual(model.collectedCards.map(\.id), ["siamese", "siamese#golden"])
        XCTAssertEqual(model.goldenBreeds.map(\.id), ["siamese"])
    }

    func testGiftedBreedOpensGoldenPuzzlesWhenFinished() throws {
        let catalog = try LevelCatalog(chapters: [
            Chapter(id: AppModel.giftedGoldenBreedID, kind: .breed, title: ["en": "British Shorthair"], expectedPuzzleCount: 1,
                    puzzles: [Puzzle(id: "b1", pattern: ["#"])],
                    premiumPuzzles: [Puzzle(id: "bp1", pattern: ["#"])]),
        ])
        let model = AppModel(catalog: catalog, progress: .inMemory())
        let gifted = catalog.chapters[0]
        XCTAssertTrue(model.isGoldenGift(gifted))
        XCTAssertFalse(model.canPlayGolden(gifted, isPremium: false), "Tür bitmeden hediye açılmaz")
        XCTAssertTrue(model.canPlayGolden(gifted, isPremium: true))

        model.record(completion("b1"))
        XCTAssertTrue(model.canPlayGolden(gifted, isPremium: false))

        let other = try makeModel()
        other.record(completion("t1"))
        other.record(completion("t2"))
        other.record(completion("s1"))
        let siamese = other.catalog.chapters[1]
        XCTAssertFalse(other.isGoldenGift(siamese))
        XCTAssertFalse(other.canPlayGolden(siamese, isPremium: false), "Diğer türler Premium ister")
    }

    func testNumbersPremiumPuzzlesSeparately() throws {
        let model = try makeModel()
        let sp2 = try XCTUnwrap(model.catalog.puzzle(withID: "sp2"))
        let sp1 = try XCTUnwrap(model.catalog.puzzle(withID: "sp1"))
        XCTAssertEqual(model.number(of: sp2), 2)
        XCTAssertEqual(model.nextPuzzle(after: sp1)?.id, "sp2")
        XCTAssertNil(model.nextPuzzle(after: sp2))
    }

    func testResetClearsProgress() throws {
        let model = try makeModel()
        model.record(completion("t1"))
        model.resetProgress()
        XCTAssertEqual(model.completedCount, 0)
        XCTAssertEqual(model.progression.nextPlayable?.id, "t1")
    }

    func testNumbersPuzzlesWithinChapter() throws {
        let model = try makeModel()
        let s1 = try XCTUnwrap(model.catalog.puzzle(withID: "s1"))
        let t2 = try XCTUnwrap(model.catalog.puzzle(withID: "t2"))
        XCTAssertEqual(model.number(of: s1), 1)
        XCTAssertEqual(model.number(of: t2), 2)
        XCTAssertEqual(model.nextPuzzle(after: t2)?.id, "s1")
        XCTAssertEqual(model.chapter(withID: "siamese")?.puzzles.count, 1)
    }
    /// Yıldızlar en iyi çözümü tutar; daha kötü bir tekrar düşürmez.
    func testKeepsBestStars() throws {
        let model = try makeModel()
        let puzzle = try XCTUnwrap(model.catalog.puzzle(withID: "t1"))
        XCTAssertNil(model.stars(for: puzzle))

        let slow = model.record(PuzzleCompletion(puzzleID: "t1", completedAt: Date(), elapsed: 30, mistakes: 1))
        XCTAssertEqual(slow.stars, 2)
        XCTAssertEqual(model.stars(for: puzzle), 2)

        model.record(PuzzleCompletion(puzzleID: "t1", completedAt: Date(), elapsed: 5, mistakes: 0))
        XCTAssertEqual(model.stars(for: puzzle), 4)

        model.record(PuzzleCompletion(puzzleID: "t1", completedAt: Date(), elapsed: 90, mistakes: 3))
        XCTAssertEqual(model.stars(for: puzzle), 4)
        XCTAssertEqual(model.totalStars, 4)
    }

    /// Günlük bulmaca: güne özel kimlik, seri bugün ya da dünden geriye sayılır.
    func testDailyPuzzleAndStreak() throws {
        let catalog = try makeModel().catalog
        var clock = DayKey(year: 2026, month: 10, day: 9).date.addingTimeInterval(12 * 3600)
        let model = AppModel(
            catalog: catalog,
            progress: .inMemory(),
            daily: DailyPuzzles(pool: [Puzzle(id: "pool-1", pattern: ["#"])]),
            now: { clock }
        )
        let today = try XCTUnwrap(model.todaysPuzzle)
        XCTAssertEqual(today.id, "daily-2026-10-09")
        let found = try XCTUnwrap(model.puzzle(withID: today.id))
        XCTAssertEqual(found.id, today.id)
        XCTAssertFalse(model.isTodaysPuzzleSolved)
        XCTAssertEqual(model.dailyStreak, 0)

        let result = model.record(PuzzleCompletion(puzzleID: today.id, completedAt: clock, elapsed: 5, mistakes: 0))
        XCTAssertEqual(result.stars, 4)
        XCTAssertTrue(model.isTodaysPuzzleSolved)
        XCTAssertEqual(model.dailyStreak, 1)
        // Günlük bulmaca bölüm ilerlemesini etkilemez
        XCTAssertEqual(model.completedCount, 0)

        clock = clock.addingTimeInterval(24 * 3600)
        XCTAssertFalse(model.isTodaysPuzzleSolved)
        XCTAssertEqual(model.dailyStreak, 1)
        clock = clock.addingTimeInterval(24 * 3600)
        XCTAssertEqual(model.dailyStreak, 0)
    }

    /// Rozetler çözümle birlikte bir kez gelir; sıfırlayınca silinir.
    func testAwardsBadgesOnce() throws {
        let model = try makeModel()
        XCTAssertTrue(model.badges.earned.isEmpty)

        // 1x1 bulmaca 10 sn'de hatasız: 4 yıldız
        XCTAssertEqual(model.record(completion("t1")).newBadges, [.fourStars])
        XCTAssertEqual(model.record(completion("t2")).newBadges, [.graduate])
        // Örnek katalogda tek tür var: ilk kartla tüm türler de toplanmış olur
        XCTAssertEqual(model.record(completion("s1")).newBadges, [.firstCard, .allBreeds])
        XCTAssertTrue(model.record(completion("s1")).newBadges.isEmpty)
        XCTAssertEqual(model.badges.perfectRun, 4)

        model.record(PuzzleCompletion(puzzleID: "t1", completedAt: Date(), elapsed: 10, mistakes: 1))
        XCTAssertEqual(model.badges.perfectRun, 0)

        model.resetProgress()
        XCTAssertTrue(model.badges.earned.isEmpty)
    }

    func testBadgeRules() {
        var progress = BadgeProgress(totalBreeds: 26)
        XCTAssertTrue(Badge.allCases.allSatisfy { !$0.isEarned(progress) })
        progress.perfectRun = 5
        progress.collectedBreeds = 26
        XCTAssertTrue(Badge.perfectFive.isEarned(progress))
        XCTAssertTrue(Badge.allBreeds.isEarned(progress))
        XCTAssertFalse(Badge.dailyWeek.isEarned(progress))
    }

    /// Her rozetin bir modu, simgesi ve metni var; yeni modların rozetleri kendi sekmesinde.
    func testEveryModeHasBadges() {
        for mode in BadgeMode.allCases {
            XCTAssertFalse(Badge.all(in: mode).isEmpty, "\(mode) modunun rozeti yok")
        }
        XCTAssertEqual(Badge.all(in: .taxi).first, .taxiFirst)
        XCTAssertEqual(Badge.all(in: .colony).first, .colonyFirst)
        XCTAssertEqual(Set(Badge.allCases.map(\.rawValue)).count, Badge.allCases.count)
    }

    /// Yumak Taksi ve Pati Kolonisi rozetleri bölüm kazanınca gelir; lider bölümleri ayrıca sayılır.
    func testTaxiAndColonyBadges() throws {
        let model = try makeModel()
        model.taxi.recordWin(level: 1, stars: 3)
        XCTAssertEqual(Set(model.refreshBadges()), [.taxiFirst, .taxiThreeStars])

        for level in 1...19 { model.colony.recordWin(level: level, stars: 2) }
        XCTAssertEqual(Set(model.refreshBadges()), [.colonyFirst, .colony5, .colony10])
        model.colony.recordWin(level: 20, stars: 1)
        XCTAssertEqual(model.refreshBadges(), [.colonyBoss])
        XCTAssertEqual(model.badgeProgress.colonyBossesBeaten, 1)

        for level in 2...75 { model.taxi.recordWin(level: level, stars: 1) }
        let progress = model.badgeProgress
        XCTAssertEqual(progress.taxiDistrictsDone, 1)
        XCTAssertEqual(progress.taxiLevelsSolved, 75)
        XCTAssertTrue(model.refreshBadges().contains(.taxiDistrict))
        XCTAssertFalse(model.badges.isEarned(.taxiAll))
        XCTAssertFalse(model.badges.isEarned(.taxiPerfectDistrict), "1 yıldızlı bölümler var")

        // Lideri 3 yıldızla yenmek ayrı rozet
        model.colony.recordWin(level: 40, stars: 3)
        XCTAssertEqual(model.badgeProgress.colonyBossesBeaten, 2)
        XCTAssertTrue(model.refreshBadges().contains(.colonyBossThreeStars))
    }

    func testNewModeBadgeRules() {
        var progress = BadgeProgress(taxiLevelsTotal: 300, colonyLevelsTotal: 100)
        XCTAssertTrue(Badge.allCases.allSatisfy { !$0.isEarned(progress) })
        progress.taxiLevelsSolved = 300
        progress.colonyLevelsSolved = 100
        XCTAssertTrue(Badge.taxiAll.isEarned(progress))
        XCTAssertTrue(Badge.colonyAll.isEarned(progress))
        progress.taxiStars = 299
        XCTAssertFalse(Badge.taxiStars300.isEarned(progress))
        progress.colonyStars = 150
        XCTAssertTrue(Badge.colonyStars150.isEarned(progress))
    }
}

@MainActor
final class RouterTests: XCTestCase {
    func testReplaceTopSwapsOnlyLastScreen() {
        let router = Router()
        router.push(.chapters)
        router.push(.game(puzzleID: "a"))
        router.replaceTop(with: .game(puzzleID: "b"))
        XCTAssertEqual(router.path, [.chapters, .game(puzzleID: "b")])
        router.pop()
        XCTAssertEqual(router.path, [.chapters])
    }
}
