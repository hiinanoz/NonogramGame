import NonogramKit
import SwiftUI

/// Kedi Şifresi oyun ekranı. Üstte kapalı kutular (şifre), ortada tahmin rafları, altta kedi
/// seçici, "Kutu Aç" ve "Öneri" ipuçları ve Dene düğmesi.
///
/// Kedi seçiciden dokunulan kedi sıradaki boş kutuya zıplar. Dolu kutuya dokunmak kediyi çıkarır.
/// Seçicide bir kediye uzun basınca "bu yok" notu düşülür (gri ve çarpılı). Dene'ye basınca
/// patiler sırayla basılır. Çözülünce kutuların kapakları sırayla açılır.
@MainActor
struct CatCodeGameScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(AudioManager.self) private var audio
    @Environment(AdCoordinator.self) private var ads
    @Environment(StoreManager.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Günlük şifrede `nil`.
    let levelNumber: Int?
    let day: Int?

    @State private var game: CatCodeGame
    @State private var current: [Int?]
    @State private var crossed: Set<Int> = []
    /// Patileri sırayla basılan satır ve basılmış pati sayısı.
    @State private var stampingRow: Int?
    @State private var stampedPaws = 0
    @State private var openedBoxes = 0
    @State private var bumpRow = 0
    @State private var result: CatCodeStatus?
    @State private var newBadges: [Badge] = []
    @State private var isPaused = false
    @State private var isShowingRules = false
    @State private var freeBoxUsed = false
    @State private var isThinking = false
    @State private var usedSuggestion = false
    @State private var extraUsed = false
    @State private var confetti: Date?
    @State private var lastPlaced: Int?

    static let extraGuesses = 3

    init(levelNumber: Int?, day: Int?, saved: CatCodeGame?) {
        self.levelNumber = levelNumber
        self.day = day
        let game = saved ?? (day.map { CatCodeCatalog.daily(dayNumber: $0) } ?? CatCodeCatalog.game(level: levelNumber ?? 1))
        _game = State(initialValue: game)
        _current = State(initialValue: Array(repeating: nil, count: game.rules.slots))
        _freeBoxUsed = State(initialValue: game.hintsUsed > 0)
    }

    private var code: CatCodeModel { model.code }
    private func catName(_ index: Int) -> String { CatCodeBreed.name(index, catalog: model.catalog) }
    private var rules: CatCodeRules { game.rules }
    private var isDaily: Bool { day != nil }
    private var tint: Color { ModeStyle.code.tint(theme) }

    var body: some View {
        VStack(spacing: 10) {
            topBar
            secretRow
            board
            picker
            actions
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: ModeStyle.code.backgroundColors(theme), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .overlay { ConfettiView(start: confetti).allowsHitTesting(false).ignoresSafeArea() }
        .overlay { overlays }
        .animation(.spring(response: 0.35), value: result)
        .animation(.spring(response: 0.3), value: isPaused)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if !code.hasSeenRules, game.guesses.isEmpty { isShowingRules = true }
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
                .accessibilityIdentifier("code.back")
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if let levelNumber {
                        Text("Level \(levelNumber)")
                    } else {
                        Text("Daily Code")
                    }
                }
                .font(.headline.weight(.heavy))
                .foregroundStyle(theme.textPrimary)
                Text(rules.repeats ? "Cats can repeat" : "Every cat is different")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
            }
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "pawprint.fill")
                Text(verbatim: "\(game.guessesLeft)")
                    .contentTransition(.numericText(value: Double(game.guessesLeft)))
            }
            .font(.headline.weight(.heavy).monospacedDigit())
            .foregroundStyle(game.guessesLeft <= 2 ? Color(hex: "#E0703C") : theme.textPrimary)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Capsule().fill(theme.surface.opacity(0.95)))
            .animation(.snappy, value: game.guessesLeft)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Guesses left"))
            .accessibilityValue(Text(verbatim: "\(game.guessesLeft)"))
            .accessibilityIdentifier("code.guessesLeft")
            ModePauseButton {
                guard result == nil else { return }
                Haptics.selection()
                isPaused = true
            }
            .accessibilityIdentifier("code.pause")
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    /// Şifre: kapalı kutular. İpucuyla açılan kutuda kedi görünür; çözülünce hepsi sırayla açılır.
    private var secretRow: some View {
        HStack(spacing: 8) {
            ForEach(0..<rules.slots, id: \.self) { slot in
                let open = slot < openedBoxes || result == .lost
                let shownCat: Int? = open ? game.code[slot] : game.revealed[slot]
                CatCodeBox(cat: shownCat, size: boxSize * 1.1, lidOpen: shownCat != nil)
                    .animation(.spring(response: 0.4, dampingFraction: 0.55), value: shownCat)
                    .accessibilityLabel(shownCat.map { Text(verbatim: catName($0)) } ?? Text("Closed box"))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#C89466"), Color(hex: "#A87146")], startPoint: .top, endPoint: .bottom))
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(hex: "#7A4E2C").opacity(0.5), lineWidth: 2))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("code.secret")
    }

    private var boxSize: CGFloat { rules.slots >= 5 ? 44 : 50 }

    // MARK: - Tahminler

    private var board: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(game.guesses.enumerated()), id: \.offset) { index, guess in
                        guessRow(index: index, guess: guess)
                            .id(index)
                    }
                    if result == nil, game.status == .playing {
                        currentRow
                            .id("current")
                    }
                    ForEach(0..<max(0, game.guessesLeft - 1), id: \.self) { index in
                        emptyRow.opacity(max(0.15, 0.5 - Double(index) * 0.08))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .onChange(of: game.guesses.count) { _, _ in
                withAnimation { proxy.scrollTo("current", anchor: .center) }
            }
            .onAppear { proxy.scrollTo("current", anchor: .center) }
        }
    }

    private func shelf<Content: View>(highlight: Bool = false, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) { content() }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.surface.opacity(highlight ? 0.98 : 0.8))
            )
            .overlay(alignment: .bottom) {
                // Rafın ahşap kenarı
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(hex: "#B98455").opacity(0.7))
                    .frame(height: 5)
                    .padding(.horizontal, 6)
                    .offset(y: 2)
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(highlight ? tint : .clear, lineWidth: 2))
    }

    private func guessRow(index: Int, guess: [Int]) -> some View {
        let marks = CatCodeGame.marks(guess: guess, code: game.code)
        let feedback = game.feedbacks[index]
        let visiblePaws = stampingRow == index ? stampedPaws : Int.max
        let isWinRow = feedback.exact == rules.slots
        return shelf {
            Text(verbatim: "\(index + 1)")
                .font(.caption.weight(.heavy).monospacedDigit())
                .foregroundStyle(theme.textSecondary)
                .frame(width: 18)
            HStack(spacing: 6) {
                ForEach(0..<guess.count, id: \.self) { slot in
                    VStack(spacing: 2) {
                        CatCodeSlot(cat: guess[slot], size: boxSize)
                        if rules.positional {
                            CatCodePaw(mark: slot < visiblePaws ? marks[slot] : .absent, size: 14)
                                .opacity(slot < visiblePaws ? 1 : 0.15)
                                .scaleEffect(slot < visiblePaws ? 1 : 0.4)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            if !rules.positional {
                CatCodePawCluster(feedback: feedback, slots: rules.slots, visible: visiblePaws)
            }
        }
        .opacity(isWinRow || feedback.exact + feedback.present > 0 ? 1 : 0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Guess \(index + 1)"))
        .accessibilityValue(Text("\(feedback.exact) gold paws, \(feedback.present) silver paws"))
    }

    private var currentRow: some View {
        shelf(highlight: true) {
            Text(verbatim: "\(game.guesses.count + 1)")
                .font(.caption.weight(.heavy).monospacedDigit())
                .foregroundStyle(tint)
                .frame(width: 18)
            HStack(spacing: 6) {
                ForEach(0..<rules.slots, id: \.self) { slot in
                    Button {
                        guard current[slot] != nil else { return }
                        Haptics.selection()
                        audio.play(.erase)
                        withAnimation(.spring(response: 0.25)) { current[slot] = nil }
                    } label: {
                        VStack(spacing: 2) {
                            CatCodeSlot(cat: current[slot], size: boxSize, known: game.revealed[slot], isNext: slot == nextEmptySlot)
                                .keyframeAnimator(initialValue: 1.0, trigger: lastPlaced == slot ? current[slot] : nil) { content, scale in
                                    content.scaleEffect(scale)
                                } keyframes: { _ in
                                    KeyframeTrack {
                                        CubicKeyframe(1.18, duration: 0.09)
                                        SpringKeyframe(1.0, duration: 0.25, spring: .bouncy)
                                    }
                                }
                            if rules.positional {
                                CatCodePaw(mark: .absent, size: 14).opacity(0.15)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(current[slot].map { Text(verbatim: catName($0)) } ?? Text("Empty box"))
                    .accessibilityHint(Text("Double-tap to remove"))
                    .accessibilityIdentifier("code.slot.\(slot)")
                }
            }
            Spacer(minLength: 0)
            if !rules.positional {
                CatCodePawCluster(feedback: CatCodeFeedback(exact: 0, present: 0), slots: rules.slots, visible: 0)
                    .opacity(0.4)
            }
        }
        .modifier(CatBlockShake(amount: CGFloat(bumpRow)))
    }

    private var emptyRow: some View {
        shelf {
            Color.clear.frame(width: 18)
            HStack(spacing: 6) {
                ForEach(0..<rules.slots, id: \.self) { _ in
                    CatCodeSlot(cat: nil, size: boxSize)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
    }

    private var nextEmptySlot: Int? { current.firstIndex(where: { $0 == nil }) }

    // MARK: - Kedi seçici

    private var picker: some View {
        let columns = rules.cats > 6 ? 4 : (rules.cats == 4 ? 4 : 3)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(0..<rules.cats, id: \.self) { cat in
                let used = !rules.repeats && current.contains(cat)
                Button {
                    place(cat)
                } label: {
                    VStack(spacing: 2) {
                        CatCodeCatFace(index: cat, crossed: crossed.contains(cat))
                            .frame(width: 40, height: 40)
                        Text(verbatim: catName(cat))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.surface.opacity(used ? 0.45 : 0.95)))
                    .opacity(used ? 0.45 : 1)
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(used || result != nil)
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in toggleNote(cat) })
                .accessibilityLabel(Text(verbatim: catName(cat)))
                .accessibilityValue(crossed.contains(cat) ? Text("Marked as not in the code") : Text(verbatim: ""))
                .accessibilityAction(named: Text("Mark as not in the code")) { toggleNote(cat) }
                .accessibilityIdentifier("code.cat.\(cat)")
            }
        }
        .padding(.horizontal, 14)
    }

    // MARK: - Düğmeler

    private var actions: some View {
        HStack(spacing: 10) {
            hintButton(symbol: "key.fill", title: Text("Open Box"), badge: freeBoxUsed && !store.isPremium ? "play.rectangle.fill" : nil,
                       identifier: "code.hint.box", action: openBox)
                .disabled(result != nil || !canOpenBox)
            hintButton(symbol: isThinking ? "hourglass" : "lightbulb.fill", title: Text("Suggest"),
                       badge: store.isPremium ? nil : "play.rectangle.fill", identifier: "code.hint.suggest", action: suggest)
                .disabled(result != nil || isThinking)
            Button(action: submit) {
                HStack(spacing: 8) {
                    Image(systemName: "pawprint.fill")
                    Text("Check")
                }
                .font(.title3.weight(.heavy))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#B48CF0"), Color(hex: "#7E57C9")], startPoint: .top, endPoint: .bottom)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 2))
                .shadow(color: Color(hex: "#5B3BA0").opacity(0.35), radius: 6, y: 3)
                .opacity(isComplete ? 1 : 0.55)
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(result != nil || stampingRow != nil)
            .accessibilityIdentifier("code.check")
        }
        .padding(.horizontal, 14)
    }

    private func hintButton(symbol: String, title: Text, badge: String?, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.title3.weight(.bold))
                title.font(.caption2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(tint)
            .frame(width: 66, height: 54)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.surface.opacity(0.95)))
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Image(systemName: badge)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Circle().fill(Color(hex: "#E0703C")))
                        .offset(x: 5, y: -5)
                }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier(identifier)
    }

    private var isComplete: Bool { current.allSatisfy { $0 != nil } }

    // MARK: - Eylemler

    private func place(_ cat: Int) {
        guard result == nil, stampingRow == nil else { return }
        guard let slot = nextEmptySlot else {
            withAnimation(.default) { bumpRow += 1 }
            Haptics.play(.mistake)
            return
        }
        Haptics.selection()
        audio.play(.codePlace, rate: 0.9 + Float(slot) * 0.06)
        lastPlaced = slot
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { current[slot] = cat }
    }

    private func toggleNote(_ cat: Int) {
        guard result == nil else { return }
        Haptics.play(.lineCompleted)
        audio.play(.cross)
        var notes = crossed
        if notes.contains(cat) {
            notes.remove(cat)
        } else {
            notes.insert(cat)
        }
        withAnimation(.snappy) { crossed = notes }
    }

    private func submit() {
        guard result == nil, stampingRow == nil else { return }
        let guess = current.compactMap { $0 }
        guard guess.count == rules.slots, game.isValid(guess) else {
            withAnimation(.default) { bumpRow += 1 }
            Haptics.play(.mistake)
            audio.play(.mistake)
            return
        }
        guard let feedback = game.submit(guess) else { return }
        let row = game.guesses.count - 1
        current = Array(repeating: nil, count: rules.slots)
        lastPlaced = nil
        stampingRow = row
        stampedPaws = 0
        Task { await stamp(row: row, feedback: feedback) }
    }

    /// Patiler 0,12 sn arayla, "pıt" sesiyle basılır; sonra kazanma/kaybetme işlenir.
    private func stamp(row: Int, feedback: CatCodeFeedback) async {
        let steps = rules.slots
        let marks = CatCodeGame.marks(guess: game.guesses[row], code: game.code)
        for step in 0..<steps {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.04 : 0.12))
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { stampedPaws = step + 1 }
            let mark: CatCodeMark = rules.positional ? marks[step]
                : (step < feedback.exact ? .exact : (step < feedback.exact + feedback.present ? .present : .absent))
            if mark != .absent {
                audio.play(.codePaw, rate: mark == .exact ? 1.15 : 0.95)
                Haptics.play(.lineCompleted)
            }
        }
        try? await Task.sleep(for: .seconds(0.15))
        stampingRow = nil
        fillRevealed()
        switch game.status {
        case .won: await win()
        case .lost: lose()
        case .playing:
            if feedback.exact == 0 && feedback.present == 0 { audio.play(.catWrong) }
            saveProgress()
        }
    }

    private func win() async {
        code.recordWin(game: game, day: day, usedSuggestion: usedSuggestion)
        code.clearSavedGame()
        newBadges = model.refreshBadges()
        ads.puzzleCompleted(isTutorial: (levelNumber ?? 99) <= 3)
        Haptics.play(.solved)
        for slot in 0..<rules.slots {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.05 : 0.22))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { openedBoxes = slot + 1 }
            audio.play(.codeOpen, rate: 0.9 + Float(slot) * 0.08)
        }
        audio.play(.meow2)
        if !reduceMotion { confetti = Date() }
        try? await Task.sleep(for: .seconds(0.7))
        audio.play(.fanfare)
        result = .won
    }

    private func lose() {
        code.clearSavedGame()
        _ = model.refreshBadges()
        audio.play(.failed)
        Haptics.play(.failed)
        withAnimation(.spring(response: 0.4)) { openedBoxes = rules.slots }
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            result = .lost
        }
    }

    /// Açılmış kutuların kedisi boş tahmine hazır yerleşir.
    private func fillRevealed() {
        for (slot, cat) in game.revealed where current[slot] == nil {
            if !rules.repeats, current.contains(cat) { continue }
            current[slot] = cat
        }
    }

    private var canOpenBox: Bool {
        game.revealed.count < rules.slots - 1
    }

    private func openBox() {
        let apply = {
            guard let slot = game.revealBox() else { return }
            freeBoxUsed = true
            audio.play(.codeOpen)
            Haptics.play(.lineCompleted)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                // Seçicideki bu kedinin notu silinir ve tahmine yerleşir.
                let cat = game.code[slot]
                crossed.remove(cat)
                if !rules.repeats, let other = current.firstIndex(of: cat) { current[other] = nil }
                current[slot] = cat
            }
            saveProgress()
        }
        if !freeBoxUsed || store.isPremium {
            apply()
        } else {
            Task { if await ads.watchRewardedAd() { apply() } }
        }
    }

    /// Öneri: kalan olasılıkları en çok daraltan tahmin (minimax), arka planda hesaplanır.
    private func suggest() {
        let run = {
            isThinking = true
            let snapshot = game
            Task {
                let guess = await Task.detached(priority: .userInitiated) { snapshot.bestGuess() }.value
                isThinking = false
                guard let guess, result == nil else { return }
                usedSuggestion = true
                audio.play(.catHint)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    current = guess.map { Optional($0) }
                }
            }
        }
        if store.isPremium {
            run()
        } else {
            Task { if await ads.watchRewardedAd() { run() } }
        }
    }

    private func addGuesses() {
        let apply = {
            game.addGuesses(Self.extraGuesses)
            guard game.status == .playing else { return }
            extraUsed = true
            openedBoxes = 0
            result = nil
            fillRevealed()
        }
        if store.isPremium {
            apply()
        } else {
            Task { if await ads.watchRewardedAd() { apply() } }
        }
    }

    private func restart() {
        code.clearSavedGame()
        let fresh = isDaily ? CatCodeCatalog.daily(dayNumber: day ?? 0) : CatCodeCatalog.game(level: levelNumber ?? 1)
        game = fresh
        current = Array(repeating: nil, count: fresh.rules.slots)
        crossed = []
        openedBoxes = 0
        extraUsed = false
        usedSuggestion = false
        freeBoxUsed = false
        result = nil
    }

    private func saveProgress() {
        if result != nil || game.status != .playing {
            if code.savedGame?.level == game.levelNumber && code.savedGame?.day == day { code.clearSavedGame() }
        } else if !game.guesses.isEmpty || game.hintsUsed > 0 {
            code.saveGame(game, day: day)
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
            CatCodeRulesOverlay(positional: rules.positional) {
                code.markRulesSeen()
                withAnimation { isShowingRules = false }
            }
            .transition(.opacity)
        } else if let result {
            CatCodeResultOverlay(
                title: isDaily ? Text(result == .won ? "Daily Code Cracked!" : "So close!")
                    : Text(result == .won ? "Level \(levelNumber ?? 0) Complete!" : "So close!"),
                won: result == .won, stars: isDaily ? 0 : game.stars, guesses: game.guesses.count,
                secret: game.code, streak: isDaily ? code.dailyStreak : nil, newBadges: newBadges,
                hasNext: !isDaily && (levelNumber ?? 0) < CatCodeCatalog.levelCount,
                canAddGuesses: result == .lost && !extraUsed,
                isPremium: store.isPremium, canWatchAd: ads.isRewardedReady,
                onAddGuesses: addGuesses,
                onNext: { leave(to: .codeGame(level: (levelNumber ?? 0) + 1)) },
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

// MARK: - Parçalar

/// Ahşap kutu: kapalıyken kapağında soru işareti, açıkken içinden kedi başını çıkarır.
struct CatCodeBox: View {
    let cat: Int?
    let size: CGFloat
    var lidOpen = true

    var body: some View {
        ZStack(alignment: .bottom) {
            // Gövde
            RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#E7B680"), Color(hex: "#C98D55")], startPoint: .top, endPoint: .bottom))
                .frame(width: size, height: size * 0.62)
                .overlay(
                    VStack(spacing: size * 0.12) {
                        Rectangle().fill(Color(hex: "#A86E3C").opacity(0.45)).frame(height: max(1, size * 0.03))
                        Rectangle().fill(Color(hex: "#A86E3C").opacity(0.45)).frame(height: max(1, size * 0.03))
                    }
                    .padding(.horizontal, size * 0.08)
                )
                .overlay(RoundedRectangle(cornerRadius: size * 0.14, style: .continuous).strokeBorder(Color(hex: "#7A4E2C"), lineWidth: max(1, size * 0.04)))
            if let cat, lidOpen {
                CatCodeCatFace(index: cat)
                    .frame(width: size * 0.78, height: size * 0.78)
                    .offset(y: -size * 0.42)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(-1)
            }
            // Kapak
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#F0C691"), Color(hex: "#D49A5F")], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 1.06, height: size * 0.22)
                .overlay(RoundedRectangle(cornerRadius: size * 0.1, style: .continuous).strokeBorder(Color(hex: "#7A4E2C"), lineWidth: max(1, size * 0.04)))
                .overlay {
                    if cat == nil || !lidOpen {
                        Text(verbatim: "?")
                            .font(.system(size: size * 0.2, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: "#7A4E2C"))
                    }
                }
                .rotationEffect(.degrees(cat != nil && lidOpen ? -24 : 0), anchor: .bottomLeading)
                .offset(x: cat != nil && lidOpen ? -size * 0.1 : 0, y: cat != nil && lidOpen ? -size * 0.72 : -size * 0.56)
        }
        .frame(width: size * 1.06, height: size * 1.02, alignment: .bottom)
    }
}

/// Tahmin rafındaki yuva: boşken minder, doluyken kedi yüzü.
struct CatCodeSlot: View {
    let cat: Int?
    let size: CGFloat
    var known: Int? = nil
    var isNext = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: "#EADFD2").opacity(cat == nil ? 0.9 : 0.4))
                .overlay(Circle().strokeBorder(isNext ? Color(hex: "#9B72DB") : Color(hex: "#CBB9A6"), style: StrokeStyle(lineWidth: isNext ? 2.5 : 1.5, dash: isNext ? [4, 3] : [])))
            if let cat {
                CatCodeCatFace(index: cat)
                    .padding(size * 0.06)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
            } else if let known {
                CatCodeCatFace(index: known).padding(size * 0.12).opacity(0.3)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Altın (doğru kutu), gümüş (başka kutuda) ya da boş pati.
struct CatCodePaw: View {
    let mark: CatCodeMark
    let size: CGFloat

    var body: some View {
        Image(systemName: mark == .absent ? "pawprint" : "pawprint.fill")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(style)
            .shadow(color: mark == .exact ? Gold.mid.opacity(0.6) : .clear, radius: 2)
            .frame(width: size * 1.2, height: size * 1.2)
    }

    private var style: AnyShapeStyle {
        switch mark {
        case .exact: AnyShapeStyle(Gold.foil)
        case .present: AnyShapeStyle(LinearGradient(colors: [Color(hex: "#F1F3F7"), Color(hex: "#A5ACBA")], startPoint: .top, endPoint: .bottom))
        case .absent: AnyShapeStyle(Color.gray.opacity(0.35))
        }
    }
}

/// Klasik geri bildirim: önce altın, sonra gümüş patiler, iki sıra halinde.
struct CatCodePawCluster: View {
    let feedback: CatCodeFeedback
    let slots: Int
    let visible: Int

    var body: some View {
        let perRow = (slots + 1) / 2
        VStack(spacing: 2) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<perRow, id: \.self) { column in
                        let index = row * perRow + column
                        if index < slots {
                            let mark: CatCodeMark = index < feedback.exact ? .exact
                                : (index < feedback.exact + feedback.present ? .present : .absent)
                            CatCodePaw(mark: index < visible ? mark : .absent, size: 13)
                                .scaleEffect(index < visible ? 1 : 0.5)
                                .opacity(index < visible ? 1 : 0.2)
                        }
                    }
                }
            }
        }
        .frame(width: CGFloat(perRow) * 17)
    }
}

/// Kurallar: ilk açılışta.
struct CatCodeRulesOverlay: View {
    @Environment(\.appTheme) private var theme
    let positional: Bool
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text("How to Play")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                    .frame(maxWidth: .infinity)
                rule(AnyView(CatCodeBox(cat: nil, size: 40)), Text("Cats are hiding in the boxes. Guess which cat is in each box."))
                rule(AnyView(CatCodePaw(mark: .exact, size: 26)), Text("Gold paw: right cat, right box."))
                rule(AnyView(CatCodePaw(mark: .present, size: 26)), Text("Silver paw: this cat is hiding in another box."))
                rule(AnyView(CatCodeCatFace(index: 1, crossed: true).frame(width: 40, height: 40)),
                     Text("Long-press a cat to mark it as not in the code."))
                if !positional {
                    Text("From now on, the paws don't say which box they belong to!")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.textSecondary)
                }
                Button(action: onClose) {
                    Text("Let's Go!")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#B48CF0"), Color(hex: "#7E57C9")], startPoint: .top, endPoint: .bottom)))
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("code.rules.close")
            }
            .padding(20)
            .frame(maxWidth: 360)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(theme.surface))
            .padding(20)
        }
    }

    private func rule(_ icon: AnyView, _ text: Text) -> some View {
        HStack(spacing: 12) {
            icon.frame(width: 56)
            text
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Sonuç: kazanınca yıldızlar ve tahmin sayısı; kaybedince şifre açılır, +3 tahmin ya da tekrar.
struct CatCodeResultOverlay: View {
    @Environment(\.appTheme) private var theme
    let title: Text
    let won: Bool
    let stars: Int
    let guesses: Int
    let secret: [Int]
    let streak: Int?
    let newBadges: [Badge]
    let hasNext: Bool
    let canAddGuesses: Bool
    let isPremium: Bool
    let canWatchAd: Bool
    let onAddGuesses: () -> Void
    let onNext: () -> Void
    let onRetry: () -> Void
    let onMap: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                title
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                if won && stars > 0 {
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
                    ForEach(Array(secret.enumerated()), id: \.offset) { _, cat in
                        CatCodeBox(cat: cat, size: 40)
                    }
                }
                Text(won ? "Cracked in \(guesses) guesses" : "This was the code")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                if let streak, won {
                    Label {
                        Text("\(streak)-day streak")
                    } icon: {
                        Image(systemName: "flame.fill")
                    }
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(Color(hex: "#E0703C"))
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
                        primary(Text("Next Level"), action: onNext).accessibilityIdentifier("code.result.next")
                    }
                    if !won && canAddGuesses {
                        primary(isPremium ? Text("+\(CatCodeGameScreen.extraGuesses) Guesses") : Text("+\(CatCodeGameScreen.extraGuesses) Guesses (Video)"),
                                action: onAddGuesses)
                            .disabled(!isPremium && !canWatchAd)
                            .accessibilityIdentifier("code.result.more")
                    }
                    if !won {
                        primary(Text("Try Again"), action: onRetry).accessibilityIdentifier("code.result.retry")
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
                    .accessibilityIdentifier("code.result.map")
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
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#B48CF0"), Color(hex: "#7E57C9")], startPoint: .top, endPoint: .bottom)))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
