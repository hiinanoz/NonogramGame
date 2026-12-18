import Foundation

/// Yumak Patlat: altıgen ızgarada balon atıcı (Puzzle Bobble türü).
///
/// Alttaki atıcıdan yumak fırlatılır; yan duvarlardan seker, tavana ya da bir yumağa değince en
/// yakın boş yuvaya oturur. Aynı renkte 3 ya da daha fazla bağlı yumak patlar. Tavana bağlı
/// olmayan her şey düşer. Tavana yakın yavru kediler yumaklara dolanmıştır: çevrelerindeki
/// yumaklar temizlenince (ya da tutundukları yer düşünce) kurtulurlar. Bütün yavrular kurtulunca bölüm kazanılır; atış biterse ya da yumaklar alt çizgiyi
/// geçerse kaybedilir.
///
/// Birimler: yumak çapı 1. Tahta 8 yumak genişliğinde; tek satırlar yarım yumak kaydırılmış ve
/// 7 yumaklıktır. Satır yüksekliği √3/2. Tavan her inişte bir satır aşağı gelir (`drops`).
public struct YarnPopperGame: Codable, Sendable, Equatable {
    public static let columns = 8
    /// Yumaklar bu görünür satıra ulaşırsa oyun biter (0…11 serbest).
    public static let deadRow = 12
    /// Izgarada tutulan en çok satır.
    public static let maxRows = 14
    public static let radius = 0.5
    public static let rowHeight = 0.8660254037844386
    public static let width = Double(columns)
    /// Atıcının merkezi.
    public static let shooter = YarnPoint(x: width / 2, y: Double(deadRow) * rowHeight + 1.5)
    /// Değme mesafesi (merkezler arası): çaptan biraz kısa, affedici.
    public static let hitDistance = 0.85
    /// Bu kadar patlatma/düşürme ile sıradaki atış bomba olur.
    public static let chargeGoal = 24
    /// Nişan açısının yataydan en az sapması (derece).
    public static let minAngle = 10.0

    public let levelNumber: Int
    public private(set) var cells: [YarnPopperCell?]
    public private(set) var drops = 0
    public private(set) var shotsLeft: Int
    public let shotsTotal: Int
    public private(set) var current: YarnShotKind
    public private(set) var next: YarnShotKind
    public private(set) var score = 0
    public private(set) var rescued = 0
    public let kittensTotal: Int
    /// Tavan baskısı: bu kadar boş atıştan sonra tavan iner (`nil`: inmez).
    public let pressure: Int?
    public private(set) var missStreak = 0
    public private(set) var charge = 0
    public private(set) var status: YarnPopperStatus = .playing
    public private(set) var rainbowsUsed = 0
    /// Tek atıştaki en çok patlayan + düşen yumak.
    public private(set) var bestShot = 0
    private var random: CrushRandom
    private var nextID: Int

    public init(level: YarnPopperLevel, seed: UInt64? = nil) {
        levelNumber = level.number
        cells = level.cells
        shotsLeft = level.shots
        shotsTotal = level.shots
        kittensTotal = level.cells.filter { $0?.kind == .kitten }.count
        pressure = level.pressure
        random = CrushRandom(seed: seed ?? UInt64(level.number) &* 7919 &+ 17)
        nextID = (level.cells.compactMap { $0?.id }.max() ?? 0) + 1
        current = .yarn(0)
        next = .yarn(0)
        current = .yarn(randomColor())
        next = .yarn(randomColor())
    }

    // MARK: - Izgara

    public static func columns(inRow row: Int) -> Int { row % 2 == 0 ? columns : columns - 1 }

    public static func isValid(_ slot: YarnSlot) -> Bool {
        slot.row >= 0 && slot.row < maxRows && slot.column >= 0 && slot.column < columns(inRow: slot.row)
    }

    static func index(_ slot: YarnSlot) -> Int { slot.row * columns + slot.column }

    public subscript(slot: YarnSlot) -> YarnPopperCell? {
        Self.isValid(slot) ? cells[Self.index(slot)] : nil
    }

    /// Yuvanın merkezi (tavanın şimdiki inişiyle).
    public func center(of slot: YarnSlot) -> YarnPoint {
        Self.center(of: slot, drops: drops)
    }

    public static func center(of slot: YarnSlot, drops: Int) -> YarnPoint {
        let offset = slot.row % 2 == 0 ? radius : 2 * radius
        return YarnPoint(x: Double(slot.column) + offset, y: Double(slot.row + drops) * rowHeight + radius)
    }

    public static func neighbors(of slot: YarnSlot) -> [YarnSlot] {
        let r = slot.row, c = slot.column
        let candidates: [YarnSlot] = r % 2 == 0
            ? [.init(r, c - 1), .init(r, c + 1), .init(r - 1, c - 1), .init(r - 1, c), .init(r + 1, c - 1), .init(r + 1, c)]
            : [.init(r, c - 1), .init(r, c + 1), .init(r - 1, c), .init(r - 1, c + 1), .init(r + 1, c), .init(r + 1, c + 1)]
        return candidates.filter(isValid)
    }

    public var occupiedSlots: [YarnSlot] {
        cells.indices.compactMap { i in
            cells[i] == nil ? nil : YarnSlot(i / Self.columns, i % Self.columns)
        }
    }

    /// Tahtada kalan yumak renkleri.
    public var colorsOnBoard: [Int] {
        Array(Set(cells.compactMap { cell -> Int? in
            if case .yarn(let color)? = cell?.kind { return color }
            return nil
        })).sorted()
    }

    /// En alttaki yumağın görünür satırı (uyarı çizgisi için).
    public var lowestVisibleRow: Int {
        (occupiedSlots.map(\.row).max() ?? -1) + drops
    }

    public var kittensLeft: Int { kittensTotal - rescued }

    // MARK: - Nişan

    /// Açı (derece, 0 sağ, 90 yukarı) ile atışın yolu ve oturacağı yuva.
    public func trace(angle degrees: Double) -> YarnTrace {
        let clamped = min(max(degrees, Self.minAngle), 180 - Self.minAngle)
        let radians = clamped * .pi / 180
        var direction = YarnPoint(x: cos(radians), y: -sin(radians))
        var position = Self.shooter
        var points = [position]
        let step = 0.12
        let ceiling = Double(drops) * Self.rowHeight
        let occupied = occupiedSlots.map { ($0, center(of: $0)) }
        for _ in 0..<4000 {
            position.x += direction.x * step
            position.y += direction.y * step
            if position.x < Self.radius {
                position.x = 2 * Self.radius - position.x
                direction.x = -direction.x
                points.append(position)
            } else if position.x > Self.width - Self.radius {
                position.x = 2 * (Self.width - Self.radius) - position.x
                direction.x = -direction.x
                points.append(position)
            }
            var touching: [YarnSlot] = []
            var hit: YarnSlot?
            var hitDistance = Double.infinity
            for (slot, point) in occupied {
                let distance = position.distance(to: point)
                if distance < 1.0 { touching.append(slot) }
                if distance < Self.hitDistance, distance < hitDistance {
                    hit = slot
                    hitDistance = distance
                }
            }
            let reachedCeiling = position.y - Self.radius <= ceiling
            guard hit != nil || reachedCeiling else { continue }
            var candidates = Set(touching.flatMap(Self.neighbors).filter { self[$0] == nil })
            if position.y < ceiling + Self.rowHeight {
                for column in 0..<Self.columns where self[YarnSlot(0, column)] == nil {
                    candidates.insert(YarnSlot(0, column))
                }
            }
            if candidates.isEmpty {
                candidates = Set((0..<Self.maxRows).flatMap { row in
                    (0..<Self.columns(inRow: row)).map { YarnSlot(row, $0) }
                }.filter { self[$0] == nil })
            }
            guard let landing = candidates.min(by: {
                center(of: $0).distance(to: position) < center(of: $1).distance(to: position)
                    || (center(of: $0).distance(to: position) == center(of: $1).distance(to: position) && $0 < $1)
            }) else { break }
            points.append(center(of: landing))
            return YarnTrace(points: points, landing: landing, hit: hit)
        }
        return YarnTrace(points: points, landing: nil, hit: nil)
    }

    // MARK: - Atış

    /// Sıradaki yumakla şimdikini yer değiştirir.
    public mutating func swap() {
        guard status == .playing else { return }
        (current, next) = (next, current)
    }

    /// Bu atışı gökkuşağı yumağına çevirir (bölüm başına bir kez, yardımcı).
    @discardableResult
    public mutating func useRainbow() -> Bool {
        guard status == .playing, current != .rainbow else { return false }
        current = .rainbow
        rainbowsUsed += 1
        return true
    }

    @discardableResult
    public mutating func shoot(angle: Double) -> YarnShotResult? {
        guard status == .playing, shotsLeft > 0 else { return nil }
        let path = trace(angle: angle)
        guard let landing = path.landing else { return nil }
        let shot = current
        shotsLeft -= 1
        let id = nextID
        nextID += 1

        var popped: [YarnRemoved] = []
        switch shot {
        case .bomb:
            // Bomba oturduğu yerde patlar: çevresindeki halka da gider (taşlar dahil, yavrular hariç)
            for slot in [landing] + Self.neighbors(of: landing) {
                guard let cell = self[slot], cell.kind != .kitten else { continue }
                popped.append(YarnRemoved(slot: slot, cell: cell))
                cells[Self.index(slot)] = nil
            }
            popped.insert(YarnRemoved(slot: landing, cell: YarnPopperCell(id: id, kind: .bomb)), at: 0)
        case .rainbow, .yarn:
            let color: Int
            if case .yarn(let value) = shot {
                color = value
            } else {
                // Gökkuşağı: değdiği yumağın rengini alır (yoksa komşulardaki en kalabalık renk)
                color = Self.rainbowColor(hit: path.hit.flatMap { self[$0] }, around: Self.neighbors(of: landing).compactMap { self[$0] })
                    ?? colorsOnBoard.first ?? 0
            }
            cells[Self.index(landing)] = YarnPopperCell(id: id, kind: .yarn(color))
            let group = sameColorGroup(from: landing, color: color)
            if group.count >= 3 {
                for slot in group {
                    if let cell = self[slot] { popped.append(YarnRemoved(slot: slot, cell: cell)) }
                    cells[Self.index(slot)] = nil
                }
            }
        }

        let (dropped, freed) = removeDetached()
        rescued += freed.count
        let cleared = popped.filter { $0.cell.kind != .bomb }.count + dropped.count
        bestShot = max(bestShot, cleared)
        let points = popped.filter { $0.cell.kind != .bomb }.count * 10
            + dropped.count * 20 + (dropped.count >= 6 ? dropped.count * 10 : 0)
            + freed.count * 150
        score += points

        var ceilingDropped = false
        if cleared == 0 {
            missStreak += 1
            if let pressure, missStreak >= pressure {
                missStreak = 0
                drops += 1
                ceilingDropped = true
            }
        } else {
            missStreak = 0
        }

        charge += cleared
        let earnedBomb = charge >= Self.chargeGoal
        if earnedBomb { charge = 0 }

        // Sonuç
        var winBonus = 0
        if kittensLeft == 0 || occupiedSlots.isEmpty {
            status = .won
            rescued = kittensTotal
            winBonus = shotsLeft * 50
            score += winBonus
        } else if lowestVisibleRow >= Self.deadRow {
            status = .lost
        } else if shotsLeft == 0 {
            status = .lost
        } else {
            current = next
            next = .yarn(randomColor())
            // Tahtada artık olmayan renk elde kalmasın
            let colors = colorsOnBoard
            if case .yarn(let color) = current, !colors.isEmpty, !colors.contains(color) {
                current = .yarn(randomColor())
            }
            if case .yarn(let color) = next, !colors.isEmpty, !colors.contains(color) {
                next = .yarn(randomColor())
            }
            if earnedBomb { current = .bomb }
        }

        return YarnShotResult(
            shot: shot, trace: path, landing: landing, landedID: id, popped: popped, dropped: dropped,
            rescued: freed, points: points + winBonus, ceilingDropped: ceilingDropped, earnedBomb: earnedBomb && status == .playing,
            status: status
        )
    }

    /// Ödüllü ek atış (atış bitince).
    public mutating func addShots(_ count: Int) {
        guard status == .lost, lowestVisibleRow < Self.deadRow else { return }
        shotsLeft += count
        status = .playing
        current = .yarn(randomColor())
    }

    /// 1–3 yıldız: kalan atış oranına göre.
    public var stars: Int {
        guard status == .won else { return 0 }
        let left = Double(shotsLeft) / Double(max(shotsTotal, 1))
        return left >= 0.35 ? 3 : (left >= 0.15 ? 2 : 1)
    }

    // MARK: - Yardımcılar

    static func rainbowColor(hit: YarnPopperCell?, around: [YarnPopperCell]) -> Int? {
        if case .yarn(let color)? = hit?.kind { return color }
        var counts: [Int: Int] = [:]
        for cell in around {
            if case .yarn(let color) = cell.kind { counts[color, default: 0] += 1 }
        }
        return counts.max { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }?.key
    }

    func sameColorGroup(from start: YarnSlot, color: Int) -> [YarnSlot] {
        var seen: Set<YarnSlot> = [start]
        var queue = [start]
        var head = 0
        while head < queue.count {
            let slot = queue[head]
            head += 1
            for neighbor in Self.neighbors(of: slot) where !seen.contains(neighbor) {
                if case .yarn(let value)? = self[neighbor]?.kind, value == color {
                    seen.insert(neighbor)
                    queue.append(neighbor)
                }
            }
        }
        return queue
    }

    /// Tavana bağlı olmayan her şey düşer (düşen yavrular kurtulur). Yavrular tavana bağlı
    /// kalsa da çevresinde yumak ya da taş kalmayınca ipten kurtulur.
    mutating func removeDetached() -> (dropped: [YarnRemoved], rescued: [YarnRemoved]) {
        var anchored = Set<YarnSlot>()
        var queue: [YarnSlot] = (0..<Self.columns).map { YarnSlot(0, $0) }.filter { self[$0] != nil }
        anchored.formUnion(queue)
        var head = 0
        while head < queue.count {
            let slot = queue[head]
            head += 1
            for neighbor in Self.neighbors(of: slot) where !anchored.contains(neighbor) && self[neighbor] != nil {
                anchored.insert(neighbor)
                queue.append(neighbor)
            }
        }
        var dropped: [YarnRemoved] = []
        var freed: [YarnRemoved] = []
        for slot in occupiedSlots where !anchored.contains(slot) {
            guard let cell = self[slot] else { continue }
            if cell.kind == .kitten {
                freed.append(YarnRemoved(slot: slot, cell: cell))
            } else {
                dropped.append(YarnRemoved(slot: slot, cell: cell))
            }
        }
        for item in dropped + freed { cells[Self.index(item.slot)] = nil }
        for slot in occupiedSlots {
            guard let cell = self[slot], cell.kind == .kitten else { continue }
            let tangled = Self.neighbors(of: slot).contains { neighbor in
                guard let other = self[neighbor] else { return false }
                return other.kind != .kitten
            }
            if !tangled {
                freed.append(YarnRemoved(slot: slot, cell: cell))
                cells[Self.index(slot)] = nil
            }
        }
        return (dropped, freed)
    }

    /// Yavrunun çevresindeki yumak ve taş sayısı (kurtarmak için temizlenecekler).
    public func tangles(of slot: YarnSlot) -> Int {
        Self.neighbors(of: slot).filter { neighbor in
            guard let other = self[neighbor] else { return false }
            return other.kind != .kitten
        }.count
    }

    private mutating func randomColor() -> Int {
        let colors = colorsOnBoard
        guard !colors.isEmpty else { return 0 }
        return colors[Int(random.next() % UInt64(colors.count))]
    }
}

public struct YarnPoint: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: YarnPoint) -> Double {
        ((x - other.x) * (x - other.x) + (y - other.y) * (y - other.y)).squareRoot()
    }
}

public struct YarnSlot: Codable, Sendable, Hashable, Comparable {
    public let row: Int
    public let column: Int

    public init(_ row: Int, _ column: Int) {
        self.row = row
        self.column = column
    }

    public static func < (lhs: YarnSlot, rhs: YarnSlot) -> Bool {
        (lhs.row, lhs.column) < (rhs.row, rhs.column)
    }
}

public struct YarnPopperCell: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: Codable, Sendable, Equatable {
        case yarn(Int)
        /// Patlamaz; yalnızca tutunduğu yer düşerse düşer.
        case stone
        /// Yumaklara dolanmış yavru (kurtarılacak).
        case kitten
        /// Yalnızca sonuçta: patlayan bomba.
        case bomb
    }

    public let id: Int
    public let kind: Kind

    public init(id: Int, kind: Kind) {
        self.id = id
        self.kind = kind
    }
}

public enum YarnShotKind: Codable, Sendable, Equatable {
    case yarn(Int)
    case bomb
    case rainbow
}

public enum YarnPopperStatus: String, Codable, Sendable {
    case playing, won, lost
}

public struct YarnTrace: Sendable, Equatable {
    /// Atıcı, sekme noktaları ve oturulan yuvanın merkezi.
    public let points: [YarnPoint]
    public let landing: YarnSlot?
    /// Değilen yumak (tavana oturduysa yok).
    public let hit: YarnSlot?
}

public struct YarnRemoved: Sendable, Equatable {
    public let slot: YarnSlot
    public let cell: YarnPopperCell
}

public struct YarnShotResult: Sendable, Equatable {
    public let shot: YarnShotKind
    public let trace: YarnTrace
    public let landing: YarnSlot
    public let landedID: Int
    public let popped: [YarnRemoved]
    public let dropped: [YarnRemoved]
    public let rescued: [YarnRemoved]
    public let points: Int
    public let ceilingDropped: Bool
    public let earnedBomb: Bool
    public let status: YarnPopperStatus

    public var clearedCount: Int { popped.filter { $0.cell.kind != .bomb }.count + dropped.count }
}
