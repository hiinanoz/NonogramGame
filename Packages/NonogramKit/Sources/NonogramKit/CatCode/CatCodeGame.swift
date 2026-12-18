import Foundation

/// Kedi Şifresi: kutulara saklanmış kedileri bul (Mastermind / Sayı Bulmaca türü).
///
/// Her tahminden sonra geri bildirim: altın pati doğru kedi doğru kutuda, gümüş pati kedi var
/// ama başka kutuda. Klasik modda patiler sırasızdır (hangi kutuya ait olduğu söylenmez);
/// ilk bölümlerin konumlu modunda her kutunun altında kendi işareti görünür (Wordle kuralı).
public struct CatCodeRules: Codable, Sendable, Equatable {
    public let slots: Int
    /// Kaç farklı kedi var.
    public let cats: Int
    public let repeats: Bool
    public let positional: Bool
    public let guesses: Int
    /// 3 yıldız için en çok tahmin.
    public let par: Int

    public init(slots: Int, cats: Int, repeats: Bool, positional: Bool, guesses: Int, par: Int) {
        self.slots = slots
        self.cats = cats
        self.repeats = repeats
        self.positional = positional
        self.guesses = guesses
        self.par = par
    }

    /// Bütün olası şifreler.
    public var allCodes: [[Int]] {
        var result: [[Int]] = [[]]
        for _ in 0..<slots {
            result = result.flatMap { prefix in
                (0..<cats).compactMap { cat in
                    !repeats && prefix.contains(cat) ? nil : prefix + [cat]
                }
            }
        }
        return result
    }
}

public enum CatCodeMark: String, Codable, Sendable {
    case exact, present, absent
}

public struct CatCodeFeedback: Codable, Sendable, Equatable, Hashable {
    public let exact: Int
    public let present: Int

    public init(exact: Int, present: Int) {
        self.exact = exact
        self.present = present
    }
}

public enum CatCodeStatus: String, Codable, Sendable {
    case playing, won, lost
}

public struct CatCodeGame: Codable, Sendable, Equatable {
    public let levelNumber: Int
    public let rules: CatCodeRules
    public let code: [Int]
    public private(set) var guesses: [[Int]] = []
    public private(set) var feedbacks: [CatCodeFeedback] = []
    public private(set) var status: CatCodeStatus = .playing
    /// İpucuyla açılan kutular (kutu → kedi).
    public private(set) var revealed: [Int: Int] = [:]
    public private(set) var hintsUsed = 0

    public init(levelNumber: Int, rules: CatCodeRules, code: [Int]) {
        precondition(code.count == rules.slots)
        self.levelNumber = levelNumber
        self.rules = rules
        self.code = code
    }

    public var guessesLeft: Int { totalGuesses - guesses.count }

    public static func feedback(guess: [Int], code: [Int]) -> CatCodeFeedback {
        var exact = 0
        var codeCounts: [Int: Int] = [:]
        var guessCounts: [Int: Int] = [:]
        for (g, c) in zip(guess, code) {
            if g == c {
                exact += 1
            } else {
                codeCounts[c, default: 0] += 1
                guessCounts[g, default: 0] += 1
            }
        }
        let present = guessCounts.reduce(0) { $0 + min($1.value, codeCounts[$1.key] ?? 0) }
        return CatCodeFeedback(exact: exact, present: present)
    }

    /// Konumlu geri bildirim: önce tam eşleşmeler ayrılır, kalanlar soldan sağa eşleşir.
    public static func marks(guess: [Int], code: [Int]) -> [CatCodeMark] {
        var marks = [CatCodeMark](repeating: .absent, count: guess.count)
        var remaining: [Int: Int] = [:]
        for i in guess.indices {
            if guess[i] == code[i] {
                marks[i] = .exact
            } else {
                remaining[code[i], default: 0] += 1
            }
        }
        for i in guess.indices where marks[i] != .exact {
            if let count = remaining[guess[i]], count > 0 {
                marks[i] = .present
                remaining[guess[i]] = count - 1
            }
        }
        return marks
    }

    public func isValid(_ guess: [Int]) -> Bool {
        guess.count == rules.slots && guess.allSatisfy { (0..<rules.cats).contains($0) }
            && (rules.repeats || Set(guess).count == guess.count)
    }

    @discardableResult
    public mutating func submit(_ guess: [Int]) -> CatCodeFeedback? {
        guard status == .playing, isValid(guess) else { return nil }
        let result = Self.feedback(guess: guess, code: code)
        guesses.append(guess)
        feedbacks.append(result)
        if result.exact == rules.slots {
            status = .won
        } else if guesses.count >= totalGuesses {
            status = .lost
        }
        return result
    }

    /// İpucu: henüz bilinmeyen bir kutuyu açar (soldan ilk). Açılan kutu döner.
    @discardableResult
    public mutating func revealBox() -> Int? {
        guard status == .playing else { return nil }
        let known = Set(revealed.keys).union(knownExactSlots)
        guard let slot = (0..<rules.slots).first(where: { !known.contains($0) }) else { return nil }
        revealed[slot] = code[slot]
        hintsUsed += 1
        return slot
    }

    /// Konumlu modda altın patiyle bilinen kutular.
    var knownExactSlots: Set<Int> {
        guard rules.positional else { return [] }
        var result = Set<Int>()
        for guess in guesses {
            for (i, mark) in Self.marks(guess: guess, code: code).enumerated() where mark == .exact { result.insert(i) }
        }
        return result
    }

    /// Ödüllü ek tahmin hakkı (kaybedince).
    public private(set) var extraGuesses = 0

    public mutating func addGuesses(_ count: Int) {
        guard status == .lost else { return }
        extraGuesses += count
        status = .playing
    }

    public var totalGuesses: Int { rules.guesses + extraGuesses }

    /// 1–3 yıldız: kullanılan tahmine göre.
    public var stars: Int {
        guard status == .won else { return 0 }
        if guesses.count <= rules.par && extraGuesses == 0 { return 3 }
        if guesses.count <= rules.par + 2 && extraGuesses == 0 { return 2 }
        return 1
    }

    // MARK: - Çözücü

    /// Şimdiye kadarki geri bildirimlere (ve açılan kutulara) uyan şifreler.
    public func candidates(from pool: [[Int]]? = nil) -> [[Int]] {
        (pool ?? rules.allCodes).filter { candidate in
            revealed.allSatisfy { candidate[$0.key] == $0.value }
                && zip(guesses, feedbacks).allSatisfy { Self.feedback(guess: $0, code: candidate) == $1 }
        }
    }

    /// En iyi tahmin (minimax): en kötü durumda kalan aday sayısını en küçük yapan tahmin.
    /// Büyük kümelerde aday ve tahmin havuzu örneklenir.
    public func bestGuess() -> [Int]? {
        let remaining = candidates()
        guard remaining.count > 2 else { return remaining.first }
        var random = CrushRandom(seed: UInt64(guesses.count + 1) &* 31 &+ UInt64(remaining.count))
        func sample(_ list: [[Int]], _ limit: Int) -> [[Int]] {
            guard list.count > limit else { return list }
            return (0..<limit).map { _ in list[Int(random.next() % UInt64(list.count))] }
        }
        let targets = sample(remaining, 600)
        let pool = sample(remaining, 250)
        var best: (worst: Int, guess: [Int])?
        for guess in pool {
            var buckets: [CatCodeFeedback: Int] = [:]
            for target in targets { buckets[Self.feedback(guess: guess, code: target), default: 0] += 1 }
            let worst = buckets.values.max() ?? 0
            if best == nil || worst < best!.worst { best = (worst, guess) }
        }
        return best?.guess
    }
}

/// Bölümler: dört zorluk basamağı, şifreler tohumla kararlı. Günlük şifre tarihten üretilir.
public enum CatCodeCatalog {
    public static let levelCount = 120

    public static func rules(for number: Int) -> CatCodeRules {
        switch number {
        case ...15: CatCodeRules(slots: 3, cats: 4, repeats: false, positional: true, guesses: 8, par: 3)
        case ...50: CatCodeRules(slots: 4, cats: 6, repeats: false, positional: false, guesses: 10, par: 5)
        case ...90: CatCodeRules(slots: 4, cats: 6, repeats: true, positional: false, guesses: 10, par: 5)
        default: CatCodeRules(slots: 5, cats: 8, repeats: true, positional: false, guesses: 12, par: 7)
        }
    }

    /// Zorluk basamağı (0…3).
    public static func tier(of number: Int) -> Int {
        switch number {
        case ...15: 0
        case ...50: 1
        case ...90: 2
        default: 3
        }
    }

    public static func game(level number: Int) -> CatCodeGame {
        let rules = rules(for: number)
        return CatCodeGame(levelNumber: number, rules: rules, code: code(rules: rules, seed: UInt64(number) &* 2_654_435_761 &+ 7))
    }

    /// Günlük şifre: herkese aynı (gün numarasından), 4 kutu, 6 kedi, tekrar var.
    public static let dailyRules = CatCodeRules(slots: 4, cats: 6, repeats: true, positional: false, guesses: 10, par: 5)

    public static func daily(dayNumber: Int) -> CatCodeGame {
        CatCodeGame(levelNumber: 0, rules: dailyRules, code: code(rules: dailyRules, seed: UInt64(max(dayNumber, 0)) &* 40_503 &+ 1_009))
    }

    static func code(rules: CatCodeRules, seed: UInt64) -> [Int] {
        var random = CrushRandom(seed: seed)
        var result: [Int] = []
        while result.count < rules.slots {
            let cat = Int(random.next() % UInt64(rules.cats))
            if rules.repeats || !result.contains(cat) { result.append(cat) }
        }
        return result
    }
}
