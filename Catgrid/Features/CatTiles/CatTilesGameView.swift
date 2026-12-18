import NonogramKit
import SwiftUI

/// Kedi Taşları oyun ekranı: üstte bölüm ve kalan taş; ortada üst üste dizilmiş kedi taşları;
/// altta kenar (tepsiden çıkarılan taşlar), 7 yerli tepsi ve güçlendiriciler.
///
/// Bütün taşlar tek bir katmanda kimliğe göre çizilir: dokununca aynı görünüm tahtadan tepsiye
/// uçar, geri alınınca yerine döner. Üç aynı kedi yan yana gelince parlayıp kaybolur; kalanlar
/// boşluğu kapatır.
@MainActor
struct CatTilesGameScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(AudioManager.self) private var audio
    @Environment(AdCoordinator.self) private var ads
    @Environment(StoreManager.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let levelNumber: Int
    private let level: CatTilesLevel

    @State private var game: CatTilesGame
    /// Silinmekte olan üçlü: tepsideki eski yerlerinde parlayıp kaybolur.
    @State private var clearing: [CatTilesClearing] = []
    /// Eşleşme süresince tepside açık tutulan boşluk (kalanlar sonra kayar).
    @State private var gap: CatTilesGap?
    @State private var sparkles: [CatTilesSparkle] = []
    @State private var hintID: Int?
    @State private var usedHint = false
    @State private var isThinking = false
    @State private var isPaused = false
    @State private var isShowingRules = false
    @State private var result: CatTilesGame.Status?
    @State private var newBadges: [Badge] = []
    @State private var confetti: Date?
    @State private var adOffer: CatTilesBooster?
    @State private var isShowingPaywall = false
    @State private var shake = 0

    init(levelNumber: Int, saved: CatTilesGame?) {
        self.levelNumber = levelNumber
        let level = CatTilesCatalog.level(levelNumber)
        self.level = level
        _game = State(initialValue: saved ?? CatTilesCatalog.game(for: level))
    }

    private var tiles: CatTilesModel { model.tiles }
    private var region: CatTilesRegion { CatTilesRegion.all[min(level.region, CatTilesRegion.all.count - 1)] }

    /// Yıldız: güçlendirici ve ipucu kullanımına göre.
    private var stars: Int { usedHint ? min(game.stars, 2) : game.stars }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { proxy in
                let layout = CatTilesLayout(size: proxy.size, level: level)
                ZStack(alignment: .topLeading) {
                    trayBackground(layout)
                    tilesLayer(layout)
                    sparkleLayer(layout)
                }
                .modifier(CatBlockShake(amount: CGFloat(shake)))
            }
            .padding(.horizontal, 10)
            boosterBar
                .padding(.bottom, 8)
        }
        .background(LinearGradient(colors: region.backgroundColors(dark: theme.isDark), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .overlay { ConfettiView(start: confetti).allowsHitTesting(false).ignoresSafeArea() }
        .overlay { overlays }
        .animation(.spring(response: 0.35), value: result)
        .animation(.spring(response: 0.3), value: isPaused)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if levelNumber == 1, !tiles.hasSeenRules, game.moves == 0 { isShowingRules = true }
        }
        .onDisappear(perform: saveProgress)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveProgress()
                if result == nil { isPaused = true }
            }
        }
        .sheet(isPresented: $isShowingPaywall) { PremiumPaywall() }
        .alert(Text("No Helpers Left"), isPresented: isOfferingAd) {
            Button("Watch Video") {
                if let booster = adOffer { watchAd(for: booster) }
            }
            Button("Go Premium") { isShowingPaywall = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Watch a short ad to get one more, or go Premium for unlimited helpers.")
        }
    }

    // MARK: - Üst kısım

    private var topBar: some View {
        HStack(spacing: 8) {
            BirdSortRoundButton(symbol: "chevron.left") { leave(to: nil) }
                .accessibilityLabel(Text("Back"))
                .accessibilityIdentifier("tiles.back")
            Text("Level \(levelNumber)")
                .font(.headline.weight(.heavy))
                .foregroundStyle(theme.textPrimary)
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: "square.stack.3d.up.fill")
                    .foregroundStyle(ModeStyle.tiles.tint(theme))
                Text(verbatim: "\(game.tilesLeft)")
                    .contentTransition(.numericText(value: Double(game.tilesLeft)))
                    .animation(.snappy, value: game.tilesLeft)
            }
            .font(.subheadline.weight(.heavy).monospacedDigit())
            .foregroundStyle(theme.textPrimary)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Capsule().fill(theme.surface.opacity(0.95)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Tiles left"))
            .accessibilityValue(Text(verbatim: "\(game.tilesLeft)"))
            .accessibilityIdentifier("tiles.left")
            ModePauseButton {
                guard result == nil else { return }
                Haptics.selection()
                isPaused = true
            }
            .accessibilityIdentifier("tiles.pause")
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    // MARK: - Taşlar

    private func trayBackground(_ layout: CatTilesLayout) -> some View {
        let tray = layout.trayRect
        let warn = game.tray.count >= CatTilesGame.trayCapacity - 2 && result == nil
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#B98552"), Color(hex: "#8A5A32")], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(warn ? Color(hex: "#E5484D") : Color.white.opacity(0.35), lineWidth: warn ? 3 : 1.5))
                .frame(width: tray.width, height: tray.height)
                .offset(x: tray.minX, y: tray.minY)
            ForEach(0..<CatTilesGame.trayCapacity, id: \.self) { slot in
                let center = layout.trayCenter(slot)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.black.opacity(0.18))
                    .frame(width: layout.traySize * 0.92, height: layout.traySize * CatTileFace.aspect * 0.92)
                    .position(center)
            }
            // Kenar: tepsiden çıkarılan taşların yeri
            if !game.stash.isEmpty {
                Capsule()
                    .fill(Color.white.opacity(theme.isDark ? 0.08 : 0.4))
                    .frame(width: layout.traySize * 3.6, height: layout.traySize * CatTileFace.aspect + 10)
                    .position(layout.stashCenter(1))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: warn)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tilesLayer(_ layout: CatTilesLayout) -> some View {
        let sprites = makeSprites(layout)
        return ZStack(alignment: .topLeading) {
            ForEach(sprites) { sprite in
                CatTileFace(breed: CatTilesBreed.id(kind: sprite.tile.kind, offset: level.paletteOffset),
                            ring: CatTilesBreed.ring(kind: sprite.tile.kind), size: sprite.size, isFree: sprite.isFree,
                            isHinted: sprite.tile.id == hintID)
                    .scaleEffect(sprite.vanishing ? 1.35 : 1)
                    .opacity(sprite.vanishing ? 0 : 1)
                    .position(sprite.center)
                    .zIndex(sprite.z)
                    .onTapGesture { tap(sprite.tile) }
                    .allowsHitTesting(sprite.isTappable)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: catName(sprite.tile.kind)))
                    .accessibilityAddTraits(sprite.isTappable ? .isButton : [])
                    .accessibilityHidden(!sprite.isTappable && sprite.place == .board)
                    .accessibilityIdentifier(sprite.isTappable ? "tiles.tile.\(sprite.tile.id)" : "")
            }
        }
    }

    private func makeSprites(_ layout: CatTilesLayout) -> [CatTilesSprite] {
        var sprites: [CatTilesSprite] = []
        let free = Set(game.freeTiles.map(\.id))
        let playing = result == nil && !isPaused
        for tile in game.board {
            sprites.append(CatTilesSprite(tile: tile, place: .board, center: layout.boardCenter(tile), size: layout.tileSize,
                                          z: Double(tile.layer * 10_000 + tile.y * 100 + tile.x), isFree: free.contains(tile.id),
                                          isTappable: playing && free.contains(tile.id)))
        }
        for (index, tile) in game.stash.enumerated() {
            sprites.append(CatTilesSprite(tile: tile, place: .stash, center: layout.stashCenter(index), size: layout.traySize,
                                          z: 200_000 + Double(index), isFree: true, isTappable: playing))
        }
        for (index, tile) in game.tray.enumerated() {
            let slot = gap.map { index >= $0.start ? index + $0.count : index } ?? index
            sprites.append(CatTilesSprite(tile: tile, place: .tray, center: layout.trayCenter(slot), size: layout.traySize,
                                          z: 300_000 + Double(slot), isFree: true, isTappable: false))
        }
        for item in clearing {
            sprites.append(CatTilesSprite(tile: item.tile, place: .tray, center: layout.trayCenter(item.slot), size: layout.traySize,
                                          z: 300_000 + Double(item.slot), isFree: true, isTappable: false, vanishing: item.vanishing))
        }
        return sprites
    }

    private func sparkleLayer(_ layout: CatTilesLayout) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(sparkles) { sparkle in
                CatTilesSparkleView(start: sparkle.start, color: sparkle.color)
                    .frame(width: 120, height: 120)
                    .position(layout.trayCenter(sparkle.slot))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Dokunuş

    private func tap(_ tile: CatTile) {
        guard result == nil, !isPaused else { return }
        // Eşleşme canlanırken tepside görünür yer kalmadıysa bekle
        if let gap, game.tray.count + gap.count >= CatTilesGame.trayCapacity { return }
        var next = game
        guard let outcome = next.tap(tile.id) else { return }
        hintID = nil
        audio.play(.tilesTap, rate: 0.95 + Float(outcome.trayIndex) * 0.03)
        Haptics.selection()
        if outcome.cleared.isEmpty {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { game = next }
        } else {
            // Üçlü: yeni taş üçlünün yerine uçar, sonra üçü birden parlayıp kaybolur
            let start = outcome.trayIndex - 2
            let items = outcome.cleared.enumerated().map { CatTilesClearing(tile: $0.element, slot: start + $0.offset) }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                game = next
                clearing.append(contentsOf: items)
                gap = CatTilesGap(start: start, count: 3)
            }
            tiles.recordTriple()
            let ids = Set(items.map(\.tile.id))
            Task {
                try? await Task.sleep(for: .seconds(0.3))
                audio.play(.tilesMatch)
                Haptics.play(.lineCompleted)
                addSparkle(at: start + 1, kind: outcome.tile.kind)
                withAnimation(.easeIn(duration: 0.22)) {
                    for index in clearing.indices where ids.contains(clearing[index].tile.id) { clearing[index].vanishing = true }
                }
                try? await Task.sleep(for: .seconds(0.22))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    clearing.removeAll { ids.contains($0.tile.id) }
                    if clearing.isEmpty { gap = nil }
                }
            }
        }
        handleStatus(after: outcome.status)
    }

    private func addSparkle(at slot: Int, kind: Int) {
        guard !reduceMotion else { return }
        let sparkle = CatTilesSparkle(slot: slot, color: CatTilesBreed.ring(kind: kind), start: Date())
        sparkles.append(sparkle)
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            sparkles.removeAll { $0.id == sparkle.id }
        }
    }

    private func handleStatus(after status: CatTilesGame.Status) {
        switch status {
        case .won:
            tiles.clearSavedGame()
            tiles.recordWin(level: levelNumber, stars: stars, tiles: game.totalTiles)
            newBadges = model.refreshBadges()
            ads.puzzleCompleted(isTutorial: levelNumber <= 2)
            Task {
                try? await Task.sleep(for: .seconds(0.75))
                audio.play(.fanfare)
                Haptics.play(.solved)
                if !reduceMotion { confetti = Date() }
                result = .won
            }
        case .lost:
            Task {
                try? await Task.sleep(for: .seconds(0.45))
                audio.play(.failed)
                Haptics.play(.failed)
                if !reduceMotion { withAnimation(.default) { shake += 1 } }
                result = .lost
            }
        case .playing:
            break
        }
    }

    // MARK: - Güçlendiriciler

    private var boosterBar: some View {
        HStack(spacing: 10) {
            boosterButton(.undo, symbol: "arrow.uturn.backward", title: Text("Undo"), enabled: game.canUndo)
            boosterButton(.popOut, symbol: "rectangle.portrait.and.arrow.forward", title: Text("Pop Out"),
                          enabled: game.canPopOut && game.status == .playing)
            boosterButton(.shuffle, symbol: "shuffle", title: Text("Shuffle"), enabled: game.canShuffle)
            boosterButton(.hint, symbol: "lightbulb.fill", title: Text("Hint"), enabled: game.status == .playing && !isThinking)
        }
        .padding(.horizontal, 14)
        .disabled(result != nil || isPaused)
    }

    private func boosterButton(_ booster: CatTilesBooster, symbol: String, title: Text, enabled: Bool) -> some View {
        let left = freeUses(booster)
        return Button {
            use(booster)
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: "#5FD0BA"), Color(hex: "#23917F")], startPoint: .top, endPoint: .bottom)))
                    if !store.isPremium, booster != .hint {
                        Group {
                            if left > 0 {
                                Text(verbatim: "\(left)")
                            } else {
                                Image(systemName: "play.rectangle.fill")
                            }
                        }
                        .font(.caption2.weight(.heavy).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Circle().fill(Color(hex: left > 0 ? "#E5484D" : "#F07A3C")))
                        .offset(x: 6, y: -6)
                    }
                }
                title
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!enabled)
        .accessibilityIdentifier("tiles.\(booster.rawValue)")
    }

    /// Bölümde ücretsiz kalan kullanım (her güçlendiriciden bir).
    private func freeUses(_ booster: CatTilesBooster) -> Int {
        switch booster {
        case .undo: max(0, 1 - game.undosUsed)
        case .shuffle: max(0, 1 - game.shufflesUsed)
        case .popOut: max(0, 1 - game.popsUsed)
        case .hint: 1
        }
    }

    private func use(_ booster: CatTilesBooster) {
        if booster == .hint || store.isPremium || freeUses(booster) > 0 {
            apply(booster)
        } else {
            adOffer = booster
        }
    }

    private func apply(_ booster: CatTilesBooster) {
        switch booster {
        case .undo:
            guard game.canUndo, clearing.isEmpty else { return }
            audio.play(.tap)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { _ = game.undo() }
        case .shuffle:
            guard game.canShuffle else { return }
            audio.play(.tilesShuffle)
            Haptics.play(.lineCompleted)
            hintID = nil
            withAnimation(.easeInOut(duration: 0.35)) { game.shuffle() }
        case .popOut:
            guard game.canPopOut else { return }
            audio.play(.card)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                _ = game.popOut()
                gap = nil
                clearing = []
                if result == .lost { result = nil }
            }
        case .hint:
            showHint()
        }
    }

    private func showHint() {
        guard game.status == .playing, !isThinking else { return }
        isThinking = true
        let snapshot = game
        Task {
            let id = await Task.detached(priority: .userInitiated) { CatTilesSolver.hint(snapshot) }.value
            isThinking = false
            guard game == snapshot, let id else { return }
            usedHint = true
            audio.play(.catHint)
            withAnimation(.easeInOut(duration: 0.25)) { hintID = id }
        }
    }

    private func watchAd(for booster: CatTilesBooster) {
        Task {
            guard await ads.watchRewardedAd() else { return }
            apply(booster)
        }
    }

    private var isOfferingAd: Binding<Bool> {
        Binding(get: { adOffer != nil }, set: { if !$0 { adOffer = nil } })
    }

    // MARK: - Bölüm sonu

    private func restart() {
        tiles.clearSavedGame()
        game = CatTilesCatalog.game(for: level)
        clearing = []
        gap = nil
        hintID = nil
        usedHint = false
        confetti = nil
        result = nil
    }

    private func saveProgress() {
        if result == .won || game.status == .won {
            if tiles.savedGame?.level == levelNumber { tiles.clearSavedGame() }
        } else if game.status == .playing, game.moves > 0 {
            tiles.saveGame(game)
        } else if game.status == .lost, tiles.savedGame?.level == levelNumber {
            tiles.clearSavedGame()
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

    private func catName(_ kind: Int) -> String {
        let id = CatTilesBreed.id(kind: kind, offset: level.paletteOffset)
        return model.catalog.chapters.first { $0.id == id }?.title.resolved ?? id
    }

    @ViewBuilder
    private var overlays: some View {
        if isShowingRules {
            CatTilesRulesOverlay {
                tiles.markRulesSeen()
                withAnimation { isShowingRules = false }
            }
            .transition(.opacity)
        } else if let result {
            CatTilesResultOverlay(
                level: levelNumber, won: result == .won, stars: stars, triples: game.triplesCleared,
                tilesLeft: game.tilesLeft, newBadges: newBadges,
                hasNext: levelNumber < CatTilesCatalog.levelCount,
                canPopOut: result == .lost && game.canPopOut,
                isPremium: store.isPremium, hasFreePop: freeUses(.popOut) > 0, canWatchAd: ads.isRewardedReady,
                onPopOut: { use(.popOut) },
                onNext: { leave(to: .tilesGame(level: levelNumber + 1)) },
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

// MARK: - Yardımcı türler

enum CatTilesBooster: String {
    case undo, shuffle, popOut, hint
}

struct CatTilesClearing: Equatable {
    let tile: CatTile
    let slot: Int
    var vanishing = false
}

struct CatTilesGap: Equatable {
    let start: Int
    let count: Int
}

struct CatTilesSparkle: Identifiable, Equatable {
    let id = UUID()
    let slot: Int
    let color: Color
    let start: Date
}

struct CatTilesSprite: Identifiable {
    enum Place { case board, stash, tray }

    let tile: CatTile
    let place: Place
    let center: CGPoint
    let size: CGFloat
    let z: Double
    let isFree: Bool
    let isTappable: Bool
    var vanishing = false

    var id: Int { tile.id }
}

/// Ekran düzeni: üstte tahta, altta kenar ve tepsi. Tahta yarım taş biriminde (`unit`); bir taş
/// 2 birim geniş, `CatTileFace.aspect` kadar uzun. Üst katlar biraz sola-yukarı kayar (kalınlık).
struct CatTilesLayout {
    let size: CGSize
    let level: CatTilesLevel

    var traySize: CGFloat { min((size.width - 24) / CGFloat(CatTilesGame.trayCapacity), 56) }
    private var trayHeight: CGFloat { traySize * CatTileFace.aspect + 16 }
    private var stashHeight: CGFloat { traySize * CatTileFace.aspect + 14 }

    var trayRect: CGRect {
        let width = traySize * CGFloat(CatTilesGame.trayCapacity) + 14
        return CGRect(x: (size.width - width) / 2, y: size.height - trayHeight - 4, width: width, height: trayHeight)
    }

    func trayCenter(_ slot: Int) -> CGPoint {
        CGPoint(x: trayRect.minX + 7 + (CGFloat(slot) + 0.5) * traySize, y: trayRect.midY)
    }

    func stashCenter(_ index: Int) -> CGPoint {
        CGPoint(x: size.width / 2 + CGFloat(index - 1) * traySize * 1.12, y: trayRect.minY - stashHeight / 2 - 2)
    }

    private var boardArea: CGRect {
        CGRect(x: 0, y: 4, width: size.width, height: max(40, trayRect.minY - stashHeight - 10))
    }

    /// Yarım taş birimi.
    private var unit: CGFloat {
        let columns = CGFloat(level.columns * 2)
        let rows = CGFloat(level.rows * 2)
        let depth = CGFloat(max(level.layers - 1, 0)) * 0.12
        return min(boardArea.width / (columns + depth * 2), boardArea.height / (rows * CatTileFace.aspect + depth * 2), 34)
    }

    var tileSize: CGFloat { unit * 2 * 0.96 }

    func boardCenter(_ tile: CatTile) -> CGPoint {
        let u = unit
        let width = CGFloat(level.columns * 2) * u
        let height = CGFloat(level.rows * 2) * u * CatTileFace.aspect
        let originX = boardArea.midX - width / 2
        let originY = boardArea.midY - height / 2
        let lift = CGFloat(tile.layer) * u * 0.12
        return CGPoint(x: originX + (CGFloat(tile.x) + 1) * u - lift,
                       y: originY + (CGFloat(tile.y) + 1) * u * CatTileFace.aspect - lift)
    }
}

// MARK: - Taş

/// Fildişi taş: alt ve sağda koyu kalınlık, ortada kedi kartındaki portre, altta kedinin renk
/// şeridi. Kapalı taş gölgeli; ipucu taşı parlar.
struct CatTileFace: View {
    static let aspect: CGFloat = 1.18

    let breed: String
    let ring: Color
    let size: CGFloat
    var isFree = true
    var isHinted = false

    var body: some View {
        let height = size * Self.aspect
        let radius = size * 0.16
        let depth = max(2, size * 0.07)
        ZStack {
            // Kalınlık
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color(hex: "#C9B48F"))
                .offset(x: depth * 0.6, y: depth)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#FFFDF6"), Color(hex: "#F1E6CF")], startPoint: .topLeading, endPoint: .bottomTrailing))
            VStack(spacing: size * 0.05) {
                if let photo = BreedPhoto.portrait(breed) {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size * 0.78, height: size * 0.78)
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.14, style: .continuous))
                } else {
                    KittenMergeKittenFace()
                        .frame(width: size * 0.72, height: size * 0.72)
                }
                Capsule()
                    .fill(ring)
                    .frame(width: size * 0.5, height: max(2.5, size * 0.07))
            }
            .padding(.top, size * 0.04)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color(hex: "#B49A6E").opacity(0.7), lineWidth: max(1, size * 0.025))
            if !isFree {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.black.opacity(0.32))
            }
            if isHinted {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Gold.bright, lineWidth: max(2.5, size * 0.08))
                    .modifier(CatTilesPulse())
            }
        }
        .frame(width: size, height: height)
    }
}

/// İpucu çerçevesinin nabzı (yalnızca o taşta).
private struct CatTilesPulse: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0.35)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.6).repeatCount(8, autoreverses: true)) { on = true }
            }
    }
}

/// Üçlü silinince tepsinin üstünde kısa yıldız patlaması.
struct CatTilesSparkleView: View {
    let start: Date
    let color: Color

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { canvas, size in
                let t = context.date.timeIntervalSince(start)
                guard t >= 0, t < 0.8 else { return }
                let k = t / 0.8
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let ring = 12 + 40 * (1 - pow(1 - k, 3))
                canvas.stroke(Path(ellipseIn: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2)),
                              with: .color(color.opacity(0.7 * (1 - k))), lineWidth: 3)
                for i in 0..<10 {
                    let angle = Double(i) / 10 * 2 * .pi
                    let distance = 10 + 48 * k
                    let p = CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance - 10 * k)
                    let r = 4 * (1 - k) + 1
                    canvas.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                                with: .color((i.isMultiple(of: 2) ? Gold.bright : color).opacity(1 - k)))
                }
            }
        }
    }
}

// MARK: - Kurallar ve sonuç

struct CatTilesRulesOverlay: View {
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
                rule(AnyView(CatTileFace(breed: "siamese", ring: CatTilesBreed.ring(kind: 0), size: 34)),
                     Text("Tap a tile that isn't covered to move it to the tray."))
                rule(AnyView(HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { _ in CatTileFace(breed: "persian", ring: CatTilesBreed.ring(kind: 1), size: 20) }
                }), Text("Three of the same cat in the tray clear away."))
                rule(AnyView(Image(systemName: "exclamationmark.triangle.fill").font(.title2).foregroundStyle(Color(hex: "#E5484D"))),
                     Text("If all 7 places fill up, the level is lost. Clear every tile to win!"))
                Button(action: onClose) {
                    Text("Let's Go!")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#5FD0BA"), Color(hex: "#23917F")], startPoint: .top, endPoint: .bottom)))
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("tiles.rules.close")
            }
            .padding(20)
            .frame(maxWidth: 360)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(theme.surface))
            .padding(20)
        }
    }

    private func rule(_ icon: AnyView, _ text: Text) -> some View {
        HStack(spacing: 12) {
            icon.frame(width: 70)
            text
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Bölüm sonu: kazanınca yıldızlar; tepsi dolunca "üç taşı çıkar" ile devam ya da tekrar.
struct CatTilesResultOverlay: View {
    @Environment(\.appTheme) private var theme
    let level: Int
    let won: Bool
    let stars: Int
    let triples: Int
    let tilesLeft: Int
    let newBadges: [Badge]
    let hasNext: Bool
    let canPopOut: Bool
    let isPremium: Bool
    let hasFreePop: Bool
    let canWatchAd: Bool
    let onPopOut: () -> Void
    let onNext: () -> Void
    let onRetry: () -> Void
    let onMap: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(won ? "Level \(level) Complete!" : "The Tray Is Full!")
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
                    Text("\(triples) triples matched")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.textSecondary)
                } else {
                    Text("\(tilesLeft) tiles left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.textSecondary)
                }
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
                        primary(Text("Next Level"), action: onNext).accessibilityIdentifier("tiles.result.next")
                    }
                    if !won && canPopOut {
                        primary(isPremium || hasFreePop ? Text("Pop Out 3 Tiles") : Text("Pop Out 3 Tiles (Video)"), action: onPopOut)
                            .disabled(!isPremium && !hasFreePop && !canWatchAd)
                            .accessibilityIdentifier("tiles.result.popout")
                    }
                    if !won {
                        primary(Text("Try Again"), action: onRetry).accessibilityIdentifier("tiles.result.retry")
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
                    .accessibilityIdentifier("tiles.result.map")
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
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#5FD0BA"), Color(hex: "#23917F")], startPoint: .top, endPoint: .bottom)))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
