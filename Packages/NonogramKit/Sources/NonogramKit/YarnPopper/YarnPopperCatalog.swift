import Foundation

/// Yumak Patlat bölümü: başlangıç tahtası, atış sayısı ve tavan baskısı.
public struct YarnPopperLevel: Sendable, Equatable {
    public let number: Int
    public let cells: [YarnPopperCell?]
    public let shots: Int
    public let pressure: Int?
    public let colorCount: Int
    public let pattern: YarnPopperPattern

    public init(number: Int, cells: [YarnPopperCell?], shots: Int, pressure: Int?, colorCount: Int,
                pattern: YarnPopperPattern = .full) {
        self.number = number
        self.cells = cells
        self.shots = shots
        self.pressure = pressure
        self.colorCount = colorCount
        self.pattern = pattern
    }

    public var region: Int { (number - 1) / YarnPopperCatalog.levelsPerRegion }
    public var isBoss: Bool { number % YarnPopperCatalog.levelsPerRegion == 0 }
}

/// Tahtanın deseni (bölümler sırayla değişir).
public enum YarnPopperPattern: String, Sendable, CaseIterable {
    case full, triangle, heart, columns, paw, castle
}

/// Bölge: 30 bölüm, kendi zemini ve adı (uygulamada çevrilir).
public struct YarnPopperRegion: Sendable, Identifiable, Equatable {
    public let index: Int
    public var id: Int { index }
    public let key: String

    public static let all: [YarnPopperRegion] = ["attic", "garden", "library", "harbor", "rooftops"].enumerated().map {
        YarnPopperRegion(index: $0.offset, key: $0.element)
    }
}

/// 150 bölüm, tohumlu olarak üretilir. Atış sayıları bir botla ölçülüp `YarnPopperTuning`'e
/// yazılır (bkz. YarnPopperBalanceTests).
public enum YarnPopperCatalog {
    public static let levelsPerRegion = 30
    public static let levelCount = 150

    public struct Parameters: Sendable, Equatable {
        public let rows: Int
        public let colors: Int
        public let kittens: Int
        public let stones: Int
        public let pressure: Int?
        public let cluster: Double
        public let pattern: YarnPopperPattern
    }

    public static func parameters(_ number: Int) -> Parameters {
        let n = max(1, number)
        let t = Double(n - 1) / Double(levelCount - 1)
        let colors = n <= 8 ? 3 : (n <= 35 ? 4 : (n <= 95 ? 5 : 6))
        let rows = min(8, 4 + n / 22)
        let kittens = min(4, 1 + n / 35)
        let stones = n < 20 ? 0 : min(6, 1 + (n - 20) / 25)
        let isBoss = n % levelsPerRegion == 0
        let pressure: Int? = isBoss ? 6 : (n >= 30 && n % 4 == 0 ? (n >= 100 ? 5 : 7) : nil)
        let patterns = YarnPopperPattern.allCases
        let pattern = n <= 4 ? .full : patterns[n % patterns.count]
        return Parameters(rows: rows, colors: colors, kittens: kittens, stones: stones, pressure: pressure,
                          cluster: 0.5 - 0.2 * t, pattern: pattern)
    }

    public static func level(_ number: Int) -> YarnPopperLevel {
        let tuning = YarnPopperTuning.entry(number)
        return level(number, salt: tuning.salt, shots: tuning.shots)
    }

    public static func level(_ number: Int, salt: Int, shots: Int) -> YarnPopperLevel {
        let parameters = parameters(number)
        return YarnPopperLevel(number: number, cells: layout(number, salt: salt), shots: shots,
                               pressure: parameters.pressure, colorCount: parameters.colors, pattern: parameters.pattern)
    }

    /// Başlangıç tahtası.
    public static func layout(_ number: Int, salt: Int) -> [YarnPopperCell?] {
        let p = parameters(number)
        var random = CrushRandom(seed: UInt64(number) &* 1_000_003 &+ UInt64(salt) &* 7_777 &+ 99)
        func roll(_ n: Int) -> Int { Int(random.next() % UInt64(max(n, 1))) }
        func chance(_ value: Double) -> Bool { Double(random.next() % 10_000) / 10_000 < value }

        var colors: [Int?] = Array(repeating: nil, count: YarnPopperGame.maxRows * YarnPopperGame.columns)
        func idx(_ slot: YarnSlot) -> Int { slot.row * YarnPopperGame.columns + slot.column }
        // Renk paleti: bölüm başına karıştırılmış 8 renkten ilk `colors` tanesi
        var palette = Array(0..<8)
        for i in stride(from: palette.count - 1, to: 0, by: -1) { palette.swapAt(i, roll(i + 1)) }
        palette = Array(palette.prefix(p.colors))

        for row in 0..<p.rows {
            for column in 0..<YarnPopperGame.columns(inRow: row) {
                let slot = YarnSlot(row, column)
                let center = YarnPopperGame.center(of: slot, drops: 0)
                guard inMask(p.pattern, row: row, x: center.x, rows: p.rows) else { continue }
                // Kümeli renkler: komşu bir yumağın rengini çoğu zaman tekrarla
                let earlier = YarnPopperGame.neighbors(of: slot).filter { $0 < slot }.compactMap { colors[idx($0)] }
                if !earlier.isEmpty, chance(p.cluster) {
                    colors[idx(slot)] = earlier[roll(earlier.count)]
                } else {
                    colors[idx(slot)] = palette[roll(palette.count)]
                }
            }
        }

        var kinds: [YarnPopperCell.Kind?] = colors.map { $0.map { .yarn($0) } }
        // Yavrular: tavana yakın (üst iki satır), birbirine değmeyen ve yana yayılmış yerlerde
        let occupied = kinds.indices.filter { kinds[$0] != nil }.map { YarnSlot($0 / YarnPopperGame.columns, $0 % YarnPopperGame.columns) }
        var spots = occupied.filter { $0.row <= 1 }
        var kittens: [YarnSlot] = []
        while kittens.count < p.kittens, !spots.isEmpty {
            let slot = spots.remove(at: roll(spots.count))
            let blocked = kittens.contains { $0 == slot || YarnPopperGame.neighbors(of: $0).contains(slot) }
            // En az iki yumağa dolanmış olsun
            let tangles = YarnPopperGame.neighbors(of: slot).filter { kinds[idx($0)] != nil }.count
            if !blocked && tangles >= 2 { kittens.append(slot) }
        }
        for slot in kittens { kinds[idx(slot)] = .kitten }
        // Taşlar: yavruların yanına konmaz
        var stoneSpots = occupied.filter { slot in
            slot.row >= 2 && !kittens.contains(slot)
        }
        var stones = 0
        while stones < p.stones, !stoneSpots.isEmpty {
            let slot = stoneSpots.remove(at: roll(stoneSpots.count))
            kinds[idx(slot)] = .stone
            stones += 1
        }

        // Tavana bağlı olmayanları ayıkla
        var cells: [YarnPopperCell?] = []
        var id = 1
        for kind in kinds {
            if let kind {
                cells.append(YarnPopperCell(id: id, kind: kind))
                id += 1
            } else {
                cells.append(nil)
            }
        }
        var probe = YarnPopperGame(level: YarnPopperLevel(number: number, cells: cells, shots: 1, pressure: nil, colorCount: p.colors))
        _ = probe.removeDetached()
        return probe.cells
    }

    static func inMask(_ pattern: YarnPopperPattern, row: Int, x: Double, rows: Int) -> Bool {
        let u = (x - YarnPopperGame.width / 2) / (YarnPopperGame.width / 2)
        let v = rows > 1 ? Double(row) / Double(rows - 1) : 0
        switch pattern {
        case .full:
            return true
        case .triangle:
            return abs(u) <= 1.02 - v * 0.8
        case .heart:
            if v < 0.4 { return min(abs(u - 0.45), abs(u + 0.45)) <= 0.5 }
            return abs(u) <= 1.0 - (v - 0.4) / 0.6 * 0.9
        case .columns:
            return v < 0.25 || Int(x) % 3 != 2
        case .paw:
            if v < 0.45 { return [-0.72, -0.24, 0.24, 0.72].contains { abs(u - $0) <= 0.2 } }
            return abs(u) <= 0.8 - (v - 0.45) * 0.4
        case .castle:
            if row == 0 { return (Int(x) / 2) % 2 == 0 }
            return abs(u) <= 0.95
        }
    }
}
