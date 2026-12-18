import NonogramKit
import SwiftUI

/// Renkler: kediler turuncu, fareler gri-mavi, sahipsizler bej.
enum PawColors {
    static let cats = Color(hex: "#FF8A3D")
    static let catsDeep = Color(hex: "#D9631C")
    static let mice = Color(hex: "#8C8AA6")
    static let miceDeep = Color(hex: "#5F5C7A")
    static let neutral = Color(hex: "#E8DCC6")
    static let neutralDeep = Color(hex: "#B8A98E")

    static func fill(_ owner: PawOwner) -> Color {
        switch owner {
        case .cats: cats
        case .mice: mice
        case .neutral: neutral
        }
    }

    static func deep(_ owner: PawOwner) -> Color {
        switch owner {
        case .cats: catsDeep
        case .mice: miceDeep
        case .neutral: neutralDeep
        }
    }
}

/// Oyun alanı: yollar (akan yün çizgileri), evler, efektler, sürükleme ve kesme izi.
/// Kendi evinden başka bir eve sürüklemek yol açar; boş yerden bir yolun üstünden kaydırmak keser.
///
/// Başarım: bütün harita tek bir Canvas'ta, Metal ile (`drawingGroup`) her karede çizilir.
/// Canvas motorun güncel durumunu (`viewModel.live`) doğrudan okur; SwiftUI görünüm ağacı
/// karede bir kez yeniden kurulmaz, ev başına zamanlayıcı ya da gölge yoktur. Pati ve kıvılcım
/// simgeleri Canvas sembolü olarak bir kez hazırlanıp resim gibi basılır.
struct PawColonyBoardView: View {
    let viewModel: PawColonyGameViewModel
    /// Öğreticide elin gösterdiği hareket.
    var guide: PawGuide?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            // Gözlenen, seyrek güncellenen kopya: yalnızca erişilebilirlik ve öğretici için
            let game = viewModel.game
            ZStack {
                TimelineView(.animation(minimumInterval: 1 / 60, paused: viewModel.isPaused || game.status != .playing)) { timeline in
                    let now = timeline.date
                    Canvas { context, canvasSize in
                        PawBoardRenderer(viewModel: viewModel, size: canvasSize, now: now).draw(in: &context)
                    } symbols: {
                        ForEach(PawBoardRenderer.pawSizes, id: \.self) { points in
                            Image(systemName: "pawprint.fill")
                                .font(.system(size: CGFloat(points), weight: .bold))
                                .foregroundStyle(.white)
                                .tag(points)
                        }
                        Image(systemName: "burst.fill")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(Color(hex: "#E5484D"))
                            .tag(PawBoardRenderer.sparkTag)
                        Image(systemName: "pawprint.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(PawColors.cats)
                            .tag(PawBoardRenderer.catBurstTag)
                        Image(systemName: "star.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(PawColors.mice)
                            .tag(PawBoardRenderer.miceBurstTag)
                        Image(systemName: "scissors")
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundStyle(.white)
                            .tag(PawBoardRenderer.scissorsTag)
                    }
                }
                .drawingGroup()
                .allowsHitTesting(false)
                // Erişilebilirlik: evler görünmez öğeler (saniyede 4 kez güncellenir)
                ForEach(game.nodes) { node in
                    Color.clear
                        .frame(width: 60, height: 60)
                        .position(point(node.position, size))
                        .accessibilityElement()
                        .accessibilityLabel(label(for: node))
                        .accessibilityIdentifier("paw.house.\(node.id)")
                        .allowsHitTesting(false)
                }
                // Sürüklerken hedef evin üstünde: alabilir mi?
                if let hover = viewModel.hover, let node = game.node(hover.target) {
                    PawOutlookBadge(outlook: hover.outlook, cost: hover.cost)
                        .position(x: point(node.position, size).x, y: point(node.position, size).y - 58)
                        .allowsHitTesting(false)
                }
                switch guide {
                case .drag(let from, let to):
                    if let a = game.node(from), let b = game.node(to) {
                        PawGuideHand(from: point(a.position, size), to: point(b.position, size))
                            .id("drag-\(from)-\(to)")
                    }
                case .cut(let linkID):
                    // El, yolun ortasından dik geçer
                    if let link = game.links.first(where: { $0.id == linkID }), let a = game.node(link.from), let b = game.node(link.to) {
                        let start = point(a.position, size), end = point(b.position, size)
                        let mid = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
                        let length = max(hypot(end.x - start.x, end.y - start.y), 1)
                        let normal = CGPoint(x: -(end.y - start.y) / length * 46, y: (end.x - start.x) / length * 46)
                        PawGuideHand(from: CGPoint(x: mid.x - normal.x, y: mid.y - normal.y),
                                     to: CGPoint(x: mid.x + normal.x, y: mid.y + normal.y))
                            .id("cut-\(linkID)")
                    }
                case nil:
                    EmptyView()
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let p = normalized(value.location, size)
                        if value.translation == .zero {
                            viewModel.dragBegan(at: p)
                        } else {
                            if viewModel.dragFrom == nil && viewModel.cutTrail.isEmpty { viewModel.dragBegan(at: normalized(value.startLocation, size)) }
                            viewModel.dragMoved(to: p)
                        }
                    }
                    .onEnded { value in viewModel.dragEnded(at: normalized(value.location, size)) }
            )
        }
    }

    private func label(for node: PawNode) -> Text {
        switch node.owner {
        case .cats: Text("Cat house: \(Int(node.count)) cats")
        case .mice: Text("Mouse house: \(Int(node.count)) mice")
        case .neutral: Text("Empty house: \(Int(node.count))")
        }
    }

    private func point(_ p: PawPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: p.x * size.width, y: p.y * size.height)
    }

    private func normalized(_ p: CGPoint, _ size: CGSize) -> PawPoint {
        PawPoint(x: Double(p.x / max(size.width, 1)), y: Double(p.y / max(size.height, 1)))
    }
}

/// Haritanın bir karesini çizer: yollar, evler (PawHouseView ile aynı ölçüler), efektler.
@MainActor
struct PawBoardRenderer {
    static let pawSizes = [8, 9, 10]
    static let sparkTag = 100
    static let catBurstTag = 101
    static let miceBurstTag = 102
    static let scissorsTag = 103

    let viewModel: PawColonyGameViewModel
    let size: CGSize
    let now: Date

    private var phase: Double { now.timeIntervalSinceReferenceDate }

    func draw(in context: inout GraphicsContext) {
        let game = viewModel.live
        var positions: [Int: CGPoint] = [:]
        for node in game.nodes { positions[node.id] = point(node.position) }
        drawLinks(&context, game: game, positions: positions)
        drawDrag(&context, positions: positions)
        let alert = Set(game.micePlans.map(\.from))
        // Saldırı altındaki evler: bağlı karşıt yol (tek geçişte)
        var attacked = Set<Int>()
        var linkCounts: [Int: Int] = [:]
        let owners = Dictionary(uniqueKeysWithValues: game.nodes.map { ($0.id, $0.owner) })
        for link in game.links where link.state != .retracting {
            linkCounts[link.from, default: 0] += 1
            if link.state == .connected, let owner = owners[link.to], owner != link.owner { attacked.insert(link.to) }
        }
        var texts: [String: GraphicsContext.ResolvedText] = [:]
        for node in game.nodes {
            guard let center = positions[node.id] else { continue }
            drawHouse(&context, node: node, center: center, links: linkCounts[node.id] ?? 0,
                      selected: viewModel.dragFrom == node.id, attacked: attacked.contains(node.id),
                      alert: alert.contains(node.id), texts: &texts)
        }
        drawEffects(&context, positions: positions)
    }

    private func point(_ p: PawPoint) -> CGPoint {
        CGPoint(x: p.x * size.width, y: p.y * size.height)
    }

    // MARK: Yollar

    private func drawLinks(_ context: inout GraphicsContext, game: PawColonyGame, positions: [Int: CGPoint]) {
        // Akış ve itişme bilgisi tek geçişte (yol başına tarama yok)
        var connectedCount: [Int: Int] = [:]
        var pairs = Set<String>()
        for link in game.links where link.state != .retracting {
            if link.state == .connected { connectedCount[link.from, default: 0] += 1 }
            pairs.insert("\(link.from)>\(link.to)>\(link.owner.rawValue)")
        }
        let nodes = Dictionary(uniqueKeysWithValues: game.nodes.map { ($0.id, $0) })
        var paws: [Int: GraphicsContext.ResolvedSymbol] = [:]
        for points in Self.pawSizes { paws[points] = context.resolveSymbol(id: points) }
        let spark = context.resolveSymbol(id: Self.sparkTag)
        for link in game.links {
            guard let start = positions[link.from], let end = positions[link.to] else { continue }
            let t = link.length > 0 ? link.reach / link.length : 0
            let tip = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            var path = Path()
            path.move(to: start)
            path.addLine(to: tip)
            let color = PawColors.fill(link.owner)
            var flow = 0.0
            if link.state == .connected, let source = nodes[link.from], source.owner == link.owner {
                let factor = link.owner == .mice ? 0.5 + 0.55 * game.miceLevel : 1
                flow = source.pump * factor / Double(max(connectedCount[link.from] ?? 1, 1))
            }
            let width = 6 + CGFloat(flow) * 1.5
            context.stroke(path, with: .color(PawColors.deep(link.owner).opacity(0.6)), style: StrokeStyle(lineWidth: width + 3, lineCap: .round))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            if link.state == .connected, let paw = paws[min(10, max(8, Int((8 + flow).rounded())))] {
                // Yolda yürüyen patiler: kaynaktan uca doğru
                let distance = hypot(tip.x - start.x, tip.y - start.y)
                let gap: CGFloat = 22
                let shift = CGFloat(phase * (18 + flow * 22)).truncatingRemainder(dividingBy: gap)
                var travelled = shift
                while travelled < distance - 4 {
                    let f = travelled / max(distance, 1)
                    context.draw(paw, at: CGPoint(x: start.x + (tip.x - start.x) * f, y: start.y + (tip.y - start.y) * f))
                    travelled += gap
                }
            }
            let clashing = link.state != .retracting && link.owner == .cats
                && (pairs.contains("\(link.to)>\(link.from)>\(PawOwner.mice.rawValue)") || pairs.contains("\(link.to)>\(link.from)>\(PawOwner.neutral.rawValue)"))
            if clashing {
                // Buluşma noktası: iki yolun itiştiği yerde atan çarpışma işareti
                let pulse = 1 + 0.25 * CGFloat(sin(phase * 10))
                let r = 11 * pulse
                context.fill(Path(ellipseIn: CGRect(x: tip.x - r - 3, y: tip.y - r - 3, width: (r + 3) * 2, height: (r + 3) * 2)),
                             with: .color(.white.opacity(0.85)))
                context.fill(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2)),
                             with: .color(Color(hex: "#FFC93C")))
                if let spark { context.draw(spark, at: tip) }
            } else {
                // Yolun ucu: küçük yumak
                context.fill(Path(ellipseIn: CGRect(x: tip.x - 6, y: tip.y - 6, width: 12, height: 12)), with: .color(color))
            }
        }
    }

    private func drawDrag(_ context: inout GraphicsContext, positions: [Int: CGPoint]) {
        if let from = viewModel.dragFrom, let start = positions[from], let finger = viewModel.dragPoint {
            var path = Path()
            path.move(to: start)
            path.addLine(to: point(finger))
            // Açılamayacak yol kırmızı
            let blocked = viewModel.hover?.outlook == .cannot
            context.stroke(path, with: .color((blocked ? Color(hex: "#E5484D") : PawColors.cats).opacity(0.8)),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [8, 8]))
        }
        let trail = viewModel.cutTrail
        if trail.count > 1 {
            var path = Path()
            path.addLines(trail.map(point))
            context.stroke(path, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Evler

    private func drawHouse(_ context: inout GraphicsContext, node: PawNode, center: CGPoint, links: Int,
                           selected: Bool, attacked: Bool, alert: Bool, texts: inout [String: GraphicsContext.ResolvedText]) {
        let s: CGFloat = node.count >= 40 ? 70 : (node.count >= 15 ? 60 : 52)
        var ctx = context
        // Titreme (fareler yol açmak üzere) ve seçilince büyüme, evin merkezi çevresinde
        let wiggle = alert ? sin(phase * 28) * 5 : 0
        let scale: CGFloat = selected ? 1.08 : 1
        ctx.translateBy(x: center.x, y: center.y)
        if wiggle != 0 { ctx.rotate(by: .degrees(wiggle)) }
        if scale != 1 { ctx.scaleBy(x: scale, y: scale) }
        // Yerel koordinatlar: evin kutusunun sol üstü (-s/2, -s/2)
        let top = -s / 2
        let fill = PawColors.fill(node.owner)
        let deep = PawColors.deep(node.owner)
        // Doluluk halkası
        let flash = attacked && Int(phase * 4.5) % 2 == 0
        let ringRadius = s * 0.66
        let ringCenter = CGPoint(x: 0, y: top + s * 0.54)
        let fraction = min(max(node.count / node.capacity, 0), 1)
        if fraction > 0 {
            var ring = Path()
            ring.addArc(center: ringCenter, radius: ringRadius - 2, startAngle: .degrees(-90),
                        endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
            ctx.stroke(ring, with: .color(flash ? Color(hex: "#E5484D") : deep.opacity(0.75)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        if selected {
            ctx.fill(Path(ellipseIn: CGRect(x: -s * 0.72, y: top + s * 0.54 - s * 0.72, width: s * 1.44, height: s * 1.44)),
                     with: .color(Gold.bright.opacity(0.35)))
        }
        // Gövde (altında hafif gölge)
        let body = CGRect(x: -s / 2, y: top + s * 0.3, width: s, height: s * 0.72)
        let bodyPath = Path(roundedRect: body, cornerRadius: s * 0.18, style: .continuous)
        ctx.fill(Path(roundedRect: body.offsetBy(dx: 0, dy: 2.5), cornerRadius: s * 0.18, style: .continuous), with: .color(.black.opacity(0.14)))
        ctx.fill(bodyPath, with: .color(fill))
        ctx.stroke(Path(roundedRect: body.insetBy(dx: 1.25, dy: 1.25), cornerRadius: s * 0.17, style: .continuous), with: .color(deep), lineWidth: 2.5)
        // Çatı
        var roof = Path()
        roof.move(to: CGPoint(x: -s * 0.54, y: top + s * 0.4))
        roof.addLine(to: CGPoint(x: 0, y: top))
        roof.addLine(to: CGPoint(x: s * 0.54, y: top + s * 0.4))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(deep))
        switch node.owner {
        case .cats:
            for side in [-1.0, 1.0] {
                let cx = CGFloat(side) * s * 0.3
                var ear = Path()
                ear.move(to: CGPoint(x: cx - s * 0.11, y: top + s * 0.12))
                ear.addLine(to: CGPoint(x: cx, y: top - s * 0.12))
                ear.addLine(to: CGPoint(x: cx + s * 0.11, y: top + s * 0.12))
                ear.closeSubpath()
                ctx.fill(ear, with: .color(deep))
            }
        case .mice:
            for side in [-1.0, 1.0] {
                let cx = CGFloat(side) * s * 0.3, cy = top + s * 0.02
                ctx.fill(Path(ellipseIn: CGRect(x: cx - s * 0.13, y: cy - s * 0.13, width: s * 0.26, height: s * 0.26)), with: .color(deep))
                ctx.fill(Path(ellipseIn: CGRect(x: cx - s * 0.06, y: cy - s * 0.06, width: s * 0.12, height: s * 0.12)), with: .color(Color(hex: "#F5B8C8")))
            }
        case .neutral:
            break
        }
        // Sayı (ev başına önbellekli yazı)
        let count = Int(node.count)
        let key = "\(count)|\(Int(s))|\(node.owner.rawValue)"
        let text: GraphicsContext.ResolvedText
        if let cached = texts[key] {
            text = cached
        } else {
            text = ctx.resolve(Text(verbatim: "\(count)")
                .font(.system(size: s * 0.32, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(node.owner == .neutral ? PawColors.neutralDeep : .white))
            texts[key] = text
        }
        ctx.draw(text, at: CGPoint(x: 0, y: top + s * 0.66))
        // Açık yol hakları (noktalar)
        if node.owner != .neutral {
            let dot: CGFloat = 7, gap: CGFloat = 3
            let total = CGFloat(node.maxLinks) * dot + CGFloat(node.maxLinks - 1) * gap
            var x = -total / 2
            let y = top + s + 2
            for index in 0..<node.maxLinks {
                let rect = CGRect(x: x, y: y, width: dot, height: dot)
                ctx.fill(Path(ellipseIn: rect), with: .color(index < links ? deep : Color.white.opacity(0.8)))
                ctx.stroke(Path(ellipseIn: rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(deep), lineWidth: 1)
                x += dot + gap
            }
        }
    }

    // MARK: Efektler

    private func drawEffects(_ context: inout GraphicsContext, positions: [Int: CGPoint]) {
        // Ev el değiştirince genişleyen halka ve dağılan patiler / yıldızlar
        for burst in viewModel.bursts {
            guard let center = positions[burst.node] else { continue }
            let p = min(max(now.timeIntervalSince(burst.start) / 0.8, 0), 1)
            let e = 1 - (1 - p) * (1 - p)
            let r = (20 + 45 * e)
            var ctx = context
            ctx.opacity = 1 - e
            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                       with: .color(PawColors.fill(burst.owner)), lineWidth: 6)
            if let symbol = ctx.resolveSymbol(id: burst.owner == .cats ? Self.catBurstTag : Self.miceBurstTag) {
                let distance = 10 + 50 * e
                for index in 0..<6 {
                    let angle = Double(index) * .pi / 3 - .pi / 2
                    ctx.draw(symbol, at: CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance))
                }
            }
        }
        // Uçan "+3" / "−2"
        for item in viewModel.floats {
            guard let center = positions[item.node] else { continue }
            let p = min(max(now.timeIntervalSince(item.start) / 1.1, 0), 1)
            let e = 1 - (1 - p) * (1 - p)
            var ctx = context
            ctx.opacity = 1 - e
            let text = ctx.resolve(Text(verbatim: item.amount > 0 ? "+\(item.amount)" : "\(item.amount)")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(item.amount > 0 ? Color(hex: "#3FA34D") : Color(hex: "#E5484D")))
            let at = CGPoint(x: center.x + 26, y: center.y - 24 - 28 * e)
            var halo = ctx
            halo.opacity = (1 - e) * 0.9
            halo.draw(ctx.resolve(Text(verbatim: item.amount > 0 ? "+\(item.amount)" : "\(item.amount)")
                .font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundColor(.white)),
                      at: CGPoint(x: at.x + 1, y: at.y + 1))
            ctx.draw(text, at: at)
        }
        // Kesilen noktada makas
        if let scissors = context.resolveSymbol(id: Self.scissorsTag) {
            for cut in viewModel.cuts {
                let p = min(max(now.timeIntervalSince(cut.start) / 0.6, 0), 1)
                var ctx = context
                ctx.opacity = 1 - p
                let center = point(cut.point)
                ctx.translateBy(x: center.x, y: center.y)
                let scale = 0.8 + 0.7 * p
                ctx.scaleBy(x: scale, y: scale)
                ctx.draw(scissors, at: .zero)
            }
        }
    }
}

/// Kodla çizilmiş ev: kedi evi turuncu ve çatısında kedi kulakları, fare evi gri ve yuvarlak
/// fare kulakları, sahipsiz ev bej. Ortada sayı, altında açık yol hakları (noktalar).
///
/// Başarım: ev yalnızca gösterdiği tam sayı, sahibi ya da durumu değişince yeniden çizilir
/// (`Equatable`); titreme ve kırmızı yanıp sönme yalnızca gerektiğinde zamanlayıcıyla çalışır.
struct PawHouseView: View, Equatable {
    let node: PawNode
    let links: Int
    var isSelected = false
    /// Düşman akışı altında: çerçeve kırmızı yanıp söner.
    var isUnderAttack = false
    /// Fareler bu evden yol açmak üzere: ev titrer.
    var isAlert = false

    nonisolated static func == (a: PawHouseView, b: PawHouseView) -> Bool {
        a.node.id == b.node.id && a.node.owner == b.node.owner && Int(a.node.count) == Int(b.node.count)
            && a.links == b.links && a.isSelected == b.isSelected && a.isUnderAttack == b.isUnderAttack && a.isAlert == b.isAlert
    }

    var body: some View {
        if isUnderAttack || isAlert {
            // Yalnızca gerektiğinde: saniyede 30 kare yanıp sönme / titreme
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                house(flash: isUnderAttack && Int(t * 4.5) % 2 == 0, wiggle: isAlert ? sin(t * 28) * 5 : 0)
            }
        } else {
            house(flash: false, wiggle: 0)
        }
    }

    private func house(flash: Bool, wiggle: Double) -> some View {
        let size: CGFloat = node.count >= 40 ? 70 : (node.count >= 15 ? 60 : 52)
        return VStack(spacing: 2) {
            ZStack(alignment: .top) {
                // Doluluk halkası: evin gücü (100 üzerinden)
                Circle()
                    .trim(from: 0, to: min(node.count / node.capacity, 1))
                    .stroke(flash ? Color(hex: "#E5484D") : PawColors.deep(node.owner).opacity(0.75),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: size * 1.32, height: size * 1.32)
                    .offset(y: -size * 0.12)
                // Gövde
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .fill(PawColors.fill(node.owner))
                    .overlay(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous).strokeBorder(PawColors.deep(node.owner), lineWidth: 2.5))
                    .frame(width: size, height: size * 0.72)
                    .offset(y: size * 0.3)
                // Çatı ve kulaklar
                roof(size)
                Text(verbatim: "\(Int(node.count))")
                    .font(.system(size: size * 0.32, weight: .heavy, design: .rounded))
                    .foregroundStyle(node.owner == .neutral ? PawColors.neutralDeep : .white)
                    .shadow(color: .black.opacity(node.owner == .neutral ? 0 : 0.3), radius: 1, y: 1)
                    .monospacedDigit()
                    .offset(y: size * 0.46)
            }
            .frame(width: size, height: size)
            .shadow(color: isSelected ? Gold.bright : .black.opacity(0.2), radius: isSelected ? 10 : 3, y: 2)
            .scaleEffect(isSelected ? 1.08 : 1)
            .rotationEffect(.degrees(wiggle))
            if node.owner != .neutral {
                HStack(spacing: 3) {
                    ForEach(0..<node.maxLinks, id: \.self) { index in
                        Circle()
                            .fill(index < links ? PawColors.deep(node.owner) : Color.white.opacity(0.8))
                            .overlay(Circle().strokeBorder(PawColors.deep(node.owner), lineWidth: 1))
                            .frame(width: 7, height: 7)
                    }
                }
            }
        }
        .animation(.spring(response: 0.35), value: node.owner)
        .animation(.spring(response: 0.25), value: isSelected)
    }

    @ViewBuilder
    private func roof(_ size: CGFloat) -> some View {
        ZStack {
            HouseRoof()
                .fill(PawColors.deep(node.owner))
                .frame(width: size * 1.08, height: size * 0.4)
            switch node.owner {
            case .cats:
                HStack(spacing: size * 0.38) {
                    EarShape().fill(PawColors.deep(.cats)).frame(width: size * 0.22, height: size * 0.24)
                    EarShape().fill(PawColors.deep(.cats)).frame(width: size * 0.22, height: size * 0.24)
                }
                .offset(y: -size * 0.2)
            case .mice:
                HStack(spacing: size * 0.34) {
                    Circle().fill(PawColors.deep(.mice)).frame(width: size * 0.26)
                    Circle().fill(PawColors.deep(.mice)).frame(width: size * 0.26)
                }
                .overlay(HStack(spacing: size * 0.48) {
                    Circle().fill(Color(hex: "#F5B8C8")).frame(width: size * 0.12)
                    Circle().fill(Color(hex: "#F5B8C8")).frame(width: size * 0.12)
                })
                .offset(y: -size * 0.18)
            case .neutral:
                EmptyView()
            }
        }
    }
}

private struct HouseRoof: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct EarShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// İlk bölümde: el kedi evinden hedef eve sürükler.
struct PawGuideHand: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let from: CGPoint
    let to: CGPoint
    @State private var progress: CGFloat = 0

    var body: some View {
        PawPointer(bobs: false)
            .position(x: from.x + (to.x - from.x) * progress + 14, y: from.y + (to.y - from.y) * progress + 24)
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.4).delay(0.3).repeatForever(autoreverses: false)) { progress = 1 }
            }
    }
}

/// Ana sayfa kartının çizimi: kedi evinden fare evine uzanan yün yolu.
struct PawColonyCardArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flow = false

    var body: some View {
        HStack(spacing: 0) {
            PawHouseView(node: PawNode(id: 1, position: PawPoint(x: 0, y: 0), owner: .cats, count: 24), links: 1)
                .scaleEffect(0.7)
            Capsule()
                .fill(PawColors.cats)
                .frame(width: 44, height: 6)
                .overlay(
                    Capsule().stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [2, 8], dashPhase: flow ? -20 : 0))
                )
            PawHouseView(node: PawNode(id: 2, position: PawPoint(x: 0, y: 0), owner: .mice, count: 9), links: 0)
                .scaleEffect(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) { flow = true }
        }
        .accessibilityHidden(true)
    }
}

/// Sürüklenen yolun hedefi için kısa tahmin.
struct PawOutlookBadge: View {
    let outlook: PawColonyGame.LinkOutlook
    /// Yolun kedi maliyeti.
    var cost: Int?

    var body: some View {
        let (symbol, text, color): (String, LocalizedStringResource, Color) = switch outlook {
        case .easily: ("checkmark.circle.fill", "Easy win", Color(hex: "#3FA34D"))
        case .slowly: ("hourglass", "Takes time", Color(hex: "#E39B2D"))
        case .cannot: ("xmark.circle.fill", "Not enough cats", Color(hex: "#E5484D"))
        case .reinforce: ("heart.fill", "Send help", Color(hex: "#3D9BE9"))
        }
        Label {
            HStack(spacing: 4) {
                Text(text)
                if let cost, outlook != .cannot {
                    Text(verbatim: "−\(cost)")
                    Image(systemName: "cat.fill")
                }
            }
        } icon: {
            Image(systemName: symbol)
        }
            .font(.caption.weight(.heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(color))
            .shadow(color: .black.opacity(0.2), radius: 3, y: 2)
            .fixedSize()
    }
}

/// Öğreticide elin gösterdiği hareket.
enum PawGuide: Equatable {
    /// Bir evden diğerine sürükle.
    case drag(from: Int, to: Int)
    /// Yolun üstünden kaydırıp kes.
    case cut(link: Int)
}
