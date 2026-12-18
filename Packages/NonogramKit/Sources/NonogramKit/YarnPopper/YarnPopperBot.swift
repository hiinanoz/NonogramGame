import Foundation

/// Basit açgözlü oyuncu: her açıyı dener, oturacağı yuvaları tek tek değerlendirir.
/// Bölüm atış sayılarını ölçmek (YarnPopperBalanceTests) ve ipucu için kullanılır.
public enum YarnPopperBot {
    public static let angles: [Double] = stride(from: YarnPopperGame.minAngle, through: 180 - YarnPopperGame.minAngle, by: 2.5).map { $0 }

    /// En iyi atış: açı ve önce takas edilip edilmeyeceği.
    public static func bestMove(_ game: YarnPopperGame) -> (angle: Double, swap: Bool)? {
        var best: (score: Double, angle: Double, swap: Bool)?
        for swap in [false, true] {
            var base = game
            if swap {
                guard game.current != game.next else { continue }
                base.swap()
            }
            var seen = Set<YarnSlot>()
            for angle in angles {
                guard let landing = base.trace(angle: angle).landing, seen.insert(landing).inserted else { continue }
                var copy = base
                guard let result = copy.shoot(angle: angle) else { continue }
                let value = evaluate(result, after: copy, before: base) - (swap ? 0.5 : 0)
                if best == nil || value > best!.score { best = (value, angle, swap) }
            }
        }
        return best.map { ($0.angle, $0.swap) }
    }

    static func evaluate(_ result: YarnShotResult, after game: YarnPopperGame, before: YarnPopperGame) -> Double {
        if result.status == .won { return 1_000_000 }
        if result.status == .lost && game.lowestVisibleRow >= YarnPopperGame.deadRow { return -1_000_000 }
        var value = Double(result.rescued.count) * 1_000 + Double(result.dropped.count) * 14 + Double(result.popped.count) * 10
        if result.clearedCount == 0, case .yarn(let color) = result.shot {
            // Eşleşmeye hazırlık: aynı renkli komşular iyi, farklı renge yapışmak kötü
            let neighbors = YarnPopperGame.neighbors(of: result.landing).compactMap { game[$0] }
            let same = neighbors.filter { $0.kind == .yarn(color) }.count
            value += Double(same) * 4 - Double(neighbors.count - same) * 1.5
        }
        // Yavruların dolandığı yumaklar azalsın; aşağı inmeyen tahta iyi
        let kittens = game.occupiedSlots.filter { game[$0]?.kind == .kitten }
        value -= Double(kittens.reduce(0) { $0 + game.tangles(of: $1) }) * 3
        if let nearest = kittens.map({ game.center(of: $0).distance(to: game.center(of: result.landing)) }).min() {
            value -= nearest * 0.2
        }
        value -= Double(max(0, game.lowestVisibleRow - 8)) * 6
        return value
    }

    /// Bölümü baştan sona oynar. Kazanırsa kullanılan atış sayısını döner.
    public static func play(_ level: YarnPopperLevel, seed: UInt64) -> Int? {
        var game = YarnPopperGame(level: level, seed: seed)
        while game.status == .playing {
            guard let move = bestMove(game) else { return nil }
            if move.swap { game.swap() }
            game.shoot(angle: move.angle)
        }
        return game.status == .won ? game.shotsTotal - game.shotsLeft : nil
    }
}
