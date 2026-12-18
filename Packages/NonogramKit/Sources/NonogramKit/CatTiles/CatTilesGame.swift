import Foundation

/// Kedi Taşları (üçlü taş eşleştirme): üst üste dizilmiş kedi portreli taşlar. Üstü açık bir taşa
/// dokununca 7 yerli tepsiye iner; aynı kediden üç taş yan yana gelince silinir. Bütün taşlar
/// silinince bölüm kazanılır, tepsi eşleşmeden dolarsa kaybedilir.
///
/// Konumlar yarım taş birimindedir: bir taş 2×2 yer kaplar, böylece üst katlar yarım taş kayık
/// durabilir. Üst katta, bu taşla kesişen bir taş varsa taş kapalıdır.
public struct CatTile: Hashable, Codable, Sendable, Identifiable {
    public let id: Int
    public var kind: Int
    public let layer: Int
    public let x: Int
    public let y: Int

    public init(id: Int, kind: Int, layer: Int, x: Int, y: Int) {
        self.id = id
        self.kind = kind
        self.layer = layer
        self.x = x
        self.y = y
    }

    /// `other` bu taşın üstünde ve onu (kısmen de olsa) örtüyor mu?
    public func isCovered(by other: CatTile) -> Bool {
        other.layer > layer && abs(other.x - x) < 2 && abs(other.y - y) < 2
    }
}

public struct CatTilesGame: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case playing, won, lost
    }

    /// Taşın tepsiye geldiği yer.
    public enum Source: String, Codable, Sendable {
        case board, stash
    }

    public static let trayCapacity = 7
    public static let stashCapacity = 3

    public let levelNumber: Int
    /// Tahtada kalan taşlar.
    public private(set) var board: [CatTile]
    /// Tepsideki taşlar (aynı kediler yan yana).
    public private(set) var tray: [CatTile] = []
    /// Tepsiden çıkarılan taşlar: tahtanın altında, her zaman alınabilir.
    public private(set) var stash: [CatTile] = []
    public private(set) var status: Status = .playing
    public private(set) var moves = 0
    public private(set) var triplesCleared = 0
    public private(set) var undosUsed = 0
    public private(set) var shufflesUsed = 0
    public private(set) var popsUsed = 0
    /// Geri alınabilecek son hamle (eşleşme olduysa geri alınamaz).
    public private(set) var lastMove: LastMove?
    public let totalTiles: Int
    private var random: CrushRandom

    public struct LastMove: Codable, Equatable, Sendable {
        public let tile: CatTile
        public let source: Source
    }

    public init(levelNumber: Int, tiles: [CatTile], seed: UInt64 = 1) {
        self.levelNumber = levelNumber
        board = tiles
        totalTiles = tiles.count
        random = CrushRandom(seed: seed &+ 0xC47)
    }

    public var tilesLeft: Int { board.count + tray.count + stash.count }

    public func isFree(_ tile: CatTile) -> Bool {
        !board.contains { tile.isCovered(by: $0) }
    }

    public var freeTiles: [CatTile] { board.filter(isFree) }

    public struct TapResult: Equatable, Sendable {
        public let tile: CatTile
        public let source: Source
        /// Tepside yerleştiği sıra (eşleşmeden önce).
        public let trayIndex: Int
        /// Silinen üçlü (yoksa boş).
        public let cleared: [CatTile]
        /// Bu hamleyle üstü açılan taşlar.
        public let uncovered: [CatTile]
        public let status: Status
    }

    /// Tahtadaki ya da kenardaki bir taşa dokunuş. Kapalı taşa ya da oyun bittiyse `nil`.
    @discardableResult
    public mutating func tap(_ id: Int) -> TapResult? {
        guard status == .playing, tray.count < Self.trayCapacity else { return nil }
        let tile: CatTile
        let source: Source
        var uncovered: [CatTile] = []
        if let index = board.firstIndex(where: { $0.id == id }) {
            guard isFree(board[index]) else { return nil }
            tile = board.remove(at: index)
            source = .board
            uncovered = board.filter { below in below.isCovered(by: tile) && isFree(below) }
        } else if let index = stash.firstIndex(where: { $0.id == id }) {
            tile = stash.remove(at: index)
            source = .stash
        } else {
            return nil
        }
        moves += 1
        let trayIndex = insertIntoTray(tile)
        var cleared: [CatTile] = []
        let same = tray.filter { $0.kind == tile.kind }
        if same.count >= 3 {
            cleared = Array(same.prefix(3))
            let ids = Set(cleared.map(\.id))
            tray.removeAll { ids.contains($0.id) }
            triplesCleared += 1
            lastMove = nil
        } else {
            lastMove = LastMove(tile: tile, source: source)
        }
        updateStatus()
        return TapResult(tile: tile, source: source, trayIndex: trayIndex, cleared: cleared, uncovered: uncovered, status: status)
    }

    /// Aynı kedinin yanına, yoksa sona.
    private mutating func insertIntoTray(_ tile: CatTile) -> Int {
        if let last = tray.lastIndex(where: { $0.kind == tile.kind }) {
            tray.insert(tile, at: last + 1)
            return last + 1
        }
        tray.append(tile)
        return tray.count - 1
    }

    private mutating func updateStatus() {
        if board.isEmpty, tray.isEmpty, stash.isEmpty {
            status = .won
        } else if tray.count >= Self.trayCapacity {
            status = .lost
        } else {
            status = .playing
        }
    }

    // MARK: - Güçlendiriciler

    public var canUndo: Bool { status == .playing && lastMove != nil }

    /// Son taşı yerine geri koyar.
    @discardableResult
    public mutating func undo() -> CatTile? {
        guard canUndo, let move = lastMove, let index = tray.firstIndex(where: { $0.id == move.tile.id }) else { return nil }
        tray.remove(at: index)
        switch move.source {
        case .board: board.append(move.tile)
        case .stash: stash.append(move.tile)
        }
        lastMove = nil
        undosUsed += 1
        return move.tile
    }

    public var canShuffle: Bool { status == .playing && board.count > 1 }

    /// Tahtadaki taşların kedilerini karıştırır (yerleri aynı kalır).
    public mutating func shuffle() {
        guard canShuffle else { return }
        var kinds = board.map(\.kind)
        kinds.shuffle(using: &random)
        for index in board.indices { board[index].kind = kinds[index] }
        lastMove = nil
        shufflesUsed += 1
    }

    /// Kenar boşsa ve tepside taş varsa (oyun tepsi dolduğu için bittiyse de).
    public var canPopOut: Bool {
        status != .won && stash.isEmpty && !tray.isEmpty
    }

    /// Tepsideki ilk üç taşı kenara çıkarır; tepsi dolduğu için biten oyun sürer.
    @discardableResult
    public mutating func popOut() -> [CatTile] {
        guard canPopOut else { return [] }
        let moved = Array(tray.prefix(Self.stashCapacity))
        tray.removeFirst(moved.count)
        stash = moved
        lastMove = nil
        popsUsed += 1
        updateStatus()
        return moved
    }

    public var boostersUsed: Int { undosUsed + shufflesUsed + popsUsed }

    /// 3 yıldız güçlendiricisiz, 2 yıldız en fazla iki güçlendiriciyle, yoksa 1.
    public var stars: Int {
        switch boostersUsed {
        case 0: 3
        case ...2: 2
        default: 1
        }
    }

    // MARK: - İpucu

    /// Önerilen taş: üçlüyü tamamlayan, tepsideki ikiliyi büyüten, üçü birden açık olan kedi;
    /// yoksa en çok taşı açan.
    public var hint: CatTile? {
        guard status == .playing else { return nil }
        let candidates = stash + freeTiles
        guard !candidates.isEmpty else { return nil }
        var trayCount: [Int: Int] = [:]
        for tile in tray { trayCount[tile.kind, default: 0] += 1 }
        var freeCount: [Int: Int] = [:]
        for tile in candidates { freeCount[tile.kind, default: 0] += 1 }
        func score(_ tile: CatTile) -> Int {
            let inTray = trayCount[tile.kind] ?? 0
            let free = freeCount[tile.kind] ?? 0
            if inTray == 2 { return 1000 }
            if inTray + free >= 3 { return 500 + inTray * 100 + uncoverCount(tile) }
            let room = Self.trayCapacity - tray.count
            // Tepsi daralınca yeni kedi açmak tehlikeli
            let penalty = inTray == 0 ? (room <= 3 ? 300 : 40) : 0
            return 200 + inTray * 60 + uncoverCount(tile) * 10 - penalty
        }
        return candidates.max { (score($0), -$0.id) < (score($1), -$1.id) }
    }

    private func uncoverCount(_ tile: CatTile) -> Int {
        guard board.contains(where: { $0.id == tile.id }) else { return 0 }
        let rest = board.filter { $0.id != tile.id }
        return rest.filter { below in
            below.isCovered(by: tile) && !rest.contains { below.isCovered(by: $0) }
        }.count
    }
}
