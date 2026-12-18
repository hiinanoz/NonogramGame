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

/// Şifredeki sekiz kedi: hepsi kodla çizilir, renk ve desenleriyle ayrılır.
enum CatCodeBreed {
    static let names: [LocalizedStringResource] = [
        "Tabby", "Black Cat", "White Cat", "Ginger", "Calico", "Siamese", "Gray Cat", "Cream Cat",
    ]

    struct Look {
        let fur: Color
        let mark: Color
        let eyes: Color
        let pattern: Pattern
    }

    enum Pattern { case stripes, plain, patches, mask, spots }

    static func look(_ index: Int) -> Look {
        switch index % 8 {
        case 0: Look(fur: Color(hex: "#B89268"), mark: Color(hex: "#6B4A2E"), eyes: Color(hex: "#7FB24A"), pattern: .stripes)
        case 1: Look(fur: Color(hex: "#2E2B33"), mark: Color(hex: "#2E2B33"), eyes: Color(hex: "#F2C84B"), pattern: .plain)
        case 2: Look(fur: Color(hex: "#FBF8F2"), mark: Color(hex: "#E6DDD0"), eyes: Color(hex: "#5AA7E8"), pattern: .plain)
        case 3: Look(fur: Color(hex: "#F09A4A"), mark: Color(hex: "#C46A22"), eyes: Color(hex: "#6E9E3A"), pattern: .stripes)
        case 4: Look(fur: Color(hex: "#FBF6EE"), mark: Color(hex: "#E58A3C"), eyes: Color(hex: "#D9A23A"), pattern: .patches)
        case 5: Look(fur: Color(hex: "#F3E5CC"), mark: Color(hex: "#5A4334"), eyes: Color(hex: "#4F9BE0"), pattern: .mask)
        case 6: Look(fur: Color(hex: "#8E95A3"), mark: Color(hex: "#6B7180"), eyes: Color(hex: "#E8B640"), pattern: .plain)
        default: Look(fur: Color(hex: "#F2D3A6"), mark: Color(hex: "#E2B67F"), eyes: Color(hex: "#B07A3A"), pattern: .spots)
        }
    }
}

/// Kod ile çizilmiş kedi yüzü (kulaklar, desen, gözler, burun). `crossed`: oyuncunun "bu yok"
/// notu (gri ve çarpılı).
struct CatCodeCatFace: View {
    let index: Int
    var crossed = false

    var body: some View {
        let look = CatCodeBreed.look(index)
        Canvas { context, size in
            let w = size.width, h = size.height
            let outline = Color.black.opacity(0.55)
            let line = max(1, w * 0.035)
            // Kulaklar
            for side in [-1.0, 1.0] {
                var ear = Path()
                ear.move(to: CGPoint(x: w * (0.5 + side * 0.38), y: h * 0.06))
                ear.addLine(to: CGPoint(x: w * (0.5 + side * 0.1), y: h * 0.32))
                ear.addLine(to: CGPoint(x: w * (0.5 + side * 0.44), y: h * 0.46))
                ear.closeSubpath()
                let earColor = look.pattern == .mask ? look.mark : (look.pattern == .patches && side < 0 ? look.mark : look.fur)
                context.fill(ear, with: .color(earColor))
                context.stroke(ear, with: .color(outline), lineWidth: line)
            }
            let headRect = CGRect(x: w * 0.08, y: h * 0.2, width: w * 0.84, height: h * 0.74)
            let head = Path(ellipseIn: headRect)
            context.fill(head, with: .color(look.fur))
            // Desen
            var pattern = context
            pattern.clip(to: head)
            switch look.pattern {
            case .stripes:
                for i in 0..<3 {
                    var stripe = Path()
                    let x = w * (0.4 + Double(i) * 0.1)
                    stripe.move(to: CGPoint(x: x, y: h * 0.2))
                    stripe.addLine(to: CGPoint(x: x + w * 0.02, y: h * 0.38))
                    pattern.stroke(stripe, with: .color(look.mark), style: StrokeStyle(lineWidth: w * 0.05, lineCap: .round))
                }
                for side in [-1.0, 1.0] {
                    for j in 0..<2 {
                        var cheek = Path()
                        cheek.move(to: CGPoint(x: w * (0.5 + side * 0.42), y: h * (0.58 + Double(j) * 0.1)))
                        cheek.addLine(to: CGPoint(x: w * (0.5 + side * 0.3), y: h * (0.6 + Double(j) * 0.1)))
                        pattern.stroke(cheek, with: .color(look.mark), style: StrokeStyle(lineWidth: w * 0.04, lineCap: .round))
                    }
                }
            case .patches:
                pattern.fill(Path(ellipseIn: CGRect(x: w * 0.02, y: h * 0.18, width: w * 0.45, height: h * 0.4)), with: .color(look.mark))
                pattern.fill(Path(ellipseIn: CGRect(x: w * 0.6, y: h * 0.2, width: w * 0.36, height: h * 0.3)), with: .color(Color(hex: "#3A3238")))
            case .mask:
                pattern.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: h * 0.5, width: w * 0.4, height: h * 0.36)), with: .color(look.mark.opacity(0.85)))
            case .spots:
                for (x, y) in [(0.25, 0.32), (0.7, 0.3), (0.5, 0.24)] {
                    pattern.fill(Path(ellipseIn: CGRect(x: w * x - w * 0.07, y: h * y - h * 0.05, width: w * 0.14, height: h * 0.1)),
                                 with: .color(look.mark))
                }
            case .plain:
                break
            }
            context.stroke(head, with: .color(outline), lineWidth: line)
            // Gözler
            for side in [-1.0, 1.0] {
                let eye = CGRect(x: w * (0.5 + side * 0.18) - w * 0.08, y: h * 0.46, width: w * 0.16, height: h * 0.15)
                context.fill(Path(ellipseIn: eye), with: .color(look.eyes))
                context.fill(Path(ellipseIn: eye.insetBy(dx: eye.width * 0.34, dy: eye.height * 0.1)), with: .color(.black))
                context.fill(Path(ellipseIn: CGRect(x: eye.minX + eye.width * 0.2, y: eye.minY + eye.height * 0.15,
                                                    width: eye.width * 0.25, height: eye.width * 0.25)), with: .color(.white))
            }
            // Burun ve ağız
            var nose = Path()
            nose.move(to: CGPoint(x: w * 0.45, y: h * 0.66))
            nose.addLine(to: CGPoint(x: w * 0.55, y: h * 0.66))
            nose.addLine(to: CGPoint(x: w * 0.5, y: h * 0.72))
            nose.closeSubpath()
            context.fill(nose, with: .color(Color(hex: "#F07C95")))
            var mouth = Path()
            mouth.move(to: CGPoint(x: w * 0.42, y: h * 0.76))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.74), control: CGPoint(x: w * 0.46, y: h * 0.8))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.58, y: h * 0.76), control: CGPoint(x: w * 0.54, y: h * 0.8))
            context.stroke(mouth, with: .color(outline), lineWidth: line * 0.8)
        }
        .saturation(crossed ? 0 : 1)
        .opacity(crossed ? 0.45 : 1)
        .overlay {
            if crossed {
                Image(systemName: "xmark")
                    .resizable()
                    .scaledToFit()
                    .fontWeight(.heavy)
                    .foregroundStyle(Color(hex: "#E5484D"))
                    .padding(6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(CatCodeBreed.names[index % 8]))
    }
}
