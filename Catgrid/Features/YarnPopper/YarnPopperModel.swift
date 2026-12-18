import Foundation
import NonogramKit
import SwiftUI

/// Yumak Patlat ilerlemesi: bölüm başına en iyi yıldız, kurtarılan yavrular, en büyük atış.
struct YarnPopperProgress: Codable, Equatable {
    var stars: [Int: Int] = [:]
    var kittensRescued = 0
    /// Tek atışta patlayan + düşen en çok yumak.
    var bestShot = 0
    var gamesWon = 0
}

struct YarnPopperSavedGame: Codable, Equatable {
    let level: Int
    let game: YarnPopperGame
}

@MainActor
@Observable
final class YarnPopperModel {
    enum Keys {
        static let progress = "popper.progress"
        static let savedGame = "popper.savedGame"
        static let rulesSeen = "popper.rulesSeen"
    }

    private let defaults: UserDefaults
    private(set) var progress: YarnPopperProgress
    private(set) var savedGame: YarnPopperSavedGame?
    var selectedRegion: Int?
    private(set) var hasSeenRules: Bool

    init(defaults: UserDefaults) {
        self.defaults = defaults
        progress = defaults.data(forKey: Keys.progress).flatMap { try? JSONDecoder().decode(YarnPopperProgress.self, from: $0) }
            ?? YarnPopperProgress()
        savedGame = defaults.data(forKey: Keys.savedGame).flatMap { try? JSONDecoder().decode(YarnPopperSavedGame.self, from: $0) }
        hasSeenRules = defaults.bool(forKey: Keys.rulesSeen)
    }

    static func inMemory() -> YarnPopperModel {
        let name = "popper-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return YarnPopperModel(defaults: defaults)
    }

    func markRulesSeen() {
        hasSeenRules = true
        defaults.set(true, forKey: Keys.rulesSeen)
    }

    var levelCount: Int { YarnPopperCatalog.levelCount }

    var currentLevel: Int {
        var number = 1
        while number <= levelCount, progress.stars[number] != nil { number += 1 }
        return min(number, levelCount)
    }

    var completedCount: Int { progress.stars.count }
    var totalStars: Int { progress.stars.values.reduce(0, +) }
    var currentRegion: Int { (currentLevel - 1) / YarnPopperCatalog.levelsPerRegion }

    func stars(for number: Int) -> Int { progress.stars[number] ?? 0 }
    func isUnlocked(_ number: Int) -> Bool { number <= currentLevel }

    func regionRange(_ region: Int) -> ClosedRange<Int> {
        let first = region * YarnPopperCatalog.levelsPerRegion + 1
        return first...(first + YarnPopperCatalog.levelsPerRegion - 1)
    }

    func isRegionUnlocked(_ region: Int) -> Bool { isUnlocked(regionRange(region).lowerBound) }

    /// Her atıştan sonra: kurtarılan yavrular ve en büyük atış.
    func recordShot(rescued: Int, cleared: Int) {
        guard rescued > 0 || cleared > progress.bestShot else { return }
        progress.kittensRescued += rescued
        progress.bestShot = max(progress.bestShot, cleared)
        save()
    }

    func recordWin(level: Int, stars: Int) {
        progress.stars[level] = max(progress.stars[level] ?? 0, min(max(stars, 1), 3))
        progress.gamesWon += 1
        save()
    }

    func savedGame(for level: Int) -> YarnPopperGame? {
        guard let savedGame, savedGame.level == level, savedGame.game.status == .playing else { return nil }
        return savedGame.game
    }

    func saveGame(_ game: YarnPopperGame) {
        let saved = YarnPopperSavedGame(level: game.levelNumber, game: game)
        savedGame = saved
        defaults.set(try? JSONEncoder().encode(saved), forKey: Keys.savedGame)
    }

    func clearSavedGame() {
        savedGame = nil
        defaults.removeObject(forKey: Keys.savedGame)
    }

    func reset() {
        progress = YarnPopperProgress()
        selectedRegion = nil
        clearSavedGame()
        hasSeenRules = false
        defaults.removeObject(forKey: Keys.progress)
        defaults.removeObject(forKey: Keys.rulesSeen)
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(progress), forKey: Keys.progress)
    }
}

/// Bölgeler: yavrular evin ve kasabanın farklı köşelerinde yumaklara dolanmış.
extension YarnPopperRegion {
    var title: LocalizedStringResource {
        switch index {
        case 0: "Cozy Attic"
        case 1: "Flower Garden"
        case 2: "Quiet Library"
        case 3: "Fish Harbor"
        default: "Moonlit Rooftops"
        }
    }

    /// Bölgenin zemin renkleri (açık tema; koyu temada koyulaştırılır).
    func backgroundColors(dark: Bool) -> [Color] {
        switch (index, dark) {
        case (0, false): [Color(hex: "#FBE7D0"), Color(hex: "#EFC9A4")]
        case (1, false): [Color(hex: "#E3F4DA"), Color(hex: "#BFE3B0")]
        case (2, false): [Color(hex: "#EDE3F7"), Color(hex: "#D3C2EC")]
        case (3, false): [Color(hex: "#DDF0FA"), Color(hex: "#B5DCF2")]
        case (_, false): [Color(hex: "#3E4A7A"), Color(hex: "#252C4E")]
        case (0, true): [Color(hex: "#3C2E24"), Color(hex: "#2C221B")]
        case (1, true): [Color(hex: "#23362A"), Color(hex: "#1A2920")]
        case (2, true): [Color(hex: "#30283F"), Color(hex: "#231D2F")]
        case (3, true): [Color(hex: "#1F3240"), Color(hex: "#172530")]
        default: [Color(hex: "#232A48"), Color(hex: "#161B30")]
        }
    }

    var symbol: String {
        switch index {
        case 0: "house.lodge.fill"
        case 1: "camera.macro"
        case 2: "books.vertical.fill"
        case 3: "fish.fill"
        default: "moon.stars.fill"
        }
    }
}
