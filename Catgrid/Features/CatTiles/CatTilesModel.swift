import Foundation
import NonogramKit
import SwiftUI

/// Kedi Taşları ilerlemesi: bölüm başına en iyi yıldız, eşleşen üçlüler, büyük tahtalar.
struct CatTilesProgress: Codable, Equatable {
    var stars: [Int: Int] = [:]
    var triples = 0
    var gamesWon = 0
    /// 120 ya da daha çok taşlı kazanılan bölümler.
    var bigWins = 0
}

struct CatTilesSavedGame: Codable, Equatable {
    let level: Int
    let game: CatTilesGame
}

@MainActor
@Observable
final class CatTilesModel {
    enum Keys {
        static let progress = "tiles.progress"
        static let savedGame = "tiles.savedGame"
        static let rulesSeen = "tiles.rulesSeen"
    }

    static let bigBoard = 120

    private let defaults: UserDefaults
    private(set) var progress: CatTilesProgress
    private(set) var savedGame: CatTilesSavedGame?
    var selectedRegion: Int?
    private(set) var hasSeenRules: Bool

    init(defaults: UserDefaults) {
        self.defaults = defaults
        progress = defaults.data(forKey: Keys.progress).flatMap { try? JSONDecoder().decode(CatTilesProgress.self, from: $0) }
            ?? CatTilesProgress()
        savedGame = defaults.data(forKey: Keys.savedGame).flatMap { try? JSONDecoder().decode(CatTilesSavedGame.self, from: $0) }
        hasSeenRules = defaults.bool(forKey: Keys.rulesSeen)
    }

    static func inMemory() -> CatTilesModel {
        let name = "tiles-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return CatTilesModel(defaults: defaults)
    }

    func markRulesSeen() {
        hasSeenRules = true
        defaults.set(true, forKey: Keys.rulesSeen)
    }

    var levelCount: Int { CatTilesCatalog.levelCount }

    var currentLevel: Int {
        var number = 1
        while number <= levelCount, progress.stars[number] != nil { number += 1 }
        return min(number, levelCount)
    }

    var completedCount: Int { progress.stars.count }
    var totalStars: Int { progress.stars.values.reduce(0, +) }
    var currentRegion: Int { (currentLevel - 1) / CatTilesCatalog.levelsPerRegion }

    func stars(for number: Int) -> Int { progress.stars[number] ?? 0 }
    func isUnlocked(_ number: Int) -> Bool { number <= currentLevel }

    func regionRange(_ region: Int) -> ClosedRange<Int> {
        let first = region * CatTilesCatalog.levelsPerRegion + 1
        return first...(first + CatTilesCatalog.levelsPerRegion - 1)
    }

    func isRegionUnlocked(_ region: Int) -> Bool { isUnlocked(regionRange(region).lowerBound) }

    var regionsDone: Int {
        CatTilesRegion.all.filter { region in regionRange(region.index).allSatisfy { stars(for: $0) > 0 } }.count
    }

    var perfectRegions: Int {
        CatTilesRegion.all.filter { region in regionRange(region.index).allSatisfy { stars(for: $0) >= 3 } }.count
    }

    /// Her eşleşmede.
    func recordTriple() {
        progress.triples += 1
        save()
    }

    func recordWin(level: Int, stars: Int, tiles: Int) {
        progress.stars[level] = max(progress.stars[level] ?? 0, min(max(stars, 1), 3))
        progress.gamesWon += 1
        if tiles >= Self.bigBoard { progress.bigWins += 1 }
        save()
    }

    func savedGame(for level: Int) -> CatTilesGame? {
        guard let savedGame, savedGame.level == level, savedGame.game.status == .playing else { return nil }
        return savedGame.game
    }

    func saveGame(_ game: CatTilesGame) {
        let saved = CatTilesSavedGame(level: game.levelNumber, game: game)
        savedGame = saved
        defaults.set(try? JSONEncoder().encode(saved), forKey: Keys.savedGame)
    }

    func clearSavedGame() {
        savedGame = nil
        defaults.removeObject(forKey: Keys.savedGame)
    }

    func reset() {
        progress = CatTilesProgress()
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

/// Taşlardaki kediler: kedi kartlarındaki portreler.
enum CatTilesBreed {
    static let ids = ["persian", "siamese", "british-shorthair", "maine-coon", "ragdoll", "scottish-fold",
                      "bengal", "turkish-angora", "russian-blue", "birman", "exotic-shorthair", "norwegian-forest",
                      "abyssinian", "himalayan", "sphynx", "turkish-van", "burmese", "siberian", "bombay",
                      "somali", "devon-rex", "manx", "chartreux", "egyptian-mau", "japanese-bobtail", "oriental-shorthair"]

    /// Bölümün kedi türü: bölümün başlangıç türünden itibaren.
    static func id(kind: Int, offset: Int) -> String {
        ids[(kind + offset) % ids.count]
    }

    /// Kedinin çerçeve rengi (aynı tahtada türleri ayırmaya yardım eder).
    static func ring(kind: Int) -> Color {
        let colors = ["#E57373", "#64B5F6", "#81C784", "#FFB74D", "#BA68C8", "#4DB6AC", "#F06292",
                      "#A1887F", "#7986CB", "#DCE775", "#4FC3F7", "#FF8A65", "#90A4AE", "#AED581"]
        return Color(hex: colors[kind % colors.count])
    }
}

/// Bölgeler: kedilerin büyük evinin odaları.
extension CatTilesRegion {
    var title: LocalizedStringResource {
        switch index {
        case 0: "Cozy Parlor"
        case 1: "Sunny Greenhouse"
        case 2: "Cat Museum"
        default: "Velvet Palace"
        }
    }

    func backgroundColors(dark: Bool) -> [Color] {
        switch (index, dark) {
        case (0, false): [Color(hex: "#F6EBDD"), Color(hex: "#E8D2B8")]
        case (1, false): [Color(hex: "#E2F5E4"), Color(hex: "#C1E6C6")]
        case (2, false): [Color(hex: "#E6EAF5"), Color(hex: "#C9D1EA")]
        case (_, false): [Color(hex: "#F3E1EE"), Color(hex: "#DFBFD8")]
        case (0, true): [Color(hex: "#382D24"), Color(hex: "#2A221C")]
        case (1, true): [Color(hex: "#203527"), Color(hex: "#18281D")]
        case (2, true): [Color(hex: "#252B3D"), Color(hex: "#1B2030")]
        default: [Color(hex: "#3A2537"), Color(hex: "#2B1B29")]
        }
    }

    var symbol: String {
        switch index {
        case 0: "sofa.fill"
        case 1: "leaf.fill"
        case 2: "building.columns.fill"
        default: "crown.fill"
        }
    }
}
