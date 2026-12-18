import XCTest
@testable import Catgrid

final class AdPolicyTests: XCTestCase {
    /// Kurulumdan iki gün sonra öğlen (kurulum günü kuralı devre dışı).
    let day = Date(timeIntervalSinceReferenceDate: 86_400 * 2 + 43_200)
    let installDay = Date(timeIntervalSinceReferenceDate: 43_200)

    func makePolicy(installedAt: Date? = nil) -> AdPolicy {
        AdPolicy(defaults: UserDefaults(suiteName: "AdPolicyTests-\(UUID().uuidString)")!,
                 calendar: utc, now: installedAt ?? installDay)
    }

    var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    func complete(_ policy: AdPolicy, _ count: Int, at date: Date) {
        for _ in 0..<count { policy.registerCompletion(isTutorial: false, now: date) }
    }

    func testTutorialNeverCountsTowardTheDaysLevels() {
        let policy = makePolicy()
        for _ in 0..<30 { policy.registerCompletion(isTutorial: true, now: day) }
        XCTAssertEqual(policy.completionsToday(now: day), 0)
        XCTAssertFalse(policy.isPremiumPromoDue(now: day))
    }

    func testCompletionsResetEachDay() {
        let policy = makePolicy()
        complete(policy, 20, at: day)
        XCTAssertEqual(policy.completionsToday(now: day), 20)
        let nextDay = day.addingTimeInterval(86_400)
        XCTAssertEqual(policy.completionsToday(now: nextDay), 0)
    }

    func testPremiumPromoOncePerDayAfterFreeLevels() {
        let policy = makePolicy()
        complete(policy, 11, at: day)
        XCTAssertFalse(policy.isPremiumPromoDue(now: day))
        complete(policy, 1, at: day)
        XCTAssertTrue(policy.isPremiumPromoDue(now: day))
        policy.recordPremiumPromoShown(now: day)
        complete(policy, 10, at: day)
        XCTAssertFalse(policy.isPremiumPromoDue(now: day), "Günde en fazla bir kez")
    }
}

@MainActor
final class AdCoordinatorTests: XCTestCase {
    func testNeverShowsAdsBetweenLevels() {
        let service = NoAdService()
        let policy = AdPolicy(defaults: UserDefaults(suiteName: "AdCoordinatorTests-\(UUID().uuidString)")!)
        let coordinator = AdCoordinator(service: service, policy: policy)
        coordinator.showsPremiumPromo = false

        var navigations = 0
        for _ in 0..<40 {
            coordinator.puzzleCompleted(isTutorial: false)
            coordinator.continueAfterPuzzle { navigations += 1 }
        }
        XCTAssertEqual(navigations, 40, "Her bölümden sonra reklamsız, hemen devam edilmeli")
    }

    func testPremiumPromoOpensAfterTheDaysFreeLevels() async {
        let service = NoAdService()
        let policy = AdPolicy(defaults: UserDefaults(suiteName: "Promo-\(UUID().uuidString)")!)
        let coordinator = AdCoordinator(service: service, policy: policy)

        for _ in 0..<AdPolicy.freeCompletionsPerDay { coordinator.puzzleCompleted(isTutorial: false) }
        coordinator.continueAfterPuzzle {}
        // Tanıtım 0,6 sn sonra açılır; yavaş CI makinesinde biraz daha uzun sürebilir
        for _ in 0..<50 where !coordinator.isPremiumPromoPresented {
            try? await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(coordinator.isPremiumPromoPresented)
    }
}

@MainActor
final class RemoveAdsTests: XCTestCase {
    func testPremiumSkipsThePromo() async {
        let service = NoAdService()
        let policy = AdPolicy(defaults: UserDefaults(suiteName: "RemoveAds-\(UUID().uuidString)")!)
        let coordinator = AdCoordinator(service: service, policy: policy)
        coordinator.isPremium = true

        for _ in 0..<AdPolicy.freeCompletionsPerDay { coordinator.puzzleCompleted(isTutorial: false) }
        var navigated = false
        coordinator.continueAfterPuzzle { navigated = true }

        XCTAssertTrue(navigated)
        try? await Task.sleep(for: .milliseconds(900))
        XCTAssertFalse(coordinator.isPremiumPromoPresented)
    }

    @MainActor
    func testCachedSubscriptionStateIsRestoredOnLaunch() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "Store-\(UUID().uuidString)"))
        XCTAssertFalse(StoreManager(defaults: defaults).isPremium)
        defaults.set(true, forKey: StoreManager.cacheKey)
        XCTAssertTrue(StoreManager(defaults: defaults).isPremium)
    }

    func testSubscriptionProductsAreConfiguredLocally() throws {
        // Simülatörde satın alma denemesi için .storekit dosyasında iki abonelik olmalı
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Catgrid/Resources/Catgrid.storekit")
        let text = try String(contentsOf: url)
        for id in StoreManager.productIDs {
            XCTAssertTrue(text.contains(id), "\(id) .storekit dosyasında yok")
        }
    }
}

@MainActor
final class AudioManagerTests: XCTestCase {
    func testPersistsSoundSettings() {
        let defaults = UserDefaults(suiteName: "AudioManagerTests-\(UUID().uuidString)")!
        let audio = AudioManager(defaults: defaults)
        XCTAssertTrue(audio.musicEnabled)
        XCTAssertTrue(audio.effectsEnabled)

        audio.musicEnabled = false
        audio.effectsVolume = 0.25

        let reloaded = AudioManager(defaults: defaults)
        XCTAssertFalse(reloaded.musicEnabled)
        XCTAssertEqual(reloaded.effectsVolume, 0.25)
    }

    func testBundlesEverySoundFile() {
        for effect in SoundEffect.allCases {
            XCTAssertNotNil(Bundle.main.url(forResource: effect.rawValue, withExtension: "wav"), effect.rawValue)
        }
        // Her oyun modunun listesindeki tüm parçalar pakette olmalı
        for mode in PlayMode.allCases {
            for track in mode.playlist.tracks {
                XCTAssertNotNil(Bundle.main.url(forResource: track.name, withExtension: track.fileExtension), track.name)
            }
        }
    }
}
