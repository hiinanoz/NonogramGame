import Foundation
import NonogramKit
import SwiftUI

/// Yavru Birleştir: en yüksek puan, ulaşılan en büyük kedi, oyun sayısı ve yarıda kalan oyun.
/// Kayıtlar UserDefaults'ta.
@MainActor
@Observable
final class KittenMergeModel {
    enum Keys {
        static let best = "merge.best"
        static let highestLevel = "merge.highestLevel"
        static let gamesPlayed = "merge.gamesPlayed"
        static let totalMerges = "merge.totalMerges"
        static let bestCombo = "merge.bestCombo"
        static let savedGame = "merge.savedGame"
    }

    private let defaults: UserDefaults
    private(set) var bestScore: Int
    /// Şimdiye dek ulaşılan en yüksek basamak (yeni kedi kutlaması bir kez gösterilir).
    private(set) var highestLevel: Int
    private(set) var gamesPlayed: Int
    private(set) var totalMerges: Int
    /// Tek kaydırmadaki en çok birleşme.
    private(set) var bestCombo: Int
    private(set) var savedGame: KittenMergeGame?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        bestScore = defaults.integer(forKey: Keys.best)
        highestLevel = defaults.integer(forKey: Keys.highestLevel)
        gamesPlayed = defaults.integer(forKey: Keys.gamesPlayed)
        totalMerges = defaults.integer(forKey: Keys.totalMerges)
        bestCombo = defaults.integer(forKey: Keys.bestCombo)
        savedGame = defaults.data(forKey: Keys.savedGame).flatMap { try? JSONDecoder().decode(KittenMergeGame.self, from: $0) }
    }

    static func inMemory() -> KittenMergeModel {
        let name = "merge-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return KittenMergeModel(defaults: defaults)
    }

    /// Bir hamleden sonra: puan, basamak ve birleşmeler kaydedilir. Yeni ulaşılan basamak döner.
    @discardableResult
    func record(game: KittenMergeGame, merges: Int) -> Int? {
        report(score: game.score)
        if merges > 0 {
            totalMerges += merges
            defaults.set(totalMerges, forKey: Keys.totalMerges)
        }
        if merges > bestCombo {
            bestCombo = merges
            defaults.set(bestCombo, forKey: Keys.bestCombo)
        }
        guard game.bestLevel > highestLevel else { return nil }
        highestLevel = game.bestLevel
        defaults.set(highestLevel, forKey: Keys.highestLevel)
        return highestLevel
    }

    /// Yeni en yüksek puan mı (kaydeder).
    @discardableResult
    func report(score: Int) -> Bool {
        guard score > bestScore else { return false }
        bestScore = score
        defaults.set(score, forKey: Keys.best)
        return true
    }

    func recordFinishedGame(score: Int) {
        report(score: score)
        gamesPlayed += 1
        defaults.set(gamesPlayed, forKey: Keys.gamesPlayed)
        clearSavedGame()
    }

    func saveGame(_ game: KittenMergeGame) {
        savedGame = game
        defaults.set(try? JSONEncoder().encode(game), forKey: Keys.savedGame)
    }

    func clearSavedGame() {
        savedGame = nil
        defaults.removeObject(forKey: Keys.savedGame)
    }

    func reset() {
        bestScore = 0
        highestLevel = 0
        gamesPlayed = 0
        totalMerges = 0
        bestCombo = 0
        savedGame = nil
        for key in [Keys.best, Keys.highestLevel, Keys.gamesPlayed, Keys.totalMerges, Keys.bestCombo, Keys.savedGame] {
            defaults.removeObject(forKey: key)
        }
    }
}

/// Basamakların kedileri: 0 yün yumağı, 1 minik yavru, sonra koleksiyondaki türler (küçükten
/// büyüğe). 2048 taşı (basamak 10) en iri kedi Maine Coon'dur.
enum KittenMergeLadder {
    static let breeds = [
        "siamese", "british-shorthair", "scottish-fold", "russian-blue", "persian", "ragdoll", "bengal",
        "norwegian-forest", "maine-coon", "turkish-angora", "turkish-van", "sphynx", "egyptian-mau", "siberian",
    ]

    /// Basamağın türü (0 ve 1 için yok).
    static func breed(_ level: Int) -> String? {
        let index = level - 2
        return breeds.indices.contains(index) ? breeds[index] : nil
    }

    /// Taşın zemin rengi: sıcak pastelden koyu mora uzanan sıra.
    static func color(_ level: Int) -> Color {
        let colors: [Color] = [
            Color(hex: "#F6D9A8"), Color(hex: "#F7C59A"), Color(hex: "#F5A97F"), Color(hex: "#F28C78"),
            Color(hex: "#EE7591"), Color(hex: "#DD6FB2"), Color(hex: "#B774D6"), Color(hex: "#8E7EE6"),
            Color(hex: "#6C8DEB"), Color(hex: "#4FA3E0"), Color(hex: "#F2B533"), Color(hex: "#3DB5A0"),
            Color(hex: "#5BBE6C"), Color(hex: "#E0703C"), Color(hex: "#C04C6A"), Color(hex: "#6B4FB8"),
        ]
        return colors[min(max(level, 0), colors.count - 1)]
    }

    /// Basamağın adı (yumak, yavru ya da türün adı).
    @MainActor
    static func name(_ level: Int, catalog: LevelCatalog) -> String {
        switch level {
        case 0: String(localized: "Yarn Ball")
        case 1: String(localized: "Kitten")
        default:
            breed(level).flatMap { id in catalog.chapters.first { $0.id == id }?.title.resolved } ?? ""
        }
    }
}

/// Tek taş: yastık gibi kabarık kare, içinde kedinin portresi (yumak ve yavru kodla çizilir),
/// köşede değeri. Yüksek basamaklarda hafif parıltı.
struct KittenMergeTileView: View {
    let level: Int
    let size: CGFloat

    var body: some View {
        let tint = KittenMergeLadder.color(level)
        let radius = size * 0.2
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(LinearGradient(colors: [tint.mix(.white, 0.22), tint], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.6), .black.opacity(0.16)], startPoint: .top, endPoint: .bottom),
                    lineWidth: max(1.2, size * 0.05)
                )
            face
            Text(verbatim: "\(KittenMergeGame.value(of: level))")
                .font(.system(size: max(8, size * (level >= 12 ? 0.13 : 0.16)), weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, size * 0.06)
                .padding(.vertical, size * 0.015)
                .background(Capsule().fill(.black.opacity(0.35)))
                .padding(size * 0.05)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .frame(width: size, height: size)
        .shadow(color: level >= KittenMergeGame.goalLevel ? Gold.mid.opacity(0.8) : .black.opacity(0.14),
                radius: level >= KittenMergeGame.goalLevel ? size * 0.12 : size * 0.04, y: size * 0.03)
    }

    @ViewBuilder
    private var face: some View {
        let inner = size * 0.74
        switch level {
        case 0:
            YarnBallView(color: 6, size: inner * 0.82)
        case 1:
            KittenMergeKittenFace()
                .frame(width: inner * 0.86, height: inner * 0.86)
        default:
            if let breed = KittenMergeLadder.breed(level), let photo = BreedPhoto.portrait(breed) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: inner, height: inner)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: max(1.5, size * 0.035)))
                    .offset(y: -size * 0.03)
            } else {
                Image(systemName: "cat.fill")
                    .font(.system(size: inner * 0.6, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }
}

/// Minik yavru: kodla çizilmiş yuvarlak kedi yüzü (kulaklar, gözler, burun, bıyıklar).
struct KittenMergeKittenFace: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let fur = Color(hex: "#FFF4E6")
            let line = Color(hex: "#6B4A3A")
            // Kulaklar
            for side in [-1.0, 1.0] {
                var ear = Path()
                ear.move(to: CGPoint(x: w * (0.5 + side * 0.36), y: h * 0.12))
                ear.addLine(to: CGPoint(x: w * (0.5 + side * 0.12), y: h * 0.36))
                ear.addLine(to: CGPoint(x: w * (0.5 + side * 0.42), y: h * 0.48))
                ear.closeSubpath()
                context.fill(ear, with: .color(fur))
                context.stroke(ear, with: .color(line), lineWidth: max(1, w * 0.03))
                var inner = Path()
                inner.move(to: CGPoint(x: w * (0.5 + side * 0.34), y: h * 0.2))
                inner.addLine(to: CGPoint(x: w * (0.5 + side * 0.2), y: h * 0.36))
                inner.addLine(to: CGPoint(x: w * (0.5 + side * 0.38), y: h * 0.42))
                inner.closeSubpath()
                context.fill(inner, with: .color(Color(hex: "#F7A8B8")))
            }
            // Baş
            let head = Path(ellipseIn: CGRect(x: w * 0.12, y: h * 0.24, width: w * 0.76, height: h * 0.68))
            context.fill(head, with: .color(fur))
            context.stroke(head, with: .color(line), lineWidth: max(1, w * 0.03))
            // Gözler
            for side in [-1.0, 1.0] {
                let eye = CGRect(x: w * (0.5 + side * 0.17) - w * 0.065, y: h * 0.48, width: w * 0.13, height: h * 0.15)
                context.fill(Path(ellipseIn: eye), with: .color(line))
                context.fill(Path(ellipseIn: CGRect(x: eye.minX + w * 0.03, y: eye.minY + h * 0.025, width: w * 0.045, height: w * 0.045)),
                             with: .color(.white))
            }
            // Burun ve ağız
            var nose = Path()
            nose.move(to: CGPoint(x: w * 0.46, y: h * 0.67))
            nose.addLine(to: CGPoint(x: w * 0.54, y: h * 0.67))
            nose.addLine(to: CGPoint(x: w * 0.5, y: h * 0.72))
            nose.closeSubpath()
            context.fill(nose, with: .color(Color(hex: "#F07C95")))
            // Yanaklar
            for side in [-1.0, 1.0] {
                context.fill(Path(ellipseIn: CGRect(x: w * (0.5 + side * 0.27) - w * 0.06, y: h * 0.66, width: w * 0.12, height: h * 0.07)),
                             with: .color(Color(hex: "#F7A8B8").opacity(0.7)))
                // Bıyıklar
                for dy in [-0.02, 0.03] {
                    var whisker = Path()
                    whisker.move(to: CGPoint(x: w * (0.5 + side * 0.14), y: h * (0.72 + dy)))
                    whisker.addLine(to: CGPoint(x: w * (0.5 + side * 0.42), y: h * (0.7 + dy * 2)))
                    context.stroke(whisker, with: .color(line.opacity(0.6)), lineWidth: max(0.8, w * 0.018))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
