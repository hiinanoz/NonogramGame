import NonogramKit
import SwiftUI

/// Yumak Patlat oyun ekranı: üstte bölüm, yavru sayacı ve duraklat; ortada tahta (tavan, yumaklar,
/// alt çizgi); altta atıcı, sıradaki yumak (dokununca takas), gökkuşağı yardımcısı ve kalan atış.
///
/// Parmakla nişan alınır (noktalı çizgi ilk sekmeye kadar; ilk bölümlerde iki sekme ve
/// oturacağı yer görünür), bırakınca atılır. Atış motorda hemen hesaplanır; ekran yumağın
/// uçuşunu çizer, yumak oturunca patlama, düşme ve kurtarma efektleri başlar.
@MainActor
struct YarnPopperGameScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(AudioManager.self) private var audio
    @Environment(AdCoordinator.self) private var ads
    @Environment(StoreManager.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let levelNumber: Int
    private let level: YarnPopperLevel

    /// Motorun gerçek durumu.
    @State private var game: YarnPopperGame
    /// Ekranda çizilen tahta (uçuş sürerken atıştan önceki hâli).
    @State private var shown: YarnPopperGame
    @State private var aim: Double?
    @State private var flight: YarnPopperFlight?
    @State private var effects: [YarnPopperEffect] = []
    @State private var popup: YarnPopperPopup?
    @State private var shake = 0
    @State private var isPaused = false
    @State private var isShowingRules = false
    @State private var result: YarnPopperStatus?
    @State private var newBadges: [Badge] = []
    @State private var extraShotsUsed = false

    static let extraShots = 5

    init(levelNumber: Int, saved: YarnPopperGame?) {
        self.levelNumber = levelNumber
        let level = YarnPopperCatalog.level(levelNumber)
        self.level = level
        let game = saved ?? YarnPopperGame(level: level)
        _game = State(initialValue: game)
        _shown = State(initialValue: game)
    }

    private var popper: YarnPopperModel { model.popper }
    private var region: YarnPopperRegion { YarnPopperRegion.all[min(level.region, YarnPopperRegion.all.count - 1)] }
    private var rainbowLimit: Int { store.isPremium ? 3 : 1 }
    /// Kaç sekme gösterilir: ilk bölümlerde iki ve oturacağı yer.
    private var guideBounces: Int { levelNumber <= 20 ? 2 : 1 }

    var body: some View {
        GeometryReader { proxy in
            let unitsHigh = Double(YarnPopperGame.deadRow) * YarnPopperGame.rowHeight + 2.3
            let scale = min((proxy.size.width - 16) / YarnPopperGame.width, (proxy.size.height - 150) / unitsHigh)
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 4)
                playArea(scale: scale, unitsHigh: unitsHigh)
                    .frame(width: scale * YarnPopperGame.width, height: scale * unitsHigh)
                    .modifier(CatBlockShake(amount: CGFloat(shake)))
                Spacer(minLength: 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(LinearGradient(colors: region.backgroundColors(dark: theme.isDark), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .overlay { overlays }
        .animation(.spring(response: 0.35), value: result)
        .animation(.spring(response: 0.3), value: isPaused)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if levelNumber == 1, !popper.hasSeenRules, game.shotsLeft == game.shotsTotal { isShowingRules = true }
        }
        .onDisappear(perform: saveProgress)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveProgress()
                if result == nil { isPaused = true }
            }
        }
    }

    // MARK: - Üst kısım

    private var topBar: some View {
        HStack(spacing: 8) {
            BirdSortRoundButton(symbol: "chevron.left") { leave(to: nil) }
                .accessibilityLabel(Text("Back"))
                .accessibilityIdentifier("popper.back")
            VStack(alignment: .leading, spacing: 0) {
                Text("Level \(levelNumber)")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                Text(verbatim: "\(game.score)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.textSecondary)
                    .contentTransition(.numericText(value: Double(game.score)))
                    .animation(.snappy, value: game.score)
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(0..<game.kittensTotal, id: \.self) { index in
                    Image(systemName: index < shown.rescued ? "cat.fill" : "cat")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(index < shown.rescued ? ModeStyle.popper.tint(theme) : theme.textSecondary.opacity(0.6))
                        .scaleEffect(index < shown.rescued ? 1.1 : 1)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(Capsule().fill(theme.surface.opacity(0.95)))
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: shown.rescued)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Kittens rescued"))
            .accessibilityValue(Text(verbatim: "\(shown.rescued)/\(game.kittensTotal)"))
            .accessibilityIdentifier("popper.kittens")
            ModePauseButton {
                guard result == nil else { return }
                Haptics.selection()
                isPaused = true
            }
            .accessibilityIdentifier("popper.pause")
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    // MARK: - Oyun alanı

    private func playArea(scale: Double, unitsHigh: Double) -> some View {
        let deadY = Double(YarnPopperGame.deadRow) * YarnPopperGame.rowHeight
        let shooter = YarnPopperGame.shooter
        let warn = shown.lowestVisibleRow >= YarnPopperGame.deadRow - 2
        return ZStack(alignment: .topLeading) {
            // Tahta zemini
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(theme.isDark ? 0.06 : 0.35))
                .frame(width: scale * YarnPopperGame.width, height: scale * (deadY + 0.3))
            YarnPopperCeiling(drops: shown.drops, scale: scale, pressureLeft: game.pressure.map { $0 - game.missStreak })
            YarnPopperBoardView(cells: shown.cells, drops: shown.drops, scale: scale)
                .equatable()
            // Alt çizgi
            YarnPopperDeadLine(isWarning: warn)
                .frame(width: scale * YarnPopperGame.width, height: 2)
                .offset(y: scale * deadY)
            if let aim, flight == nil, result == nil, !isPaused {
                YarnPopperAimView(trace: shown.trace(angle: aim), scale: scale, bounces: guideBounces,
                                  showsLanding: levelNumber <= 10, color: shotColor(game.current))
                    .allowsHitTesting(false)
            }
            YarnPopperEffectsLayer(effects: effects, flight: flight, scale: scale,
                                   basket: CGPoint(x: (YarnPopperGame.width - 0.7) * scale, y: (shooter.y + 0.2) * scale))
                .allowsHitTesting(false)
            shooterArea(scale: scale)
        }
        .contentShape(Rectangle())
        .gesture(aimGesture(scale: scale))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("popper.board")
    }

    /// Atıcı: ortada şimdiki yumak (çevresinde güç halkası), solda sıradaki ve gökkuşağı,
    /// sağda kalan atış ve sepet.
    private func shooterArea(scale: Double) -> some View {
        let shooter = YarnPopperGame.shooter
        let size = scale * 1.0
        return ZStack(alignment: .topLeading) {
            // Fırlatıcı pati
            YarnPopperLauncher(size: size * 1.9, angle: aim ?? 90)
                .position(x: shooter.x * scale, y: (shooter.y + 0.35) * scale)
            ZStack {
                Circle()
                    .trim(from: 0, to: CGFloat(game.charge) / CGFloat(YarnPopperGame.chargeGoal))
                    .stroke(Gold.mid, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: size * 1.45, height: size * 1.45)
                    .animation(.easeOut(duration: 0.4), value: game.charge)
                if flight == nil {
                    YarnPopperShotBall(kind: game.current, size: size)
                        .id(game.shotsLeft)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .position(x: shooter.x * scale, y: shooter.y * scale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Current yarn"))
            Button {
                guard flight == nil, result == nil else { return }
                Haptics.selection()
                audio.play(.tap)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    game.swap()
                }
            } label: {
                VStack(spacing: 1) {
                    YarnPopperShotBall(kind: game.next, size: size * 0.72)
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .buttonStyle(PressableButtonStyle())
            .position(x: (shooter.x - 1.9) * scale, y: (shooter.y + 0.15) * scale)
            .accessibilityLabel(Text("Swap"))
            .accessibilityIdentifier("popper.swap")
            Button {
                guard flight == nil, result == nil, game.rainbowsUsed < rainbowLimit else { return }
                Haptics.play(.lineCompleted)
                audio.play(.card)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = game.useRainbow() }
            } label: {
                ZStack(alignment: .topTrailing) {
                    YarnPopperShotBall(kind: .rainbow, size: size * 0.78)
                        .saturation(game.rainbowsUsed < rainbowLimit ? 1 : 0)
                        .opacity(game.rainbowsUsed < rainbowLimit ? 1 : 0.4)
                    Text(verbatim: "\(max(0, rainbowLimit - game.rainbowsUsed))")
                        .font(.caption2.weight(.heavy).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Circle().fill(Color(hex: "#E5484D")))
                        .offset(x: 5, y: -5)
                }
            }
            .buttonStyle(PressableButtonStyle())
            .position(x: 0.7 * scale, y: (shooter.y + 0.15) * scale)
            .accessibilityLabel(Text("Rainbow Yarn"))
            .accessibilityIdentifier("popper.rainbow")
            VStack(spacing: 0) {
                Text(verbatim: "\(game.shotsLeft)")
                    .font(.system(size: 24, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(game.shotsLeft <= 3 ? Color(hex: "#E5484D") : theme.textPrimary)
                    .contentTransition(.numericText(value: Double(game.shotsLeft)))
                    .animation(.snappy, value: game.shotsLeft)
                Text("Shots")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(theme.textSecondary)
            }
            .frame(width: scale * 1.6)
            .position(x: (shooter.x + 1.9) * scale, y: (shooter.y + 0.1) * scale)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("popper.shots")
            YarnPopperBasket(count: shown.rescued, size: scale * 0.95)
                .position(x: (YarnPopperGame.width - 0.7) * scale, y: (shooter.y + 0.2) * scale)
            if let popup {
                YarnPopperPopupView(popup: popup)
                    .id(popup.id)
                    .position(x: shooter.x * scale, y: (shooter.y - 2.2) * scale)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    // MARK: - Nişan ve atış

    private func aimGesture(scale: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard result == nil, !isPaused, !isShowingRules else { return }
                let point = YarnPoint(x: value.location.x / scale, y: value.location.y / scale)
                // Atıcının alt şeridine (düğmeler) dokunuş nişan değildir
                guard point.y < YarnPopperGame.shooter.y - 0.6 else {
                    aim = nil
                    return
                }
                let dx = point.x - YarnPopperGame.shooter.x
                let dy = YarnPopperGame.shooter.y - point.y
                let degrees = atan2(dy, dx) * 180 / .pi
                aim = min(max(degrees, YarnPopperGame.minAngle), 180 - YarnPopperGame.minAngle)
            }
            .onEnded { _ in
                defer { aim = nil }
                guard let aim else { return }
                shoot(angle: aim)
            }
    }

    private func shoot(angle: Double) {
        guard flight == nil, result == nil, !isPaused else { return }
        var next = game
        guard let outcome = next.shoot(angle: angle) else { return }
        audio.play(.popperShoot)
        Haptics.selection()
        let length = zip(outcome.trace.points, outcome.trace.points.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
        let duration = reduceMotion ? 0.05 : min(0.75, max(0.18, length / 24))
        flight = YarnPopperFlight(points: outcome.trace.points, kind: outcome.shot, duration: duration)
        game = next
        Task {
            try? await Task.sleep(for: .seconds(duration))
            land(outcome)
        }
    }

    /// Yumak oturdu: tahta güncellenir, efektler başlar.
    private func land(_ outcome: YarnShotResult) {
        // Uçuş sırasında bölüm yeniden başladıysa bu atış artık geçersiz
        guard flight != nil else { return }
        let before = shown
        flight = nil
        let now = Date()
        var added: [YarnPopperEffect] = []
        for (order, item) in outcome.popped.enumerated() {
            // Zincir: en fazla ~0,3 sn içinde hepsi patlar
            let delay = min(Double(order) * 0.03, 0.3 * Double(order) / Double(max(outcome.popped.count, 1)))
            added.append(.init(kind: .burst(item.cell.kind), at: before.center(of: item.slot),
                               start: now.addingTimeInterval(delay)))
        }
        // Aynı hücre hem düşüp hem kurtarılmış görünmesin: kurtarılan yavrular yalnızca sepete uçar
        let rescuedIDs = Set(outcome.rescued.map(\.cell.id))
        for item in outcome.dropped where !rescuedIDs.contains(item.cell.id) {
            added.append(.init(kind: .fall(item.cell.kind), at: before.center(of: item.slot), start: now.addingTimeInterval(0.08),
                               breed: YarnPopperBreed.id(for: item.cell.id)))
        }
        for item in outcome.rescued {
            added.append(.init(kind: .rescue, at: before.center(of: item.slot), start: now.addingTimeInterval(0.15),
                               breed: YarnPopperBreed.id(for: item.cell.id)))
        }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
            shown = game
        }
        effects.append(contentsOf: added)
        let ids = Set(added.map(\.id))
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            effects.removeAll { ids.contains($0.id) }
        }

        // Ses ve dokunuş
        if outcome.popped.isEmpty && outcome.dropped.isEmpty {
            audio.play(.popperLand)
        } else {
            audio.play(.popperPop, rate: 0.9 + Float(min(outcome.clearedCount, 20)) * 0.03)
            Haptics.play(outcome.clearedCount >= 8 ? .solved : .lineCompleted)
        }
        if !outcome.rescued.isEmpty {
            Task {
                try? await Task.sleep(for: .seconds(0.35))
                audio.play(.meow2)
            }
        }
        if outcome.clearedCount >= 10 {
            showPopup(YarnPopperPopup(kind: .great(outcome.clearedCount)))
        } else if outcome.earnedBomb {
            showPopup(YarnPopperPopup(kind: .bomb))
        }
        if outcome.ceilingDropped {
            audio.play(.mistake)
            Haptics.play(.mistake)
            if !reduceMotion { withAnimation(.default) { shake += 1 } }
            showPopup(YarnPopperPopup(kind: .ceiling))
        }
        popper.recordShot(rescued: outcome.rescued.count, cleared: outcome.clearedCount)

        switch outcome.status {
        case .won:
            popper.clearSavedGame()
            popper.recordWin(level: levelNumber, stars: game.stars)
            newBadges = model.refreshBadges()
            ads.puzzleCompleted(isTutorial: levelNumber <= 3)
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                audio.play(.fanfare)
                Haptics.play(.solved)
                result = .won
            }
        case .lost:
            popper.clearSavedGame()
            _ = model.refreshBadges()
            Task {
                try? await Task.sleep(for: .seconds(0.7))
                audio.play(.failed)
                Haptics.play(.failed)
                result = .lost
            }
        case .playing:
            break
        }
    }

    private func showPopup(_ value: YarnPopperPopup) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { popup = value }
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            if popup?.id == value.id { withAnimation(.easeOut(duration: 0.3)) { popup = nil } }
        }
    }

    private func shotColor(_ kind: YarnShotKind) -> Color {
        switch kind {
        case .yarn(let value): YarnPalette.color(value)
        case .bomb: Color(hex: "#3A3A48")
        case .rainbow: Color(hex: "#A970E8")
        }
    }

    // MARK: - Bölüm sonu

    private func addShots() {
        let apply = {
            var next = game
            next.addShots(Self.extraShots)
            guard next.status == .playing else { return }
            extraShotsUsed = true
            game = next
            shown = next
            result = nil
        }
        if store.isPremium {
            apply()
        } else {
            Task {
                if await ads.watchRewardedAd() { apply() }
            }
        }
    }

    private func restart() {
        popper.clearSavedGame()
        let fresh = YarnPopperGame(level: level)
        game = fresh
        shown = fresh
        effects = []
        flight = nil
        extraShotsUsed = false
        result = nil
    }

    private func saveProgress() {
        if result != nil || game.status != .playing {
            if popper.savedGame?.level == levelNumber { popper.clearSavedGame() }
        } else if game.shotsLeft < game.shotsTotal {
            popper.saveGame(game)
        }
    }

    private func leave(to route: Route?) {
        let go = {
            if let route {
                router.replaceTop(with: route)
            } else {
                router.pop()
            }
        }
        if result == .won {
            ads.continueAfterPuzzle(go)
        } else {
            go()
        }
    }

    @ViewBuilder
    private var overlays: some View {
        if isShowingRules {
            YarnPopperRulesOverlay {
                popper.markRulesSeen()
                withAnimation { isShowingRules = false }
            }
            .transition(.opacity)
        } else if let result {
            YarnPopperResultOverlay(
                level: levelNumber, won: result == .won, stars: game.stars, score: game.score,
                rescued: game.rescued, kittens: game.kittensTotal, newBadges: newBadges,
                hasNext: levelNumber < YarnPopperCatalog.levelCount,
                canAddShots: result == .lost && !extraShotsUsed && game.lowestVisibleRow < YarnPopperGame.deadRow,
                isPremium: store.isPremium, canWatchAd: ads.isRewardedReady,
                onAddShots: addShots,
                onNext: { leave(to: .popperGame(level: levelNumber + 1)) },
                onRetry: restart,
                onMap: { leave(to: nil) }
            )
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
        } else if isPaused {
            ModePauseOverlay(
                onContinue: { isPaused = false },
                onRestart: {
                    isPaused = false
                    restart()
                },
                onMap: { router.pop() }
            )
            .transition(.opacity)
        }
    }
}

// MARK: - Tahta

/// Tahtadaki yumaklar, taşlar ve yavrular. Nişan alırken yeniden çizilmesin diye eşitlenebilir.
struct YarnPopperBoardView: View, Equatable {
    let cells: [YarnPopperCell?]
    let drops: Int
    let scale: Double

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.drops == rhs.drops && lhs.scale == rhs.scale && lhs.cells == rhs.cells
    }

    private struct Item: Identifiable {
        let slot: YarnSlot
        let cell: YarnPopperCell
        var id: Int { cell.id }
    }

    var body: some View {
        let items = cells.indices.compactMap { index -> Item? in
            guard let cell = cells[index] else { return nil }
            return Item(slot: YarnSlot(index / YarnPopperGame.columns, index % YarnPopperGame.columns), cell: cell)
        }
        ZStack(alignment: .topLeading) {
            ForEach(items) { item in
                let center = YarnPopperGame.center(of: item.slot, drops: drops)
                YarnPopperCellView(kind: item.cell.kind, size: scale * 0.98,
                                   tangles: item.cell.kind == .kitten ? tangles(item.slot) : 0,
                                   breed: YarnPopperBreed.id(for: item.cell.id))
                    .position(x: center.x * scale, y: center.y * scale)
                    // Patlayan ve düşen yumakları efekt katmanı çizer; tahtada iki kez görünmesinler
                    .transition(.identity)
            }
        }
        .frame(width: scale * YarnPopperGame.width, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func tangles(_ slot: YarnSlot) -> Int {
        YarnPopperGame.neighbors(of: slot).filter { neighbor in
            guard let other = cells[neighbor.row * YarnPopperGame.columns + neighbor.column] else { return false }
            return other.kind != .kitten
        }.count
    }
}

struct YarnPopperCellView: View {
    let kind: YarnPopperCell.Kind
    let size: Double
    var tangles = 0
    var breed = YarnPopperBreed.ids[0]

    var body: some View {
        switch kind {
        case .yarn(let color): YarnBallView(color: color, size: size)
        case .stone: YarnPopperStoneBall(size: size)
        case .kitten: YarnPopperKittenBall(size: size, tangles: tangles, breed: breed)
        case .bomb: YarnPopperShotBall(kind: .bomb, size: size)
        }
    }
}

/// Taş yumak: gri, düğümlü, patlamaz.
struct YarnPopperStoneBall: View {
    let size: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(hex: "#B9B7C2"), Color(hex: "#77748A")], center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: 1, endRadius: size * 0.6))
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(Color.black.opacity(0.22))
                    .frame(width: size * 0.5, height: max(1.5, size * 0.07))
                    .rotationEffect(.degrees(Double(i) * 60 + 15))
            }
            Image(systemName: "lock.fill")
                .font(.system(size: size * 0.32, weight: .heavy))
                .foregroundStyle(.white.opacity(0.85))
            Circle().strokeBorder(.black.opacity(0.2), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Kurtarılan yavruların türleri: kedi kartlarındaki portreler.
enum YarnPopperBreed {
    static let ids = ["persian", "siamese", "british-shorthair", "maine-coon", "ragdoll", "scottish-fold",
                      "bengal", "turkish-angora", "russian-blue", "birman", "exotic-shorthair", "norwegian-forest",
                      "abyssinian", "himalayan", "sphynx", "turkish-van", "burmese", "siberian", "bombay",
                      "somali", "devon-rex", "manx", "chartreux", "egyptian-mau", "japanese-bobtail", "oriental-shorthair"]

    /// Hücre kimliğine göre sabit tür: yavru oyun boyunca aynı kedi kalır.
    static func id(for cellID: Int) -> String {
        ids[abs(cellID) % ids.count]
    }
}

/// Yumaklara dolanmış yavru: krem balon içinde kedi kartındaki portre, üstünde dolanan ipler
/// (çevresinde kalan yumak kadar ip).
struct YarnPopperKittenBall: View {
    let size: Double
    let tangles: Int
    var breed = YarnPopperBreed.ids[0]

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [.white, Color(hex: "#FFE6C7")], center: UnitPoint(x: 0.4, y: 0.35),
                                     startRadius: 1, endRadius: size * 0.6))
            if let photo = BreedPhoto.portrait(breed) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size * 0.86, height: size * 0.86)
                    .clipShape(Circle())
            } else {
                KittenMergeKittenFace()
                    .frame(width: size * 0.84, height: size * 0.84)
            }
            ForEach(0..<min(tangles, 6), id: \.self) { i in
                Capsule()
                    .stroke(Color(hex: "#F0506E").opacity(0.75), lineWidth: max(1.2, size * 0.05))
                    .frame(width: size * 0.95, height: size * 0.26)
                    .rotationEffect(.degrees(Double(i) * 32 - 40))
            }
            Circle().strokeBorder(Color(hex: "#F6B73C"), lineWidth: max(1.5, size * 0.06))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Atış yumağı: renkli yumak, bomba ya da gökkuşağı.
struct YarnPopperShotBall: View {
    let kind: YarnShotKind
    let size: Double

    var body: some View {
        switch kind {
        case .yarn(let color):
            YarnBallView(color: color, size: size)
        case .bomb:
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: "#6B6B80"), Color(hex: "#24242E")], center: UnitPoint(x: 0.35, y: 0.3),
                                         startRadius: 1, endRadius: size * 0.6))
                Image(systemName: "flame.fill")
                    .font(.system(size: size * 0.45, weight: .heavy))
                    .foregroundStyle(LinearGradient(colors: [Gold.bright, Color(hex: "#FF8A3D")], startPoint: .top, endPoint: .bottom))
            }
            .frame(width: size, height: size)
        case .rainbow:
            ZStack {
                Circle()
                    .fill(AngularGradient(colors: YarnPalette.colors + [YarnPalette.colors[0]], center: .center))
                Circle()
                    .fill(RadialGradient(colors: [.white.opacity(0.7), .clear], center: UnitPoint(x: 0.35, y: 0.3),
                                         startRadius: 0, endRadius: size * 0.5))
                Image(systemName: "sparkles")
                    .font(.system(size: size * 0.42, weight: .heavy))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
        }
    }
}

/// Tavan: tahta kiriş ve ondan sarkan ipler; tavan indikçe aşağı gelir. Baskılı bölümlerde
/// kaç boş atış sonra ineceği yazılır.
struct YarnPopperCeiling: View {
    @Environment(\.appTheme) private var theme
    let drops: Int
    let scale: Double
    let pressureLeft: Int?

    var body: some View {
        let y = Double(drops) * YarnPopperGame.rowHeight * scale
        ZStack(alignment: .topLeading) {
            if drops > 0 {
                ForEach(0..<4, id: \.self) { i in
                    Rectangle()
                        .fill(Color(hex: "#B08458").opacity(0.7))
                        .frame(width: 2, height: y)
                        .offset(x: (Double(i) * 2.4 + 0.4) * scale)
                }
            }
            RoundedRectangle(cornerRadius: 4)
                .fill(LinearGradient(colors: [Color(hex: "#C99A6B"), Color(hex: "#9C6B3F")], startPoint: .top, endPoint: .bottom))
                .frame(width: scale * YarnPopperGame.width, height: 8)
                .offset(y: y - 8)
            if let pressureLeft {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.down.to.line")
                    Text(verbatim: "\(max(0, pressureLeft))")
                        .monospacedDigit()
                }
                .font(.caption2.weight(.heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(pressureLeft <= 1 ? Color(hex: "#E5484D") : Color(hex: "#9C6B3F")))
                .offset(x: scale * YarnPopperGame.width - 46, y: y - 4)
                .accessibilityLabel(Text("Ceiling drops soon"))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: drops)
        .allowsHitTesting(false)
    }
}

/// Alt çizgi: yumaklar yaklaşınca kırmızı yanıp söner.
struct YarnPopperDeadLine: View {
    let isWarning: Bool

    var body: some View {
        if isWarning {
            TimelineView(.animation(minimumInterval: 1 / 20)) { context in
                let pulse = 0.5 + 0.5 * sin(context.date.timeIntervalSinceReferenceDate * 8)
                line(Color(hex: "#E5484D").opacity(0.45 + 0.55 * pulse))
            }
        } else {
            line(Color.black.opacity(0.18))
        }
    }

    private func line(_ color: Color) -> some View {
        Line()
            .stroke(color, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// Nişan çizgisi: atıcıdan sekme noktalarına noktalar (kayan), sekmede küçük parıltı; ilk
/// bölümlerde oturacağı yerde soluk yumak.
struct YarnPopperAimView: View {
    let trace: YarnTrace
    let scale: Double
    let bounces: Int
    let showsLanding: Bool
    let color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.5) / 0.5
            Canvas { canvas, _ in
                let points = Array(trace.points.prefix(bounces + 2))
                let lastIndex = points.count - 1
                var travelled = 0.0
                let spacing = 0.45
                for i in 0..<lastIndex {
                    let a = points[i], b = points[i + 1]
                    let length = a.distance(to: b)
                    var s = (spacing - travelled.truncatingRemainder(dividingBy: spacing)) + phase * spacing - spacing
                    while s < length {
                        if s >= 0 {
                            let t = s / length
                            let x = (a.x + (b.x - a.x) * t) * scale
                            let y = (a.y + (b.y - a.y) * t) * scale
                            let r = scale * 0.09
                            canvas.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                        with: .color(color.opacity(0.85)))
                        }
                        s += spacing
                    }
                    travelled += length
                    if i + 1 < lastIndex {
                        let r = scale * 0.16
                        canvas.fill(Path(ellipseIn: CGRect(x: b.x * scale - r, y: b.y * scale - r, width: r * 2, height: r * 2)),
                                    with: .color(.white.opacity(0.9)))
                    }
                }
                if showsLanding, let end = trace.points.last, trace.landing != nil {
                    let r = scale * 0.48
                    canvas.stroke(Path(ellipseIn: CGRect(x: end.x * scale - r, y: end.y * scale - r, width: r * 2, height: r * 2)),
                                  with: .color(color.opacity(0.8)), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                }
            }
        }
    }
}

/// Atıcı: yumağı fırlatan pati; nişana doğru döner.
struct YarnPopperLauncher: View {
    let size: Double
    let angle: Double

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.12))
                .frame(width: size * 1.1, height: size * 0.3)
                .offset(y: size * 0.32)
            Image(systemName: "pawprint.fill")
                .font(.system(size: size * 0.62, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [Color(hex: "#FFC48A"), Color(hex: "#E8935A")], startPoint: .top, endPoint: .bottom))
                .rotationEffect(.degrees(90 - angle))
                .animation(.interactiveSpring(response: 0.2), value: angle)
        }
        .accessibilityHidden(true)
    }
}

/// Kurtarılan yavruların sepeti.
struct YarnPopperBasket: View {
    let count: Int
    let size: Double

    var body: some View {
        ZStack(alignment: .top) {
            Image(systemName: "basket.fill")
                .font(.system(size: size * 0.8, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [Color(hex: "#D9A066"), Color(hex: "#A86E3A")], startPoint: .top, endPoint: .bottom))
            if count > 0 {
                Text(verbatim: "\(count)")
                    .font(.caption.weight(.heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(minWidth: 18, minHeight: 18)
                    .background(Circle().fill(Color(hex: "#4A86D9")))
                    .offset(x: size * 0.4, y: -size * 0.25)
            }
        }
        .scaleEffect(count > 0 ? 1.05 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.4), value: count)
        .accessibilityHidden(true)
    }
}

// MARK: - Efektler

struct YarnPopperFlight: Equatable {
    let points: [YarnPoint]
    let kind: YarnShotKind
    let duration: Double
    let start = Date()

    /// Yoldaki konum (0…1 süre oranıyla).
    func position(at progress: Double) -> YarnPoint {
        let lengths = zip(points, points.dropFirst()).map { $0.distance(to: $1) }
        let total = lengths.reduce(0, +)
        guard total > 0 else { return points.last ?? YarnGame.origin }
        var remaining = min(max(progress, 0), 1) * total
        for (i, length) in lengths.enumerated() {
            if remaining <= length {
                let t = length > 0 ? remaining / length : 1
                return YarnPoint(x: points[i].x + (points[i + 1].x - points[i].x) * t,
                                 y: points[i].y + (points[i + 1].y - points[i].y) * t)
            }
            remaining -= length
        }
        return points.last ?? YarnGame.origin
    }
}

private enum YarnGame {
    static let origin = YarnPoint(x: 0, y: 0)
}

struct YarnPopperEffect: Identifiable {
    enum Kind {
        /// Patlayan yumak: önce şişer, sonra renkli lifler saçılır (yumak olmayan: ateş renkleri).
        case burst(YarnPopperCell.Kind)
        /// Düşen yumak, taş ya da yavru.
        case fall(YarnPopperCell.Kind)
        /// Kurtulan yavru: zıplar, sepete uçar, kalpler.
        case rescue
    }

    let id = UUID()
    let kind: Kind
    let at: YarnPoint
    let start: Date
    /// Yavru efektlerinde kedinin türü.
    var breed: String? = nil
}

/// Uçan yumak ve bütün efektler tek Canvas'ta (çok sayıda görünüm yerine).
struct YarnPopperEffectsLayer: View {
    let effects: [YarnPopperEffect]
    let flight: YarnPopperFlight?
    let scale: Double
    let basket: CGPoint

    var body: some View {
        if effects.isEmpty && flight == nil {
            Color.clear
        } else {
            // Yalnızca ekrandaki yavruların portreleri sembol olarak hazırlanır
            let breeds = Array(Set(effects.compactMap(\.breed))).sorted()
            TimelineView(.animation) { context in
                Canvas { canvas, _ in
                    let now = context.date
                    if let flight {
                        let progress = now.timeIntervalSince(flight.start) / flight.duration
                        let p = flight.position(at: progress)
                        if let symbol = canvas.resolveSymbol(id: symbolID(flight.kind)) {
                            var ball = canvas
                            ball.translateBy(x: p.x * scale, y: p.y * scale)
                            ball.rotate(by: .degrees(progress * 540))
                            ball.draw(symbol, at: .zero)
                        }
                    }
                    for effect in effects {
                        let t = now.timeIntervalSince(effect.start)
                        if t < 0 {
                            // Sırası gelene kadar yerinde durur (tahtadan anında kalktı)
                            if let symbol = canvas.resolveSymbol(id: restingSymbolID(effect)) {
                                canvas.draw(symbol, at: CGPoint(x: effect.at.x * scale, y: effect.at.y * scale))
                            }
                            continue
                        }
                        draw(effect, t: t, in: &canvas)
                    }
                } symbols: {
                    ForEach(0..<YarnPalette.colors.count, id: \.self) { color in
                        YarnBallView(color: color, size: scale * 0.98).tag("yarn-\(color)")
                    }
                    YarnPopperStoneBall(size: scale * 0.98).tag("stone")
                    ForEach(breeds, id: \.self) { breed in
                        YarnPopperKittenBall(size: scale * 0.98, tangles: 0, breed: breed).tag("kitten-\(breed)")
                    }
                    YarnPopperShotBall(kind: .bomb, size: scale * 0.98).tag("bomb")
                    YarnPopperShotBall(kind: .rainbow, size: scale * 0.98).tag("rainbow")
                    Image(systemName: "heart.fill").font(.system(size: scale * 0.32)).foregroundStyle(Color(hex: "#F27EC0")).tag("heart")
                }
            }
        }
    }

    private func symbolID(_ kind: YarnShotKind) -> String {
        switch kind {
        case .yarn(let color): "yarn-\(color)"
        case .bomb: "bomb"
        case .rainbow: "rainbow"
        }
    }

    private func cellSymbolID(_ kind: YarnPopperCell.Kind, breed: String?) -> String {
        switch kind {
        case .yarn(let color): "yarn-\(color)"
        case .stone: "stone"
        case .kitten: "kitten-\(breed ?? YarnPopperBreed.ids[0])"
        case .bomb: "bomb"
        }
    }

    private func restingSymbolID(_ effect: YarnPopperEffect) -> String {
        switch effect.kind {
        case .burst(let kind), .fall(let kind): cellSymbolID(kind, breed: effect.breed)
        case .rescue: cellSymbolID(.kitten, breed: effect.breed)
        }
    }

    private func draw(_ effect: YarnPopperEffect, t: Double, in canvas: inout GraphicsContext) {
        let origin = CGPoint(x: effect.at.x * scale, y: effect.at.y * scale)
        switch effect.kind {
        case .burst(let kind):
            let swell = 0.09
            let duration = swell + 0.42
            guard t < duration else { return }
            // 1) Yumak kısa bir an şişip solar: "pop"
            if t < swell, let symbol = canvas.resolveSymbol(id: cellSymbolID(kind, breed: effect.breed)) {
                let k = t / swell
                var ball = canvas
                ball.opacity = 1 - k * 0.7
                ball.translateBy(x: origin.x, y: origin.y)
                ball.scaleBy(x: 1 + 0.3 * k, y: 1 + 0.3 * k)
                ball.draw(symbol, at: .zero)
            }
            // 2) Halka ve lifler
            let k = min(1, max(0, (t - swell * 0.5) / (duration - swell * 0.5)))
            let ease = 1 - pow(1 - k, 3)
            let colorIndex: Int
            let tint: Color
            if case .yarn(let value) = kind {
                colorIndex = value
                tint = YarnPalette.color(value)
            } else {
                colorIndex = 0
                tint = kind == .stone ? Color(hex: "#9A97A8") : Color(hex: "#FF8A3D")
            }
            let ring = scale * (0.45 + 0.45 * ease)
            canvas.stroke(Path(ellipseIn: CGRect(x: origin.x - ring, y: origin.y - ring, width: ring * 2, height: ring * 2)),
                          with: .color(tint.opacity(0.6 * (1 - k))), lineWidth: 2)
            for i in 0..<8 {
                let angle = Double(i) / 8 * 2 * .pi + Double(colorIndex) * 0.4
                let distance = scale * (0.2 + 0.85 * ease)
                let x = origin.x + cos(angle) * distance
                let y = origin.y + sin(angle) * distance + scale * 0.6 * k * k
                var fiber = Path()
                fiber.move(to: CGPoint(x: x - cos(angle) * scale * 0.18, y: y - sin(angle) * scale * 0.18))
                fiber.addQuadCurve(to: CGPoint(x: x, y: y),
                                   control: CGPoint(x: x - sin(angle) * scale * 0.12, y: y + cos(angle) * scale * 0.12))
                canvas.stroke(fiber, with: .color(tint.opacity(1 - k)), style: StrokeStyle(lineWidth: max(1.5, scale * 0.07), lineCap: .round))
            }
        case .fall(let kind):
            let duration = 1.1
            guard t < duration, let symbol = canvas.resolveSymbol(id: cellSymbolID(kind, breed: effect.breed)) else { return }
            // Her yumağın kendi yönü: konumdan türeyen kararlı bir sayı
            let seed = (sin(effect.at.x * 12.9898 + effect.at.y * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1)
            let spread = abs(seed)
            let vx = (spread - 0.5) * 2.4
            let x = origin.x + vx * scale * t
            let y = origin.y - scale * 1.6 * t + scale * 16 * t * t
            var ball = canvas
            ball.opacity = t < 0.8 ? 1 : 1 - (t - 0.8) / 0.3
            ball.translateBy(x: x, y: y)
            ball.rotate(by: .degrees((spread - 0.5) * 720 * t))
            ball.draw(symbol, at: .zero)
        case .rescue:
            let duration = 1.3
            guard t < duration, let kitten = canvas.resolveSymbol(id: cellSymbolID(.kitten, breed: effect.breed)) else { return }
            let k = t / duration
            // Önce yerinde zıplar, sonra yay çizerek sepete
            let hop = k < 0.25 ? sin(k / 0.25 * .pi) * scale * 0.8 : 0
            let travel = k < 0.25 ? 0 : (k - 0.25) / 0.75
            let ease = travel * travel * (3 - 2 * travel)
            let x = origin.x + (basket.x - origin.x) * ease
            let y = origin.y + (basket.y - origin.y) * ease - sin(ease * .pi) * scale * 2.5 - hop
            var cat = canvas
            cat.opacity = k > 0.9 ? (1 - k) / 0.1 : 1
            cat.translateBy(x: x, y: y)
            cat.scaleBy(x: 1 - 0.35 * ease, y: 1 - 0.35 * ease)
            cat.draw(kitten, at: .zero)
            if let heart = canvas.resolveSymbol(id: "heart"), k < 0.6 {
                for i in 0..<4 {
                    let angle = -Double.pi / 2 + (Double(i) - 1.5) * 0.5
                    let distance = scale * (0.5 + 1.2 * k)
                    var h = canvas
                    h.opacity = 1 - k / 0.6
                    h.draw(heart, at: CGPoint(x: origin.x + cos(angle) * distance, y: origin.y + sin(angle) * distance))
                }
            }
        }
    }
}

/// Büyük atış, bomba hazır ve tavan uyarısı yazısı.
struct YarnPopperPopup: Equatable {
    enum Kind: Equatable {
        case great(Int)
        case bomb
        case ceiling
    }

    let id = UUID()
    let kind: Kind
}

struct YarnPopperPopupView: View {
    let popup: YarnPopperPopup

    var body: some View {
        Group {
            switch popup.kind {
            case .great(let count):
                Text("Great shot! \(count) yarns")
                    .foregroundStyle(Color(hex: "#3D7BD9"))
            case .bomb:
                Label("Bomb yarn ready!", systemImage: "flame.fill")
                    .foregroundStyle(Color(hex: "#E0703C"))
            case .ceiling:
                Label("The ceiling came down!", systemImage: "arrow.down.to.line")
                    .foregroundStyle(Color(hex: "#C0392B"))
            }
        }
        .font(.headline.weight(.heavy))
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Capsule().fill(.white.opacity(0.95)).shadow(color: .black.opacity(0.15), radius: 6, y: 3))
        .fixedSize()
        .allowsHitTesting(false)
    }
}

/// İlk bölümde kısa kural kartı.
struct YarnPopperRulesOverlay: View {
    @Environment(\.appTheme) private var theme
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text("How to Play")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                    .frame(maxWidth: .infinity)
                rule(AnyView(Image(systemName: "hand.draw.fill").font(.title2).foregroundStyle(ModeStyle.popper.tint(theme))),
                     Text("Drag to aim, let go to shoot. Yarn bounces off the walls."))
                rule(AnyView(HStack(spacing: -6) { ForEach(0..<3, id: \.self) { _ in YarnBallView(color: 0, size: 22) } }),
                     Text("Match 3 or more yarns of the same color to pop them."))
                rule(AnyView(YarnPopperKittenBall(size: 34, tangles: 3, breed: "siamese")),
                     Text("Clear the yarn around the kittens to rescue them!"))
                rule(AnyView(Image(systemName: "arrow.triangle.2.circlepath").font(.title2).foregroundStyle(ModeStyle.popper.tint(theme))),
                     Text("Tap the next yarn to swap it."))
                Button(action: onClose) {
                    Text("Let's Go!")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#7FB8F5"), Color(hex: "#4A86D9")], startPoint: .top, endPoint: .bottom)))
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("popper.rules.close")
            }
            .padding(20)
            .frame(maxWidth: 360)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(theme.surface))
            .padding(20)
        }
    }

    private func rule(_ icon: AnyView, _ text: Text) -> some View {
        HStack(spacing: 12) {
            icon.frame(width: 64)
            text
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Bölüm sonu: kazanınca yıldızlar ve kurtarılan yavrular; kaybedince ek atış ya da tekrar.
struct YarnPopperResultOverlay: View {
    @Environment(\.appTheme) private var theme
    let level: Int
    let won: Bool
    let stars: Int
    let score: Int
    let rescued: Int
    let kittens: Int
    let newBadges: [Badge]
    let hasNext: Bool
    let canAddShots: Bool
    let isPremium: Bool
    let canWatchAd: Bool
    let onAddShots: () -> Void
    let onNext: () -> Void
    let onRetry: () -> Void
    let onMap: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(won ? "Level \(level) Complete!" : "Out of Shots")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                if won {
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: "star.fill")
                                .font(.system(size: index == 1 ? 46 : 36, weight: .bold))
                                .foregroundStyle(index < stars ? AnyShapeStyle(Gold.foil) : AnyShapeStyle(Color.gray.opacity(0.3)))
                                .offset(y: index == 1 ? -6 : 0)
                        }
                    }
                }
                HStack(spacing: 6) {
                    ForEach(0..<kittens, id: \.self) { index in
                        YarnPopperKittenBall(size: 40, tangles: index < rescued ? 0 : 3, breed: YarnPopperBreed.ids[index % YarnPopperBreed.ids.count])
                            .saturation(index < rescued ? 1 : 0.2)
                    }
                }
                Text("\(rescued)/\(kittens) kittens rescued")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                Text(verbatim: "\(score)")
                    .font(.system(size: 30, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(ModeStyle.popper.ink(theme))
                ForEach(newBadges) { badge in
                    Label {
                        Text("New badge: \(Text(badge.title))")
                    } icon: {
                        Image(systemName: badge.icon)
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Gold.deep)
                }
                VStack(spacing: 10) {
                    if won && hasNext {
                        primary(Text("Next Level"), action: onNext).accessibilityIdentifier("popper.result.next")
                    }
                    if !won && canAddShots {
                        primary(isPremium ? Text("+\(YarnPopperGameScreen.extraShots) Shots") : Text("+\(YarnPopperGameScreen.extraShots) Shots (Video)"),
                                action: onAddShots)
                            .disabled(!isPremium && !canWatchAd)
                            .accessibilityIdentifier("popper.result.more")
                    }
                    if !won {
                        primary(Text("Try Again"), action: onRetry).accessibilityIdentifier("popper.result.retry")
                    }
                    Button(action: onMap) {
                        Text("Back to Map")
                            .font(.headline)
                            .foregroundStyle(theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Capsule().fill(theme.surfaceMuted))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("popper.result.map")
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(theme.surface))
            .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
            .padding(24)
        }
    }

    private func primary(_ title: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#7FB8F5"), Color(hex: "#4A86D9")], startPoint: .top, endPoint: .bottom)))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
