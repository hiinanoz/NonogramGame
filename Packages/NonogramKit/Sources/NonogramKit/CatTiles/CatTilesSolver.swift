import Foundation

/// Kedi Taşları çözücüsü: derinlik öncelikli arama. Tepsinin durumu alınan taşlardan çıkarılabildiği
/// için (her kediden alınanların 3'e bölümünden kalanı) görülen durum yalnızca alınan taş kümesidir.
/// İpucu ve bölüm testleri için.
public enum CatTilesSolver {
    public struct Solution: Sendable {
        /// Sırayla dokunulacak taşlar.
        public let tiles: [Int]
        public let explored: Int
    }

    public static func solve(_ game: CatTilesGame, nodeLimit: Int = 60_000) -> Solution? {
        guard game.status == .playing else { return game.status == .won ? Solution(tiles: [], explored: 0) : nil }
        let items = game.board + game.stash
        let count = items.count
        guard count > 0 else { return nil }
        let kinds = (items.map(\.kind) + game.tray.map(\.kind)).max().map { $0 + 1 } ?? 1
        // Örtenler (yalnızca tahtadaki taşlar örter)
        var coveredBy = Array(repeating: [Int](), count: count)
        var covers = Array(repeating: [Int](), count: count)
        for i in 0..<game.board.count {
            for j in 0..<game.board.count where i != j && items[i].isCovered(by: items[j]) {
                coveredBy[i].append(j)
                covers[j].append(i)
            }
        }
        var blockers = coveredBy.map(\.count)
        var removed = Array(repeating: false, count: count)
        var trayCount = Array(repeating: 0, count: kinds)
        for tile in game.tray { trayCount[tile.kind] += 1 }
        var traySize = game.tray.count
        var left = count
        var seen = Set<[UInt64]>()
        var path: [Int] = []
        var explored = 0
        let words = (count + 63) / 64

        func key() -> [UInt64] {
            var bits = Array(repeating: UInt64(0), count: words)
            for i in 0..<count where removed[i] { bits[i / 64] |= 1 << UInt64(i % 64) }
            return bits
        }

        func search() -> Bool {
            if left == 0 { return traySize == 0 }
            guard explored < nodeLimit else { return false }
            guard seen.insert(key()).inserted else { return false }
            explored += 1
            // Açık taşlar, kedi başına açık sayısı
            var free: [Int] = []
            var freeOfKind = Array(repeating: 0, count: kinds)
            for i in 0..<count where !removed[i] && blockers[i] == 0 {
                free.append(i)
                freeOfKind[items[i].kind] += 1
            }
            let room = CatTilesGame.trayCapacity - traySize
            func score(_ i: Int) -> Int {
                let kind = items[i].kind
                let inTray = trayCount[kind]
                if inTray == 2 { return 10_000 }
                var value = covers[i].filter { !removed[$0] && blockers[$0] == 1 }.count * 10
                if inTray + freeOfKind[kind] >= 3 { value += 3_000 + inTray * 500 }
                if inTray == 1 { value += 1_000 }
                if inTray == 0 && room <= 2 { value -= 5_000 }
                return value
            }
            let ordered = free.sorted { (score($0), -$0) > (score($1), -$1) }
            for i in ordered {
                let kind = items[i].kind
                // Tepsi bu taşla eşleşmeden dolacaksa olmaz
                if trayCount[kind] < 2 && traySize + 1 >= CatTilesGame.trayCapacity { continue }
                removed[i] = true
                left -= 1
                for j in covers[i] { blockers[j] -= 1 }
                let cleared = trayCount[kind] == 2
                if cleared { trayCount[kind] = 0; traySize -= 2 } else { trayCount[kind] += 1; traySize += 1 }
                path.append(items[i].id)
                if search() { return true }
                path.removeLast()
                if cleared { trayCount[kind] = 2; traySize += 2 } else { trayCount[kind] -= 1; traySize -= 1 }
                for j in covers[i] { blockers[j] += 1 }
                left += 1
                removed[i] = false
            }
            return false
        }

        return search() ? Solution(tiles: path, explored: explored) : nil
    }

    /// Önerilen taş: çözüme götüren ilk hamle; bulunamazsa basit kuralla seçilen taş.
    public static func hint(_ game: CatTilesGame, nodeLimit: Int = 20_000) -> Int? {
        if let first = solve(game, nodeLimit: nodeLimit)?.tiles.first { return first }
        return game.hint?.id
    }
}
