import NonogramKit
import SwiftUI

/// Kedi Şifresi sayfası: üstte günlük şifre (seri ile), altında dört zorluk basamağının bölümleri.
@MainActor
struct CatCodeHubView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.appTheme) private var theme

    private var code: CatCodeModel { model.code }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    dailyCard
                    ForEach(0..<4, id: \.self) { tier in
                        tierSection(tier)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
            .onAppear { proxy.scrollTo(code.currentLevel, anchor: .center) }
        }
        .safeAreaInset(edge: .bottom) { footer }
        .background(LinearGradient(colors: ModeStyle.code.backgroundColors(theme), startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                BirdSortRoundButton(symbol: "chevron.left") { router.pop() }
                    .accessibilityLabel(Text("Back"))
                    .accessibilityIdentifier("code.hub.back")
            }
            ToolbarItem(placement: .principal) {
                BirdSortTitleCapsule(title: Text("Cat Code"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Gold.mid)
                        Text(verbatim: "\(code.totalStars)")
                    }
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(theme.surface.opacity(0.95)))
                    BirdSortRoundButton(symbol: "rosette") { router.push(.badges(.code)) }
                        .accessibilityLabel(Text("My Badges"))
                        .accessibilityIdentifier("code.hub.badges")
                }
            }
        }
    }

    private var dailyCard: some View {
        Button {
            router.push(.codeDaily)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ModeStyle.code.tint(theme).opacity(0.18))
                    CatCodeCatFace(index: code.todayNumber % 8)
                        .padding(8)
                        .overlay(alignment: .bottomTrailing) {
                            if code.isTodaySolved {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white, Color(hex: "#4CC38A"))
                            }
                        }
                }
                .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Daily Code")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(theme.textPrimary)
                    Text(code.isTodaySolved ? "Solved! A new one tomorrow." : "Same code for everyone today")
                        .font(.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if code.dailyStreak > 0 {
                        Label {
                            Text("\(code.dailyStreak)-day streak")
                        } icon: {
                            Image(systemName: "flame.fill")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: "#E0703C"))
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(theme.textSecondary)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(theme.surface))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("code.daily")
    }

    private func tierTitle(_ tier: Int) -> Text {
        switch tier {
        case 0: Text("Peek-a-Boo: 3 boxes, 4 cats")
        case 1: Text("Classic: 4 boxes, 6 cats")
        case 2: Text("Twins: cats can repeat")
        default: Text("Master: 5 boxes, 8 cats")
        }
    }

    private func tierSection(_ tier: Int) -> some View {
        let range = CatCodeModel.tierRange(tier)
        let unlocked = code.isUnlocked(range.lowerBound)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if !unlocked { Image(systemName: "lock.fill") }
                tierTitle(tier)
                Spacer()
                if code.isTierDone(tier) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Color(hex: "#4CC38A"))
                }
            }
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(theme.textPrimary.opacity(unlocked ? 1 : 0.5))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(Array(range), id: \.self) { number in
                    levelButton(number)
                        .id(number)
                }
            }
        }
    }

    private func levelButton(_ number: Int) -> some View {
        let unlocked = code.isUnlocked(number)
        let stars = code.stars(for: number)
        let isCurrent = number == code.currentLevel
        return Button {
            guard unlocked else { return }
            router.push(.codeGame(level: number))
        } label: {
            VStack(spacing: 2) {
                Text(verbatim: "\(number)")
                    .font(.headline.weight(.heavy).monospacedDigit())
                    .foregroundStyle(isCurrent ? .white : theme.textPrimary.opacity(unlocked ? 1 : 0.4))
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: "star.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(i < stars ? Gold.mid : Color.gray.opacity(0.3))
                    }
                }
                .opacity(stars > 0 ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isCurrent ? ModeStyle.code.tint(theme) : theme.surface.opacity(unlocked ? 0.95 : 0.5))
            )
            .overlay {
                if !unlocked {
                    Image(systemName: "lock.fill").font(.caption2).foregroundStyle(theme.textSecondary.opacity(0.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(5)
                }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!unlocked)
        .accessibilityLabel(Text("Level \(number)"))
        .accessibilityIdentifier("code.level.\(number)")
    }

    private var footer: some View {
        Button {
            router.push(.codeGame(level: code.currentLevel))
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Play Level \(code.currentLevel)")
            }
            .font(.title3.weight(.heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#B48CF0"), Color(hex: "#7E57C9")], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 2))
            .shadow(color: Color(hex: "#5B3BA0").opacity(0.4), radius: 8, y: 4)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 32)
        .padding(.vertical, 10)
        .accessibilityIdentifier("code.hub.play")
    }
}

/// Ana sayfa kartının çizimi: üç kutu, birinden kedi bakıyor; altında altın ve gümüş pati.
struct CatCodeCardArt: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.height * 0.62, proxy.size.width * 0.24)
            VStack(alignment: .trailing, spacing: 3) {
                HStack(spacing: 3) {
                    CatCodeBox(cat: nil, size: side)
                    CatCodeBox(cat: 3, size: side)
                    CatCodeBox(cat: nil, size: side)
                }
                HStack(spacing: 3) {
                    CatCodePaw(mark: .exact, size: side * 0.32)
                    CatCodePaw(mark: .present, size: side * 0.32)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .accessibilityHidden(true)
    }
}
