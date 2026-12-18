import Foundation
import NonogramKit
import SwiftUI

/// Pati Kolonisi oyun durumu: zamanı ilerletir, sürükleyerek yol çizme ve kaydırarak kesme.
@MainActor
@Observable
final class PawColonyGameViewModel {
    let level: PawColonyLevel
    private let start: PawColonyGame
    /// Asıl oyun: her ekran karesinde ilerler ama gözlenmez. Harita tek bir Canvas'ta her karede
    /// doğrudan bunu (`live`) çizer; SwiftUI görünüm ağacı her karede yeniden kurulmaz.
    @ObservationIgnored private var engine: PawColonyGame
    /// Gözlenen, seyrek güncellenen kopya (saniyede 4 kez ve ev el değiştirince): ipuçları,
    /// öğretici eli, erişilebilirlik ve sonuç ekranı içindir. Çizim bunu kullanmaz.
    private(set) var game: PawColonyGame
    /// Geçen süre (tam saniye): üstteki saat yalnızca saniye değişince yenilenir.
    private(set) var elapsedSeconds = 0
    @ObservationIgnored private var publishClock = 0.0
    /// Gözlenen kopyanın güncellenme aralığı (saniye).
    private static let publishInterval = 0.25
    /// Parmakla sürüklenen yol: başlangıç evi ve parmağın yeri (0-1 koordinatlarda). Canvas okur.
    @ObservationIgnored private(set) var dragFrom: Int?
    @ObservationIgnored private(set) var dragPoint: PawPoint?
    /// Kesme izi (parmağın son noktaları).
    @ObservationIgnored private(set) var cutTrail: [PawPoint] = []
    /// Sürüklerken parmağın altındaki ev ve tahmin (yalnızca değişince yayımlanır).
    private(set) var hover: PawHover?
    var isPaused = false
    /// Evlerin üstünde uçan "+3" / "−2" yazıları (Canvas çizer).
    @ObservationIgnored private(set) var floats: [PawFloat] = []
    /// Ev kazanılınca / kaybedilince halka efekti.
    @ObservationIgnored private(set) var bursts: [PawBurst] = []
    /// Yolun kesildiği noktalarda makas izi.
    @ObservationIgnored private(set) var cuts: [PawCutMark] = []
    @ObservationIgnored private var pendingTransfers: [Int: Double] = [:]
    @ObservationIgnored private var floatClock = 0.0
    /// Oyun hızı: 1× ya da 2×.
    var speedMultiplier = 1.0
    /// Öğretici için: oyuncu kendi evine destek gönderdi mi, yol kesti mi.
    private(set) var didReinforce = false
    private(set) var didCut = false

    var onLink: (() -> Void)?
    var onCut: (() -> Void)?
    var onCapture: ((PawOwner) -> Void)?
    var onEnd: ((PawColonyGame.Status) -> Void)?

    init(level: PawColonyLevel, resuming saved: PawColonySavedGame? = nil) {
        self.level = level
        start = PawColonyCatalog.game(for: level)
        engine = saved?.game ?? start
        game = saved?.game ?? start
        elapsedSeconds = Int(game.time)
    }

    var isOver: Bool { engine.status != .playing }
    /// Her karede çizilen güncel durum.
    var live: PawColonyGame { engine }
    var hasProgress: Bool { engine.time > 1 }
    var savedState: PawColonySavedGame { PawColonySavedGame(level: level.number, game: engine) }

    /// 3 yıldız: hedef sürede; 2: bir buçuk katında; 1: daha uzun.
    var stars: Int {
        engine.time <= level.parTime ? 3 : (engine.time <= level.parTime * 1.6 ? 2 : 1)
    }

    /// Motorun durumunu ekrana yansıtır.
    private func publish() {
        publishClock = 0
        game = engine
        let seconds = Int(engine.time)
        if seconds != elapsedSeconds { elapsedSeconds = seconds }
    }

    /// Ekran karesiyle zamanı ilerletir (en fazla 0,1 sn; uygulama arka plandayken atlamaz).
    func tick(_ dt: Double) {
        guard !isPaused, engine.status == .playing else { return }
        let owners = engine.nodes.map(\.owner)
        let step = min(max(dt, 0), 0.1)
        engine.advance(step * speedMultiplier)
        let now = Date()
        var changed = false
        for (old, node) in zip(owners, engine.nodes) where old != node.owner {
            changed = true
            onCapture?(node.owner)
            bursts.append(PawBurst(node: node.id, owner: node.owner, start: now))
            pendingTransfers[node.id] = nil
        }
        // Yollardan gelen kediler birikir; belli aralıklarla "+3" / "−2" olarak uçar
        for (id, amount) in engine.takeTransfers() { pendingTransfers[id, default: 0] += amount }
        floatClock += step
        if floatClock >= 0.8 {
            for (id, amount) in pendingTransfers where abs(amount) >= 1 {
                floats.append(PawFloat(node: id, amount: Int(amount.rounded()), start: now))
                if floats.count > 24 { floats.removeFirst(floats.count - 24) }
                pendingTransfers[id] = 0
            }
            floatClock = 0
        }
        // Süresi dolan efektler (yalnızca varsa: boş dizi yazmak da ekranı yeniler)
        if floats.contains(where: { now.timeIntervalSince($0.start) > 1.2 }) { floats.removeAll { now.timeIntervalSince($0.start) > 1.2 } }
        if bursts.contains(where: { now.timeIntervalSince($0.start) > 0.9 }) { bursts.removeAll { now.timeIntervalSince($0.start) > 0.9 } }
        if cuts.contains(where: { now.timeIntervalSince($0.start) > 0.7 }) { cuts.removeAll { now.timeIntervalSince($0.start) > 0.7 } }
        publishClock += dt
        if changed || publishClock >= Self.publishInterval || engine.status != .playing { publish() }
        if engine.status != .playing { onEnd?(engine.status) }
    }

    /// Sürüklerken parmağın altındaki evi almanın tahmini ve yolun kedi maliyeti.
    private func computeHover() -> PawHover? {
        guard let from = dragFrom, let point = dragPoint, let target = node(at: point), target.id != from else { return nil }
        return PawHover(target: target.id, outlook: engine.outlook(from: from, to: target.id),
                        cost: Int(engine.linkCost(from: from, to: target.id).rounded(.up)))
    }

    private func updateHover() {
        let next = computeHover()
        if next != hover { hover = next }
    }

    /// Parmağın altındaki ev (yarıçap içinde).
    func node(at point: PawPoint, radius: Double = 0.09) -> PawNode? {
        engine.nodes.min { $0.position.distance(to: point) < $1.position.distance(to: point) }
            .flatMap { $0.position.distance(to: point) <= radius ? $0 : nil }
    }

    func dragBegan(at point: PawPoint) {
        guard engine.status == .playing else { return }
        if let node = node(at: point), node.owner == .cats {
            dragFrom = node.id
            dragPoint = point
            updateHover()
        } else {
            dragFrom = nil
            cutTrail = [point]
        }
    }

    func dragMoved(to point: PawPoint) {
        if dragFrom != nil {
            dragPoint = point
            updateHover()
            return
        }
        cutTrail.append(point)
        if cutTrail.count > 12 { cutTrail.removeFirst() }
        // Parmak kendi yolumuzun üstünden geçince yol o noktadan kesilir
        if let hit = engine.linkNear(point) {
            engine.cut(linkID: hit.id, at: hit.fraction)
            publish()
            cuts.append(PawCutMark(point: point, start: Date()))
            didCut = true
            onCut?()
        }
    }

    func dragEnded(at point: PawPoint) {
        defer {
            dragFrom = nil
            dragPoint = nil
            cutTrail = []
            if hover != nil { hover = nil }
        }
        guard let from = dragFrom, let target = node(at: point), target.id != from else { return }
        if engine.link(from: from, to: target.id) {
            publish()
            if target.owner == .cats { didReinforce = true }
            onLink?()
        }
    }

    func restart() {
        engine = start
        publish()
        isPaused = false
        floats = []
        bursts = []
        cuts = []
        pendingTransfers = [:]
    }
}

/// Sürüklenen yolun hedefi: alabilir mi, kaç kediye mal olur.
struct PawHover: Equatable {
    let target: Int
    let outlook: PawColonyGame.LinkOutlook
    let cost: Int
}

struct PawFloat: Identifiable {
    let id = UUID()
    let node: Int
    let amount: Int
    let start: Date
}

struct PawCutMark: Identifiable {
    let id = UUID()
    let point: PawPoint
    let start: Date
}

struct PawBurst: Identifiable {
    let id = UUID()
    let node: Int
    let owner: PawOwner
    let start: Date
}
