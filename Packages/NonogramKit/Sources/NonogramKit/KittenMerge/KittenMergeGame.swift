import Foundation

/// Yavru Birleştir: 4×4 tahtada 2048 kuralları. Kaydırınca bütün taşlar o yöne kayar; aynı
/// basamaktaki iki taş çarpışınca bir üst basamağa birleşir. Bir taş bir hamlede en fazla bir kez
/// birleşir ve birleşme hareket yönündeki uçtan başlar. Tahtayı değiştiren her hamleden sonra boş
/// bir kareye yeni taş gelir (%90 en küçük, %10 bir üstü). Sıradaki taş önceden bilinir (Threes).
/// Boş kare ve eşit komşu kalmayınca oyun biter.
///
/// Basamak 0 yün yumağıdır (değer 2), basamak 1 minik yavru (4), sonra kedi türleri gelir.
/// Bir birleşmenin puanı yeni taşın değeridir (2^(basamak+1)). Aynı hamlede birden çok birleşme
/// kombo çarpanı alır: 2 birleşme ×1,5, 3 ve fazlası ×2.
public struct KittenMergeGame: Codable, Sendable, Equatable {
    public static let size = 4
    public static let cellCount = size * size
    /// Ulaşılabilecek en yüksek basamak (daha yukarısı birleşmez).
    public static let maxLevel = 15
    /// 2048 değerindeki taşın basamağı.
    public static let goalLevel = 10

    public private(set) var cells: [KittenMergeTile?]
    /// Sıradaki taşın basamağı (önizleme).
    public private(set) var nextLevel: Int
    public private(set) var score = 0
    public private(set) var moves = 0
    public private(set) var merges = 0
    /// Tahtada şimdiye dek görülen en yüksek basamak.
    public private(set) var bestLevel = 0
    /// Tek hamledeki en çok birleşme.
    public private(set) var bestComboMerges = 0
    /// Bu oyunda fırça kullanıldı mı.
    public private(set) var brushesUsed = 0
    private var random: CrushRandom
    private var nextID = 1

    public init(seed: UInt64) {
        cells = Array(repeating: nil, count: Self.cellCount)
        random = CrushRandom(seed: seed)
        nextLevel = 0
        nextLevel = rollLevel()
        spawn()
        spawn()
    }

    /// Testler ve örnek veri için: tahtayı doğrudan kurar.
    public init(levels: [Int?], seed: UInt64 = 1, nextLevel: Int = 0) {
        precondition(levels.count == Self.cellCount)
        random = CrushRandom(seed: seed)
        self.nextLevel = nextLevel
        cells = []
        for level in levels {
            if let level {
                cells.append(KittenMergeTile(id: nextID, level: level))
                nextID += 1
            } else {
                cells.append(nil)
            }
        }
        bestLevel = levels.compactMap { $0 }.max() ?? 0
    }

    public subscript(row: Int, column: Int) -> KittenMergeTile? {
        cells[row * Self.size + column]
    }

    public static func value(of level: Int) -> Int { 1 << (level + 1) }

    public var emptyCount: Int { cells.filter { $0 == nil }.count }

    public var isOver: Bool { !KittenMergeDirection.allCases.contains { canMove($0) } }

    public var reachedGoal: Bool { bestLevel >= Self.goalLevel }

    // MARK: - Hamle

    public func canMove(_ direction: KittenMergeDirection) -> Bool {
        for line in Self.lines(direction) {
            var previous: KittenMergeTile?
            var sawEmpty = false
            for index in line {
                guard let tile = cells[index] else {
                    sawEmpty = true
                    continue
                }
                if sawEmpty { return true }
                if let previous, previous.level == tile.level, tile.level < Self.maxLevel { return true }
                previous = tile
            }
        }
        return false
    }

    @discardableResult
    public mutating func move(_ direction: KittenMergeDirection) -> KittenMergeMove? {
        var slides: [KittenMergeMove.Slide] = []
        var merged: [KittenMergeMove.Merge] = []
        var newCells = cells
        for line in Self.lines(direction) {
            var output: [KittenMergeTile] = []
            var mergedLast = false
            for index in line {
                guard let tile = cells[index] else { continue }
                if let last = output.last, !mergedLast, last.level == tile.level, tile.level < Self.maxLevel {
                    let target = line[output.count - 1]
                    let grown = KittenMergeTile(id: last.id, level: last.level + 1)
                    output[output.count - 1] = grown
                    slides.append(.init(id: tile.id, from: index, to: target))
                    merged.append(.init(survivorID: last.id, consumedID: tile.id, index: target, level: grown.level))
                    mergedLast = true
                } else {
                    let target = line[output.count]
                    if target != index { slides.append(.init(id: tile.id, from: index, to: target)) }
                    output.append(tile)
                    mergedLast = false
                }
            }
            for (offset, index) in line.enumerated() {
                newCells[index] = offset < output.count ? output[offset] : nil
            }
        }
        guard !slides.isEmpty else { return nil }
        cells = newCells
        moves += 1
        merges += merged.count
        bestComboMerges = max(bestComboMerges, merged.count)
        let multiplier = Self.comboMultiplier(merged.count)
        let base = merged.reduce(0) { $0 + Self.value(of: $1.level) }
        let points = Int((Double(base) * multiplier).rounded())
        score += points
        let previousBest = bestLevel
        bestLevel = max(bestLevel, merged.map(\.level).max() ?? 0)
        let spawned = spawn()
        return KittenMergeMove(
            direction: direction, slides: slides, merges: merged, spawned: spawned,
            points: points, multiplier: multiplier,
            newBestLevel: bestLevel > previousBest ? bestLevel : nil
        )
    }

    public static func comboMultiplier(_ mergeCount: Int) -> Double {
        switch mergeCount {
        case ..<2: 1
        case 2: 1.5
        default: 2
        }
    }

    /// Fırça: bir taşı tahtadan kaldırır. Tahtada tek taş kaldıysa kaldırılmaz.
    @discardableResult
    public mutating func brush(at index: Int) -> KittenMergeTile? {
        guard cells.indices.contains(index), let tile = cells[index], cells.compactMap({ $0 }).count > 1 else { return nil }
        cells[index] = nil
        brushesUsed += 1
        return tile
    }

    // MARK: - Yeni taş

    @discardableResult
    private mutating func spawn() -> KittenMergeMove.Spawn? {
        let empty = cells.indices.filter { cells[$0] == nil }
        guard !empty.isEmpty else { return nil }
        let index = empty[Int(random.next() % UInt64(empty.count))]
        let tile = KittenMergeTile(id: nextID, level: nextLevel)
        nextID += 1
        cells[index] = tile
        bestLevel = max(bestLevel, tile.level)
        nextLevel = rollLevel()
        return .init(id: tile.id, index: index, level: tile.level)
    }

    private mutating func rollLevel() -> Int {
        random.next() % 10 == 0 ? 1 : 0
    }

    /// Bir yöndeki satır/sütunlar; her biri hareket yönündeki uçtan başlar.
    static func lines(_ direction: KittenMergeDirection) -> [[Int]] {
        let n = size
        return (0..<n).map { k in
            switch direction {
            case .left: (0..<n).map { k * n + $0 }
            case .right: (0..<n).reversed().map { k * n + $0 }
            case .up: (0..<n).map { $0 * n + k }
            case .down: (0..<n).reversed().map { $0 * n + k }
            }
        }
    }
}

public struct KittenMergeTile: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: Int
    public let level: Int

    public init(id: Int, level: Int) {
        self.id = id
        self.level = level
    }
}

public enum KittenMergeDirection: String, Codable, Sendable, CaseIterable {
    case up, down, left, right
}

/// Bir hamlenin sonucu (arayüz efektleri için).
public struct KittenMergeMove: Sendable, Equatable {
    public struct Slide: Sendable, Equatable {
        public let id: Int
        public let from: Int
        public let to: Int
    }

    public struct Merge: Sendable, Equatable {
        /// Kalan taşın kimliği (yeni basamağı alır).
        public let survivorID: Int
        /// Kaybolan taşın kimliği (kalan taşın üstüne kayar).
        public let consumedID: Int
        public let index: Int
        public let level: Int
    }

    public struct Spawn: Sendable, Equatable {
        public let id: Int
        public let index: Int
        public let level: Int
    }

    public let direction: KittenMergeDirection
    public let slides: [Slide]
    public let merges: [Merge]
    public let spawned: Spawn?
    public let points: Int
    public let multiplier: Double
    /// Bu hamlede ilk kez ulaşılan en yüksek basamak.
    public let newBestLevel: Int?
}
