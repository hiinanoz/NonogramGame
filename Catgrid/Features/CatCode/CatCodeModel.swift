import Foundation
import NonogramKit
import SwiftUI

/// Kedi Şifresi ilerlemesi: bölüm yıldızları, ipucusuz çözümler, ilk/üçüncü tahminde çözümler ve
/// günlük şifre günleri.
struct CatCodeProgress: Codable, Equatable {
    var stars: [Int: Int] = [:]
    var solvedWithoutHints = 0
    /// Üç ya da daha az tahminde çözülen (bölüm + günlük).
    var solvedInThree = 0
    var solvedFirstTry = 0
    /// Çözülen günlük şifrelerin gün numaraları.
    var dailyDays: Set<Int> = []
    var totalGuesses = 0
    var gamesWon = 0
}

struct CatCodeSavedGame: Codable, Equatable {
    /// 0: günlük şifre.
    let level: Int
    let day: Int?
    let game: CatCodeGame
}

@MainActor
@Observable
final class CatCodeModel {
    enum Keys {
        static let progress = "catcode.progress"
        static let savedGame = "catcode.savedGame"
        static let rulesSeen = "catcode.rulesSeen"
    }

    private let defaults: UserDefaults
    private(set) var progress: CatCodeProgress
    private(set) var savedGame: CatCodeSavedGame?
    private(set) var hasSeenRules: Bool
    private let today: () -> Date

    init(defaults: UserDefaults, today: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.today = today
        progress = defaults.data(forKey: Keys.progress).flatMap { try? JSONDecoder().decode(CatCodeProgress.self, from: $0) }
            ?? CatCodeProgress()
        savedGame = defaults.data(forKey: Keys.savedGame).flatMap { try? JSONDecoder().decode(CatCodeSavedGame.self, from: $0) }
        hasSeenRules = defaults.bool(forKey: Keys.rulesSeen)
    }

    func markRulesSeen() {
        hasSeenRules = true
        defaults.set(true, forKey: Keys.rulesSeen)
    }

    static func inMemory() -> CatCodeModel {
        let name = "catcode-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return CatCodeModel(defaults: defaults)
    }

    var levelCount: Int { CatCodeCatalog.levelCount }

    var currentLevel: Int {
        var number = 1
        while number <= levelCount, progress.stars[number] != nil { number += 1 }
        return min(number, levelCount)
    }

    var completedCount: Int { progress.stars.count }
    var totalStars: Int { progress.stars.values.reduce(0, +) }
    func stars(for number: Int) -> Int { progress.stars[number] ?? 0 }
    func isUnlocked(_ number: Int) -> Bool { number <= currentLevel }

    /// Zorluk basamağının bölümleri.
    static func tierRange(_ tier: Int) -> ClosedRange<Int> {
        switch tier {
        case 0: 1...15
        case 1: 16...50
        case 2: 51...90
        default: 91...120
        }
    }

    func isTierDone(_ tier: Int) -> Bool { Self.tierRange(tier).allSatisfy { progress.stars[$0] != nil } }

    // MARK: Günlük

    var todayNumber: Int { DayKey(today()).dayNumber }
    var isTodaySolved: Bool { progress.dailyDays.contains(todayNumber) }

    /// Bugüne (ya da dün çözüldüyse düne) kadar kesintisiz çözülen günler.
    var dailyStreak: Int {
        var day = isTodaySolved ? todayNumber : todayNumber - 1
        var streak = 0
        while progress.dailyDays.contains(day) {
            streak += 1
            day -= 1
        }
        return streak
    }

    /// En uzun seri.
    var bestDailyStreak: Int {
        let days = progress.dailyDays.sorted()
        var best = 0, run = 0, previous: Int?
        for day in days {
            run = previous == day - 1 ? run + 1 : 1
            best = max(best, run)
            previous = day
        }
        return best
    }

    // MARK: Kayıt

    /// `usedSuggestion`: "Öneri" ipucu kullanıldıysa çözüm ipucusuz sayılmaz.
    func recordWin(game: CatCodeGame, day: Int?, usedSuggestion: Bool = false) {
        if let day {
            progress.dailyDays.insert(day)
        } else {
            progress.stars[game.levelNumber] = max(progress.stars[game.levelNumber] ?? 0, min(max(game.stars, 1), 3))
        }
        if game.hintsUsed == 0 && !usedSuggestion { progress.solvedWithoutHints += 1 }
        if game.guesses.count <= 3 { progress.solvedInThree += 1 }
        if game.guesses.count == 1 { progress.solvedFirstTry += 1 }
        progress.totalGuesses += game.guesses.count
        progress.gamesWon += 1
        save()
    }

    func savedGame(level: Int, day: Int?) -> CatCodeGame? {
        guard let savedGame, savedGame.level == level, savedGame.day == day, savedGame.game.status == .playing else { return nil }
        return savedGame.game
    }

    /// Günlük şifrenin yarım kalan oyunu.
    func savedDailyGame(day: Int) -> CatCodeGame? {
        savedGame(level: CatCodeCatalog.daily(dayNumber: day).levelNumber, day: day)
    }

    func saveGame(_ game: CatCodeGame, day: Int?) {
        let saved = CatCodeSavedGame(level: game.levelNumber, day: day, game: game)
        savedGame = saved
        defaults.set(try? JSONEncoder().encode(saved), forKey: Keys.savedGame)
    }

    func clearSavedGame() {
        savedGame = nil
        defaults.removeObject(forKey: Keys.savedGame)
    }

    func reset() {
        progress = CatCodeProgress()
        clearSavedGame()
        hasSeenRules = false
        defaults.removeObject(forKey: Keys.progress)
        defaults.removeObject(forKey: Keys.rulesSeen)
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(progress), forKey: Keys.progress)
    }
}

/// Şifredeki sekiz kedi: koleksiyon kartlarındaki tür portreleri. Birbirinden kolay ayrılan
/// türler seçildi (renk, desen, yüz). Her kedinin çevresinde kendi renginde bir halka da var.
enum CatCodeBreed {
    static let ids = [
        "siamese", "bombay", "turkish-angora", "british-shorthair",
        "bengal", "maine-coon", "persian", "sphynx",
    ]

    /// Halka renkleri (portreler küçükken de ayırt edilsin diye).
    static let rings: [Color] = [
        Color(hex: "#4F9BE0"), Color(hex: "#2E2B33"), Color(hex: "#E9E4DA"), Color(hex: "#7F8DA6"),
        Color(hex: "#E08A3C"), Color(hex: "#8A5A3A"), Color(hex: "#E9A6C2"), Color(hex: "#C9A27E"),
    ]

    static func id(_ index: Int) -> String { ids[((index % 8) + 8) % 8] }

    /// Türün adı (bölüm kataloğundan, oyuncunun dilinde).
    @MainActor
    static func name(_ index: Int, catalog: LevelCatalog) -> String {
        catalog.chapters.first { $0.id == id(index) }?.title.resolved ?? ""
    }
}

/// Kedi: türün portresi, renkli halkalı yuvarlak. `crossed`: oyuncunun "bu yok" notu
/// (gri ve çarpılı).
struct CatCodeCatFace: View {
    let index: Int
    var crossed = false

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let ring = max(1.5, side * 0.07)
            ZStack {
                Circle().fill(CatCodeBreed.rings[((index % 8) + 8) % 8])
                if let photo = BreedPhoto.portrait(CatCodeBreed.id(index)) {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: side - ring * 2, height: side - ring * 2)
                        .clipShape(Circle())
                } else {
                    Image(systemName: "cat.fill")
                        .font(.system(size: side * 0.5, weight: .bold))
                        .foregroundStyle(.white)
                }
                if crossed {
                    Circle().fill(Color.white.opacity(0.45))
                    Image(systemName: "xmark")
                        .resizable()
                        .scaledToFit()
                        .fontWeight(.heavy)
                        .foregroundStyle(Color(hex: "#E5484D"))
                        .padding(side * 0.2)
                }
            }
            .frame(width: side, height: side)
            .saturation(crossed ? 0 : 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
