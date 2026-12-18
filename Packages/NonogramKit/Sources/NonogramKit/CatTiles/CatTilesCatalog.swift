import Foundation

/// Kedi Taşları bölgeleri.
public struct CatTilesRegion: Sendable, Identifiable, Equatable {
    public let index: Int
    public var id: Int { index }
    public let key: String

    public static let all: [CatTilesRegion] = ["parlor", "greenhouse", "museum", "palace"].enumerated().map {
        CatTilesRegion(index: $0.offset, key: $0.element)
    }
}

public struct CatTilesLevel: Hashable, Sendable {
    public let number: Int
    /// En alt katın sütun ve satır sayısı (taş cinsinden).
    public let columns: Int
    public let rows: Int
    public let layers: Int
    /// Farklı kedi sayısı.
    public let kinds: Int
    /// Yaklaşık taş sayısı (3'ün katına indirilir).
    public let targetTiles: Int
    /// Çözüm sırasında aynı anda karışık gelen taş sayısı (3, 6, 9 ya da 12): büyüdükçe tepsi
    /// daha dikkatli yönetilmeli.
    public let block: Int
    /// Kedi portrelerinin hangi türden başladığı (her bölümde farklı kediler).
    public let paletteOffset: Int

    public var region: Int { (number - 1) / CatTilesCatalog.levelsPerRegion }
}

/// 4 bölge × 30 bölüm. Üretim tohumludur ve her bölüm çözülebilir: önce taşların yerleri
/// dizilir, rastgele bir "açık taşı al" sırası çıkarılır, kediler bu sıraya göre bloklar hâlinde
/// dağıtılır (her blok kendi içinde üçlüleri tamamlar ve tepsiyi taşırmaz).
public enum CatTilesCatalog {
    public static let levelsPerRegion = 30
    public static let levelCount = 120
    /// Uygulamadaki kedi portresi sayısı.
    public static let paletteSize = 26

    public static func level(_ number: Int) -> CatTilesLevel {
        let number = min(max(number, 1), levelCount)
        let t = Double(number - 1) / Double(levelCount - 1)
        let local = (number - 1) % levelsPerRegion
        let breather = (local + 1) % 5 == 0
        let offset = (number * 7) % paletteSize
        switch number {
        case 1:
            return CatTilesLevel(number: 1, columns: 3, rows: 3, layers: 1, kinds: 3, targetTiles: 9, block: 3, paletteOffset: offset)
        case 2:
            return CatTilesLevel(number: 2, columns: 4, rows: 3, layers: 2, kinds: 4, targetTiles: 18, block: 3, paletteOffset: offset)
        case 3:
            return CatTilesLevel(number: 3, columns: 4, rows: 4, layers: 2, kinds: 5, targetTiles: 24, block: 6, paletteOffset: offset)
        default:
            let columns = min(7, 5 + (number > 15 ? 1 : 0) + (number > 50 ? 1 : 0))
            let rows = min(8, 5 + Int(t * 3.6))
            var layers = min(5, 2 + Int(t * 3.6) + (local >= 20 ? 1 : 0))
            if breather { layers = max(2, layers - 1) }
            let kinds = min(14, 5 + Int(t * 9.5))
            let block = number < 10 ? 6 : (t < 0.3 ? 9 : 12)
            let target = min(150, 30 + Int(t * 105) + local / 3 * 2) - (breather ? 12 : 0)
            return CatTilesLevel(number: number, columns: columns, rows: rows, layers: layers, kinds: kinds,
                                 targetTiles: target, block: breather ? min(block, 9) : block, paletteOffset: offset)
        }
    }

    public static func game(for level: CatTilesLevel) -> CatTilesGame {
        var random = CrushRandom(seed: UInt64(level.number) &* 0x9E37_79B9_7F4A_7C15 &+ 0x7713)
        var positions = layout(level, random: &random)
        // Taş sayısı 3'ün katı olmalı: en üst katlardan eksiltilir
        positions.sort { ($0.layer, $0.y, $0.x) < ($1.layer, $1.y, $1.x) }
        while positions.count % 3 != 0 || positions.count > max(level.targetTiles, 9) {
            positions.removeLast()
        }
        let tiles = assignKinds(positions, level: level, random: &random)
        return CatTilesGame(levelNumber: level.number, tiles: tiles, seed: UInt64(level.number))
    }

    struct Position: Hashable {
        let layer: Int
        let x: Int
        let y: Int
    }

    /// Katlar: alt kat tam ızgara; her üst kat yarım taş kayık ya da hizalı, biraz daha küçük ve
    /// soldan sağa simetrik seyreltilir.
    static func layout(_ level: CatTilesLevel, random: inout CrushRandom) -> [Position] {
        var positions: [Position] = []
        let centerX = level.columns - 1 // yarım birimde simetri ekseni
        for layer in 0..<level.layers {
            let shift: (x: Int, y: Int)
            if layer == 0 {
                shift = (0, 0)
            } else {
                switch Int.random(in: 0..<3, using: &random) {
                case 0: shift = (1, 1)
                case 1: shift = (1, 0)
                default: shift = (0, 1)
                }
            }
            let columns = level.columns - shift.x - (layer >= 3 ? 1 : 0)
            let rows = level.rows - shift.y - (layer >= 2 ? 1 : 0)
            guard columns > 0, rows > 0 else { continue }
            let x0 = centerX - (columns - 1)
            let y0 = shift.y + (layer >= 2 ? 1 : 0)
            let keep = layer == 0 ? 0.92 : max(0.45, 0.85 - Double(layer) * 0.1)
            for row in 0..<rows {
                for column in 0..<(columns + 1) / 2 {
                    guard Double.random(in: 0..<1, using: &random) < keep else { continue }
                    let x = x0 + column * 2
                    let mirror = 2 * centerX - x
                    positions.append(Position(layer: layer, x: x, y: y0 + row * 2))
                    if mirror != x { positions.append(Position(layer: layer, x: mirror, y: y0 + row * 2)) }
                }
            }
        }
        return positions
    }

    /// Çözüm sırası çıkarılır, kediler sıraya göre bloklara dağıtılır. Blok içinde karışık gelir;
    /// sırayla oynandığında tepsinin 7 yeri hiç dolmamalı (denenir, gerekirse yeniden karılır).
    static func assignKinds(_ positions: [Position], level: CatTilesLevel, random: inout CrushRandom) -> [CatTile] {
        // 1) Açık taşı rastgele alarak bir sıra
        var remaining = positions
        var order: [Position] = []
        while !remaining.isEmpty {
            let free = remaining.indices.filter { index in
                let p = remaining[index]
                return !remaining.contains { $0.layer > p.layer && abs($0.x - p.x) < 2 && abs($0.y - p.y) < 2 }
            }
            let pick = free.randomElement(using: &random) ?? remaining.indices.first!
            order.append(remaining.remove(at: pick))
        }
        // 2) Bloklar: her blokta blok/3 farklı kedi, üçer taş
        var kinds = Array(repeating: 0, count: order.count)
        var kindCursor = Int.random(in: 0..<level.kinds, using: &random)
        var start = 0
        while start < order.count {
            let size = min(level.block, order.count - start)
            var blockKinds: [Int] = []
            for _ in 0..<(size / 3) {
                blockKinds += Array(repeating: kindCursor % level.kinds, count: 3)
                kindCursor += 1 + (level.kinds > 4 ? Int.random(in: 0..<2, using: &random) : 0)
            }
            var arranged = blockKinds
            for _ in 0..<50 {
                arranged.shuffle(using: &random)
                if fitsTray(arranged) { break }
                arranged = blockKinds
            }
            for (offset, kind) in arranged.enumerated() { kinds[start + offset] = kind }
            start += size
        }
        // 3) Taşlar: kimlikler yere göre sabit
        var tiles: [CatTile] = []
        for (index, position) in order.enumerated() {
            tiles.append(CatTile(id: 0, kind: kinds[index], layer: position.layer, x: position.x, y: position.y))
        }
        tiles.sort { ($0.layer, $0.y, $0.x) < ($1.layer, $1.y, $1.x) }
        return tiles.enumerated().map { CatTile(id: $0.offset + 1, kind: $0.element.kind, layer: $0.element.layer, x: $0.element.x, y: $0.element.y) }
    }

    /// Bu sırayla tepsiye konunca tepsi hiç (eşleşmeden) dolmaz mı?
    static func fitsTray(_ kinds: [Int]) -> Bool {
        var counts: [Int: Int] = [:]
        var size = 0
        for kind in kinds {
            counts[kind, default: 0] += 1
            size += 1
            if counts[kind] == 3 {
                counts[kind] = 0
                size -= 3
            } else if size >= CatTilesGame.trayCapacity {
                return false
            }
        }
        return true
    }
}
