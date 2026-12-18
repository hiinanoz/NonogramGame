import NonogramKit
import SwiftUI

/// Yavru Birleştir oyun ekranı: üstte en yüksek puan, puan ve sıradaki taş; ortada 4×4 tahta;
/// altta geri al ve fırça. Tahtada her yöne kaydırılır.
///
/// Hamle iki adımda çizilir: önce taşlar 0,1 sn kayar (birleşecek taş eşinin üstüne gelir), sonra
/// eşi kaybolur, kalan taş bir üst kediye dönüşüp "pop" yapar, yeni taş büyüyerek gelir.
/// Kayma sürerken gelen yeni kaydırma bekletilmez: önceki hamle hemen tamamlanır.
@MainActor
struct KittenMergeGameScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(AudioManager.self) private var audio
    @Environment(AdCoordinator.self) private var ads
    @Environment(StoreManager.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var game: KittenMergeGame
    @State private var tiles: [KittenMergeDisplayTile]
    @State private var pendingMove: KittenMergeMove?
    @State private var completeTask: Task<Void, Never>?
    /// Geri al için bir önceki tahta.
    @State private var previous: KittenMergeGame?
    @State private var undosUsed = 0
    @State private var isBrushing = false

    @State private var startingBest: Int
    @State private var isPaused = false
    @State private var isOver = false
    @State private var isNewBest = false
    @State private var shownNewBestBanner = false
    @State private var isDiscarded = false
    @State private var newBadges: [Badge] = []
    /// İlk kez ulaşılan kedi (kutlama kartı).
    @State private var newCat: Int?

    // Efektler
    @State private var bursts: [KittenMergeBurst] = []
    @State private var floaters: [KittenMergeFloater] = []
    @State private var popup: KittenMergePopup?
    @State private var shake = 0
    @State private var nudge: CGSize = .zero

    static let freeUndos = 1
    static let premiumUndos = 3
    static let freeBrushes = 1
    static let premiumBrushes = 3

    init(saved: KittenMergeGame?, best: Int) {
        let game = saved ?? KittenMergeGame(seed: UInt64.random(in: 1...UInt64.max))
        _game = State(initialValue: game)
        _tiles = State(initialValue: KittenMergeDisplayTile.tiles(of: game))
        _startingBest = State(initialValue: best)
    }

    private var merge: KittenMergeModel { model.merge }
    private var undoLimit: Int { store.isPremium ? Self.premiumUndos : Self.freeUndos }
    private var brushLimit: Int { store.isPremium ? Self.premiumBrushes : Self.freeBrushes }

    var body: some View {
        GeometryReader { proxy in
            let boardSide = min(proxy.size.width - 28, proxy.size.height * 0.6)
            VStack(spacing: 0) {
                topBar
                scoreHeader
                    .padding(.top, 4)
                Spacer(minLength: 6)
                board(side: boardSide)
                    .frame(width: boardSide, height: boardSide)
                    .modifier(CatBlockShake(amount: CGFloat(shake)))
                    .offset(nudge)
                Spacer(minLength: 6)
                tools
                Spacer(minLength: 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(swipeGesture)
            .overlay {
                if merge.gamesPlayed == 0, game.moves == 0, !isPaused {
                    KittenMergeSwipeHint()
                        .transition(.opacity)
                }
            }
        }
        .background(LinearGradient(colors: ModeStyle.merge.backgroundColors(theme), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .overlay { overlays }
        .animation(.spring(response: 0.35), value: isOver)
        .animation(.spring(response: 0.3), value: isPaused)
        .animation(.spring(response: 0.35), value: newCat)
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            completeTask?.cancel()
            saveProgress()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveProgress()
                if !isOver { isPaused = true }
            }
        }
        .onAppear {
            if game.isOver { finish() }
        }
        .accessibilityAction(named: Text("Swipe Up")) { swipe(.up) }
        .accessibilityAction(named: Text("Swipe Down")) { swipe(.down) }
        .accessibilityAction(named: Text("Swipe Left")) { swipe(.left) }
        .accessibilityAction(named: Text("Swipe Right")) { swipe(.right) }
    }

    // MARK: - Üst kısım

    private var topBar: some View {
        HStack(spacing: 10) {
            BirdSortRoundButton(symbol: "chevron.left") { leave() }
                .accessibilityLabel(Text("Back"))
                .accessibilityIdentifier("merge.back")
            HStack(spacing: 5) {
                Image(systemName: "crown.fill")
                    .foregroundStyle(Gold.mid)
                Text(verbatim: "\(max(merge.bestScore, game.score))")
                    .font(.headline.weight(.heavy).monospacedDigit())
                    .foregroundStyle(theme.textPrimary)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(Capsule().fill(theme.surface.opacity(0.95)))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Best Score"))
            Spacer()
            ModePauseButton {
                guard !isOver else { return }
                Haptics.selection()
                isPaused = true
            }
            .accessibilityIdentifier("merge.pause")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var scoreHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Score")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.textSecondary)
                Text(verbatim: "\(game.score)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(ModeStyle.merge.ink(theme))
                    .contentTransition(.numericText(value: Double(game.score)))
                    .animation(.snappy, value: game.score)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("merge.score")
            Spacer()
            VStack(spacing: 2) {
                Text("Next")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.textSecondary)
                KittenMergeTileView(level: game.nextLevel, size: 44)
                    .id(game.nextLevel * 1000 + game.moves)
                    .transition(.scale.combined(with: .opacity))
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: game.moves)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Next"))
            .accessibilityValue(Text(verbatim: KittenMergeLadder.name(game.nextLevel, catalog: model.catalog)))
        }
        .padding(.horizontal, 22)
        .frame(height: 72)
        .overlay(alignment: .bottom) {
            if let popup {
                KittenMergePopupView(popup: popup)
                    .id(popup.id)
                    .offset(y: 22)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .zIndex(2)
    }

    // MARK: - Tahta

    private func board(side: CGFloat) -> some View {
        let gap = side * 0.03
        let cell = (side - gap * CGFloat(KittenMergeGame.size + 1)) / CGFloat(KittenMergeGame.size)
        let center: (Int) -> CGPoint = { index in
            let row = index / KittenMergeGame.size
            let column = index % KittenMergeGame.size
            return CGPoint(x: gap + cell / 2 + CGFloat(column) * (cell + gap),
                           y: gap + cell / 2 + CGFloat(row) * (cell + gap))
        }
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: side * 0.06, style: .continuous)
                .fill(theme.isDark ? Color(hex: "#3A2C3F") : Color(hex: "#E9C9A6"))
                .overlay(
                    RoundedRectangle(cornerRadius: side * 0.06, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.08), lineWidth: 2)
                )
            // Minder yuvaları
            ForEach(0..<KittenMergeGame.cellCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: cell * 0.2, style: .continuous)
                    .fill(theme.isDark ? Color.white.opacity(0.06) : Color(hex: "#F6E2C8"))
                    .overlay(
                        Image(systemName: "pawprint.fill")
                            .font(.system(size: cell * 0.28))
                            .foregroundStyle(Color.black.opacity(theme.isDark ? 0.12 : 0.05))
                    )
                    .frame(width: cell, height: cell)
                    .position(center(index))
                    .onTapGesture { brush(at: index) }
            }
            ForEach(tiles) { tile in
                KittenMergeTileView(level: tile.level, size: cell)
                    .keyframeAnimator(initialValue: 1.0, trigger: tile.pop) { content, scale in
                        content.scaleEffect(scale)
                    } keyframes: { _ in
                        CubicKeyframe(1.22, duration: 0.08)
                        SpringKeyframe(1.0, duration: 0.22, spring: .bouncy)
                    }
                    .overlay {
                        if isBrushing {
                            RoundedRectangle(cornerRadius: cell * 0.2, style: .continuous)
                                .strokeBorder(Color.white, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                        }
                    }
                    .zIndex(tile.isLeaving ? 0 : 1)
                    .position(center(tile.index))
                    .transition(.asymmetric(insertion: .scale(scale: 0.15).combined(with: .opacity),
                                            removal: .scale(scale: 0.6).combined(with: .opacity)))
                    .onTapGesture { brush(at: tile.index) }
                    .allowsHitTesting(isBrushing)
            }
            ForEach(bursts) { burst in
                KittenMergeBurstView(burst: burst, cell: cell, reduceMotion: reduceMotion)
                    .position(center(burst.index))
                    .zIndex(3)
            }
            ForEach(floaters) { floater in
                KittenMergeFloaterView(floater: floater)
                    .position(center(floater.index))
                    .zIndex(4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Board"))
        .accessibilityValue(Text(verbatim: boardDescription))
        .accessibilityIdentifier("merge.board")
    }

    private var boardDescription: String {
        (0..<KittenMergeGame.size).map { row in
            (0..<KittenMergeGame.size).map { column in
                game[row, column].map { "\(KittenMergeGame.value(of: $0.level))" } ?? "–"
            }.joined(separator: " ")
        }.joined(separator: ", ")
    }

    // MARK: - Yardımcılar

    private var tools: some View {
        let undosLeft = max(0, undoLimit - undosUsed)
        let brushesLeft = max(0, brushLimit - game.brushesUsed)
        return HStack(spacing: 14) {
            KittenMergeToolButton(symbol: "arrow.uturn.backward", title: Text("Undo"), count: undosLeft,
                                  isActive: false, isEnabled: previous != nil && undosLeft > 0 && !isOver) {
                undo()
            }
            .accessibilityIdentifier("merge.undo")
            KittenMergeToolButton(symbol: "paintbrush.pointed.fill", title: Text("Brush"), count: brushesLeft,
                                  isActive: isBrushing, isEnabled: brushesLeft > 0 && !isOver
                                      && game.cells.compactMap { $0 }.count > 1) {
                Haptics.selection()
                withAnimation(.snappy) { isBrushing.toggle() }
            }
            .accessibilityIdentifier("merge.brush")
        }
        .overlay(alignment: .top) {
            if isBrushing {
                Text("Tap a tile to remove it")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.black.opacity(0.6)))
                    .fixedSize()
                    .offset(y: -34)
                    .transition(.opacity)
            }
        }
    }

    // MARK: - Hamle

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard max(abs(dx), abs(dy)) > 24 else { return }
                if abs(dx) > abs(dy) {
                    swipe(dx > 0 ? .right : .left)
                } else {
                    swipe(dy > 0 ? .down : .up)
                }
            }
    }

    private func swipe(_ direction: KittenMergeDirection) {
        guard !isOver, !isPaused, newCat == nil else { return }
        if isBrushing { withAnimation(.snappy) { isBrushing = false } }
        completePendingMove()
        var next = game
        guard let move = next.move(direction) else {
            bump(direction)
            return
        }
        previous = game
        game = next
        pendingMove = move
        let consumed = Set(move.merges.map(\.consumedID))
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.1)) {
            for slide in move.slides {
                guard let i = tiles.firstIndex(where: { $0.id == slide.id }) else { continue }
                tiles[i].index = slide.to
                tiles[i].isLeaving = consumed.contains(slide.id)
            }
        }
        if move.merges.isEmpty {
            audio.play(.mergeSlide)
            Haptics.selection()
        }
        completeTask = Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            completePendingMove()
        }
    }

    /// Kayma bitti: eşler kaybolur, kalan taşlar büyür, yeni taş gelir, efektler başlar.
    private func completePendingMove() {
        completeTask?.cancel()
        completeTask = nil
        guard let move = pendingMove else { return }
        pendingMove = nil
        let consumed = Set(move.merges.map(\.consumedID))
        var next = tiles.filter { !consumed.contains($0.id) }
        for item in move.merges {
            guard let i = next.firstIndex(where: { $0.id == item.survivorID }) else { continue }
            next[i].level = item.level
            next[i].pop += 1
        }
        // Kayma animasyonu yarıda kaldıysa da her taş yerinde olsun
        for i in next.indices { next[i].isLeaving = false }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { tiles = next }
        if let spawn = move.spawned {
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.62)) {
                tiles.append(KittenMergeDisplayTile(id: spawn.id, level: spawn.level, index: spawn.index))
            }
        }
        if !move.merges.isEmpty { celebrate(move) }
        let reached = merge.record(game: game, merges: move.merges.count)
        if let reached, reached >= 2 {
            newBadges += model.refreshBadges()
            audio.play(.mergeNewCat)
            Haptics.play(.solved)
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                newCat = reached
            }
        }
        if !shownNewBestBanner, startingBest > 0, game.score > startingBest {
            shownNewBestBanner = true
            isNewBest = true
            audio.play(.fanfare)
            showPopup(KittenMergePopup(kind: .newBest))
        }
        if game.isOver {
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                finish()
            }
        }
    }

    private func celebrate(_ move: KittenMergeMove) {
        let top = move.merges.map(\.level).max() ?? 0
        // Basamak yükseldikçe pop tizleşir; büyük kedilerde miyav da gelir
        audio.play(.mergePop, rate: 0.85 + Float(min(top, 12)) * 0.07)
        if top >= 6 { audio.play(top >= 9 ? .meow : .mew) }
        if top >= 5 || move.merges.count >= 2 {
            Haptics.play(.lineCompleted)
        } else {
            Haptics.selection()
        }
        if top >= 7, !reduceMotion { withAnimation(.default) { shake += 1 } }
        let new = move.merges.map { KittenMergeBurst(index: $0.index, level: $0.level) }
        bursts.append(contentsOf: new)
        if let best = move.merges.max(by: { $0.level < $1.level }) {
            let floater = KittenMergeFloater(index: best.index, points: move.points)
            floaters.append(floater)
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                floaters.removeAll { $0.id == floater.id }
            }
        }
        let ids = Set(new.map(\.id))
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            bursts.removeAll { ids.contains($0.id) }
        }
        if move.merges.count >= 2 {
            showPopup(KittenMergePopup(kind: .combo(move.merges.count)))
        }
    }

    /// Tahta değişmeyen kaydırma: tahta o yöne hafifçe itilip geri gelir.
    private func bump(_ direction: KittenMergeDirection) {
        guard !reduceMotion else { return }
        let amount: CGFloat = 7
        let offset: CGSize = switch direction {
        case .up: CGSize(width: 0, height: -amount)
        case .down: CGSize(width: 0, height: amount)
        case .left: CGSize(width: -amount, height: 0)
        case .right: CGSize(width: amount, height: 0)
        }
        withAnimation(.easeOut(duration: 0.07)) { nudge = offset }
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { nudge = .zero }
        }
    }

    private func undo() {
        guard let previous, undosUsed < undoLimit else { return }
        completePendingMove()
        undosUsed += 1
        audio.play(.erase)
        Haptics.selection()
        game = previous
        self.previous = nil
        withAnimation(.spring(response: 0.3)) { tiles = KittenMergeDisplayTile.tiles(of: previous) }
    }

    private func brush(at index: Int) {
        guard isBrushing, game.brushesUsed < brushLimit else { return }
        completePendingMove()
        var next = game
        guard let removed = next.brush(at: index) else { return }
        audio.play(.erase)
        Haptics.play(.lineCompleted)
        let burst = KittenMergeBurst(index: index, level: removed.level)
        bursts.append(burst)
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            bursts.removeAll { $0.id == burst.id }
        }
        previous = nil
        game = next
        withAnimation(.spring(response: 0.3)) {
            tiles.removeAll { $0.id == removed.id }
            isBrushing = false
        }
    }

    private func showPopup(_ value: KittenMergePopup) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { popup = value }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if popup?.id == value.id { withAnimation(.easeOut(duration: 0.3)) { popup = nil } }
        }
    }

    // MARK: - Oyun sonu

    private func finish() {
        guard !isOver else { return }
        audio.play(.failed)
        Haptics.play(.failed)
        withAnimation(.default) { shake += 1 }
        isNewBest = game.score > startingBest && game.score > 0
        merge.report(score: game.score)
        newBadges += model.refreshBadges()
        isOver = true
    }

    /// Oyun bitti: son hamleyi geri alıp devam (Premium'da ücretsiz, değilse reklamla).
    private func rescue() {
        if store.isPremium {
            continueAfterRescue()
        } else {
            Task {
                if await ads.watchRewardedAd() { continueAfterRescue() }
            }
        }
    }

    private func continueAfterRescue() {
        guard let previous else { return }
        audio.play(.card)
        game = previous
        self.previous = nil
        withAnimation(.spring(response: 0.35)) {
            tiles = KittenMergeDisplayTile.tiles(of: previous)
            isOver = false
        }
    }

    private func newGame() {
        merge.recordFinishedGame(score: game.score)
        newBadges += model.refreshBadges()
        isDiscarded = true
        ads.puzzleCompleted(isTutorial: false)
        ads.continueAfterPuzzle {
            router.replaceTop(with: .mergeGame(UUID().uuidString))
        }
    }

    private func leave() {
        if isOver {
            merge.recordFinishedGame(score: game.score)
            _ = model.refreshBadges()
            isDiscarded = true
            ads.puzzleCompleted(isTutorial: false)
            ads.continueAfterPuzzle { router.pop() }
        } else {
            router.pop()
        }
    }

    /// Çıkarken: süren oyun kaydedilir, biten oyun kayda geçer.
    private func saveProgress() {
        guard !isDiscarded else { return }
        completePendingMove()
        if isOver || game.isOver {
            merge.recordFinishedGame(score: game.score)
            _ = model.refreshBadges()
            isDiscarded = true
        } else if game.moves > 0 {
            merge.report(score: game.score)
            merge.saveGame(game)
            model.reportToGameCenter()
        }
    }

    // MARK: - Kartlar

    @ViewBuilder
    private var overlays: some View {
        if let level = newCat {
            KittenMergeNewCatOverlay(level: level, name: KittenMergeLadder.name(level, catalog: model.catalog)) {
                newCat = nil
            }
            .transition(.opacity.combined(with: .scale(scale: 0.9)))
        } else if isPaused && !isOver {
            ModePauseOverlay(
                onContinue: { isPaused = false },
                onRestart: {
                    isPaused = false
                    isDiscarded = true
                    merge.report(score: game.score)
                    merge.clearSavedGame()
                    router.replaceTop(with: .mergeGame(UUID().uuidString))
                },
                onMap: { router.pop() },
                leaveTitle: "Home",
                leaveIcon: "house.fill"
            )
            .transition(.opacity)
        } else if isOver {
            KittenMergeGameOverOverlay(
                score: game.score,
                best: max(merge.bestScore, game.score),
                topLevel: game.bestLevel,
                topName: KittenMergeLadder.name(game.bestLevel, catalog: model.catalog),
                isNewBest: isNewBest,
                newBadges: newBadges,
                canRescue: previous != nil,
                isPremium: store.isPremium,
                canWatchAd: ads.isRewardedReady,
                onRescue: rescue,
                onPlayAgain: newGame,
                onHome: leave
            )
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
        }
    }
}

/// Tahtada çizilen taş (kimliğiyle izlenir: kayma ve birleşme animasyonları için).
struct KittenMergeDisplayTile: Identifiable, Equatable {
    let id: Int
    var level: Int
    var index: Int
    /// Her birleşmede artar: "pop" animasyonunu tetikler.
    var pop = 0
    /// Eşinin üstüne kayıp kaybolacak taş (altta çizilir).
    var isLeaving = false

    static func tiles(of game: KittenMergeGame) -> [KittenMergeDisplayTile] {
        game.cells.enumerated().compactMap { index, tile in
            tile.map { KittenMergeDisplayTile(id: $0.id, level: $0.level, index: index) }
        }
    }
}

/// Alt kısımdaki yardımcı düğmesi: simge, ad ve kalan hak.
struct KittenMergeToolButton: View {
    @Environment(\.appTheme) private var theme
    let symbol: String
    let title: Text
    let count: Int
    let isActive: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.title3.weight(.bold))
                    .frame(width: 54, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isActive ? ModeStyle.merge.tint(theme) : theme.surface.opacity(0.95))
                    )
                    .foregroundStyle(isActive ? Color.white : ModeStyle.merge.tint(theme))
                    .overlay(alignment: .topTrailing) {
                        Text(verbatim: "\(count)")
                            .font(.caption2.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Circle().fill(count > 0 ? Color(hex: "#E5484D") : Color.gray))
                            .offset(x: 6, y: -6)
                    }
                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                title
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled || isActive ? 1 : 0.45)
    }
}

/// Birleşme efekti: genişleyen renkli halka ve dört yana saçılan küçük patiler.
struct KittenMergeBurst: Identifiable {
    let id = UUID()
    let index: Int
    let level: Int
    let start = Date()
}

struct KittenMergeBurstView: View {
    let burst: KittenMergeBurst
    let cell: CGFloat
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation) { context in
            let t = min(1, context.date.timeIntervalSince(burst.start) / 0.5)
            let tint = KittenMergeLadder.color(burst.level)
            let ease = 1 - pow(1 - t, 3)
            ZStack {
                Circle()
                    .stroke(tint.mix(.white, 0.3), lineWidth: cell * 0.08 * (1 - t) + 1)
                    .frame(width: cell * (0.8 + 0.7 * ease), height: cell * (0.8 + 0.7 * ease))
                    .opacity(1 - t)
                if !reduceMotion {
                    ForEach(0..<6, id: \.self) { i in
                        let angle = Double(i) / 6 * 2 * .pi + Double(burst.level)
                        Image(systemName: "pawprint.fill")
                            .font(.system(size: cell * 0.16))
                            .foregroundStyle(tint)
                            .rotationEffect(.radians(angle + .pi / 2))
                            .offset(x: cos(angle) * cell * 0.75 * ease, y: sin(angle) * cell * 0.75 * ease)
                            .opacity(1 - t)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Birleşmenin üstünden yukarı süzülen "+puan".
struct KittenMergeFloater: Identifiable {
    let id = UUID()
    let index: Int
    let points: Int
    let start = Date()
}

struct KittenMergeFloaterView: View {
    let floater: KittenMergeFloater

    var body: some View {
        TimelineView(.animation) { context in
            let t = min(1, context.date.timeIntervalSince(floater.start) / 0.85)
            Text(verbatim: "+\(floater.points)")
                .font(.system(size: 22, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                .scaleEffect(t < 0.15 ? 0.6 + t / 0.15 * 0.5 : 1.1 - (t - 0.15) * 0.15)
                .offset(y: -50 * t)
                .opacity(t < 0.7 ? 1 : 1 - (t - 0.7) / 0.3)
        }
        .allowsHitTesting(false)
    }
}

/// Kombo ve yeni rekor yazısı.
struct KittenMergePopup: Equatable {
    enum Kind: Equatable {
        case combo(Int)
        case newBest
    }

    let id = UUID()
    let kind: Kind
}

struct KittenMergePopupView: View {
    let popup: KittenMergePopup

    var body: some View {
        Group {
            switch popup.kind {
            case .newBest:
                Label("New Best!", systemImage: "crown.fill")
                    .foregroundStyle(Gold.foil)
            case .combo(let count):
                Text("\(count) merges!")
                    .foregroundStyle(Color(hex: "#C2477A"))
            }
        }
        .font(.headline.weight(.heavy))
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(Capsule().fill(.white.opacity(0.94)).shadow(color: .black.opacity(0.15), radius: 6, y: 3))
        .allowsHitTesting(false)
    }
}

/// İlk kez ulaşılan kedi: büyük portre, adı ve konfeti.
struct KittenMergeNewCatOverlay: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let level: Int
    let name: String
    let onDismiss: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
            if !reduceMotion {
                KittenMergeConfetti(level: level)
                    .allowsHitTesting(false)
            }
            VStack(spacing: 12) {
                Text("New Cat!")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                KittenMergeTileView(level: level, size: 150)
                    .rotationEffect(.degrees(appeared ? 0 : -12))
                    .scaleEffect(appeared ? 1 : 0.4)
                Text(verbatim: name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ModeStyle.merge.ink(theme))
                Text(verbatim: "\(KittenMergeGame.value(of: level))")
                    .font(.headline.weight(.heavy).monospacedDigit())
                    .foregroundStyle(theme.textSecondary)
                Button(action: onDismiss) {
                    Label("Keep Going", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("merge.newCat.continue")
            }
            .padding(24)
            .frame(maxWidth: 340)
            .card()
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { appeared = true }
        }
    }
}

/// Oyun bitti kartı: puan, ulaşılan en büyük kedi, yeni rozetler, son hamleyi geri alıp devam.
struct KittenMergeGameOverOverlay: View {
    @Environment(\.appTheme) private var theme
    let score: Int
    let best: Int
    let topLevel: Int
    let topName: String
    let isNewBest: Bool
    let newBadges: [Badge]
    let canRescue: Bool
    let isPremium: Bool
    let canWatchAd: Bool
    let onRescue: () -> Void
    let onPlayAgain: () -> Void
    let onHome: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 12) {
                    if isNewBest {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(Gold.foil)
                        Text("New Best!")
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(theme.textPrimary)
                    } else {
                        Text("No Moves Left")
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(theme.textPrimary)
                    }
                    Text(verbatim: "\(score)")
                        .font(.system(size: 50, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(ModeStyle.merge.ink(theme))
                    HStack(spacing: 6) {
                        Image(systemName: "crown.fill").foregroundStyle(Gold.mid)
                        Text("Best Score")
                        Text(verbatim: "\(best)")
                            .monospacedDigit()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                    HStack(spacing: 10) {
                        KittenMergeTileView(level: topLevel, size: 52)
                        Text(verbatim: topName)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(theme.textPrimary)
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
                        if canRescue {
                            Button(action: onRescue) {
                                Label(isPremium ? LocalizedStringKey("Undo Last Move") : LocalizedStringKey("Undo Last Move (Video)"),
                                      systemImage: isPremium ? "arrow.uturn.backward" : "play.rectangle.fill")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(!isPremium && !canWatchAd)
                            .accessibilityIdentifier("merge.rescue")
                            Button(action: onPlayAgain) {
                                Label("Play Again", systemImage: "arrow.counterclockwise")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .accessibilityIdentifier("merge.playAgain")
                        } else {
                            Button(action: onPlayAgain) {
                                Label("Play Again", systemImage: "arrow.counterclockwise")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .accessibilityIdentifier("merge.playAgain")
                        }
                        Button(action: onHome) {
                            Label("Home", systemImage: "house.fill")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityIdentifier("merge.home")
                    }
                    .padding(.top, 4)
                }
                .padding(24)
                .frame(maxWidth: 380)
                .card()
                .padding(.horizontal, 24)
                .padding(.vertical, 40)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// İlk oyunda: tahtada sağa sola kayan pati ve "Kaydır" yazısı (dokunmayı engellemez).
@MainActor
struct KittenMergeSwipeHint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        VStack(spacing: 14) {
            Text("Swipe to move the tiles")
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(.black.opacity(0.55)))
            PawPointer(bobs: false)
                .offset(x: -60 + 120 * progress)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).delay(0.3).repeatForever(autoreverses: true)) { progress = 1 }
        }
    }
}

/// Yeni kedi kutlamasının konfetisi: ortadan dışa saçılıp düşen renkli kâğıtlar ve patiler.
struct KittenMergeConfetti: View {
    let level: Int
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { context in
            let t = min(1, context.date.timeIntervalSince(start) / 1.6)
            Canvas { canvas, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2 - 60)
                let colors = [KittenMergeLadder.color(level), Gold.bright, Color(hex: "#F27EC0"), Color(hex: "#3D9BE9"),
                              Color(hex: "#4CC38A")]
                for i in 0..<36 {
                    let seed = Double(i) * 12.9898
                    let angle = Double(i) / 36 * 2 * .pi + sin(seed) * 0.3
                    let speed = 170 + 90 * abs(sin(seed * 1.7))
                    let x = center.x + cos(angle) * speed * t
                    let y = center.y + sin(angle) * speed * t + 260 * t * t
                    let spin = Angle.radians(t * 9 + seed)
                    var piece = canvas
                    piece.opacity = 1 - pow(t, 2)
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: spin)
                    let rect = CGRect(x: -5, y: -3, width: 10, height: 6)
                    piece.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(colors[i % colors.count]))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
