import NonogramKit
import SwiftUI

/// Yavru Birleştir açılış sayfası: en yüksek puan, ulaşılan en büyük kedi, kedi merdiveni
/// (açılanlar renkli, açılmayanlar gölge), kısa kurallar ve başla / devam et.
@MainActor
struct KittenMergeHubView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.appTheme) private var theme

    var body: some View {
        let merge = model.merge
        let style = ModeStyle.merge
        ScrollView {
            VStack(spacing: 16) {
                KittenMergeHubArt(highest: merge.highestLevel)
                    .frame(height: 120)
                    .padding(.top, 4)
                HStack(spacing: 12) {
                    stat(symbol: "crown.fill", value: "\(merge.bestScore)", title: Text("Best Score"))
                        .accessibilityIdentifier("merge.best")
                    stat(symbol: "cat.fill", value: "\(KittenMergeGame.value(of: merge.highestLevel))",
                         title: Text(verbatim: KittenMergeLadder.name(merge.highestLevel, catalog: model.catalog)))
                }
                ladder(highest: merge.highestLevel)
                VStack(alignment: .leading, spacing: 10) {
                    rule("hand.draw.fill", Text("Swipe to slide every tile."))
                    rule("plus.circle.fill", Text("Two matching cats merge into a bigger cat."))
                    rule("eye.fill", Text("The next tile is shown at the top. Plan ahead!"))
                    rule("crown.fill", Text("Reach the Maine Coon (2048) and keep going for a high score."))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(theme.surface.opacity(0.9)))
                VStack(spacing: 10) {
                    if merge.savedGame != nil {
                        Button {
                            router.push(.mergeGame(UUID().uuidString))
                        } label: {
                            Label("Continue", systemImage: "play.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("merge.continue")
                        Button(action: startNew) {
                            Label("New Game", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityIdentifier("merge.start")
                    } else {
                        Button(action: startNew) {
                            Label("Start", systemImage: "play.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("merge.start")
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: style.backgroundColors(theme), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                BirdSortRoundButton(symbol: "chevron.left") { router.pop() }
                    .accessibilityLabel(Text("Back"))
                    .accessibilityIdentifier("merge.hub.back")
            }
            ToolbarItem(placement: .principal) {
                BirdSortTitleCapsule(title: Text("Kitten Merge"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                BirdSortRoundButton(symbol: "rosette") { router.push(.badges(.merge)) }
                    .accessibilityLabel(Text("My Badges"))
                    .accessibilityIdentifier("merge.hub.badges")
            }
        }
    }

    private func startNew() {
        // Yarıda kalan oyun bırakılır (puanı en yüksek puana sayılmıştı)
        model.merge.clearSavedGame()
        router.push(.mergeGame(UUID().uuidString))
    }

    private func stat(symbol: String, value: String, title: Text) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: symbol).foregroundStyle(Gold.mid)
                Text(verbatim: value).monospacedDigit()
            }
            .font(.system(size: 26, weight: .heavy, design: .rounded))
            .foregroundStyle(theme.textPrimary)
            title
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(theme.surface.opacity(0.9)))
        .accessibilityElement(children: .combine)
    }

    /// Kedi merdiveni: ulaşılan basamaklar renkli, sıradaki soru işaretli gölge.
    private func ladder(highest: Int) -> some View {
        let shown = min(KittenMergeGame.maxLevel, max(highest + 2, KittenMergeGame.goalLevel))
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(0...shown, id: \.self) { level in
                    ZStack {
                        KittenMergeTileView(level: level, size: 46)
                            .saturation(level <= highest ? 1 : 0)
                            .opacity(level <= highest ? 1 : 0.35)
                        if level > highest {
                            Image(systemName: "questionmark")
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(.white)
                                .shadow(radius: 2)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
        .accessibilityHidden(true)
    }

    private func rule(_ symbol: String, _ text: Text) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.body.weight(.bold))
                .foregroundStyle(ModeStyle.merge.tint(theme))
                .frame(width: 24)
            text
                .font(.subheadline)
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Sayfa üstündeki çizim: üç taş yan yana, ortadaki ulaşılan en büyük kedi; hafifçe zıplar.
struct KittenMergeHubArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let highest: Int
    @State private var bounce = false

    var body: some View {
        let top = max(highest, 2)
        HStack(alignment: .bottom, spacing: 10) {
            KittenMergeTileView(level: top - 1, size: 70)
                .rotationEffect(.degrees(-8))
                .offset(y: bounce ? -4 : 0)
            Image(systemName: "plus")
                .font(.title2.weight(.heavy))
                .foregroundStyle(.secondary)
                .padding(.bottom, 26)
            KittenMergeTileView(level: top - 1, size: 70)
                .rotationEffect(.degrees(8))
                .offset(y: bounce ? 0 : -4)
            Image(systemName: "arrow.right")
                .font(.title2.weight(.heavy))
                .foregroundStyle(.secondary)
                .padding(.bottom, 26)
            KittenMergeTileView(level: top, size: 96)
                .scaleEffect(bounce ? 1.04 : 1)
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { bounce = true }
        }
    }
}

/// Ana sayfa kartının çizimi: iki yavru birleşip kediye dönüşür.
struct KittenMergeCardArt: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.height * 0.78, proxy.size.width * 0.3)
            HStack(alignment: .bottom, spacing: 3) {
                KittenMergeTileView(level: 0, size: side * 0.62)
                KittenMergeTileView(level: 1, size: side * 0.62)
                KittenMergeTileView(level: 2, size: side)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .accessibilityHidden(true)
    }
}
