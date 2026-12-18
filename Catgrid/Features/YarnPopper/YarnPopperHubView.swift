import NonogramKit
import SwiftUI

/// Yumak Patlat haritası: üstte bölgeler, ortada bölgenin 30 bölümü kıvrımlı yol üstünde
/// (1. bölüm en altta), altta "Oyna". Açılışta kalınan bölüm ortalanır.
@MainActor
struct YarnPopperHubView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.appTheme) private var theme
    @State private var region = 0

    private var popper: YarnPopperModel { model.popper }

    var body: some View {
        VStack(spacing: 0) {
            regionPicker
                .padding(.top, 6)
            HStack(spacing: 8) {
                Image(systemName: "cat.fill").foregroundStyle(ModeStyle.popper.tint(theme))
                Text("\(popper.progress.kittensRescued) kittens rescued")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(theme.textPrimary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.surface.opacity(0.9)))
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
            GeometryReader { proxy in
                path(width: proxy.size.width, viewport: proxy.size.height)
            }
            .id(region)
            footer
        }
        .background(LinearGradient(colors: YarnPopperRegion.all[region].backgroundColors(dark: theme.isDark),
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                BirdSortRoundButton(symbol: "chevron.left") { router.pop() }
                    .accessibilityLabel(Text("Back"))
                    .accessibilityIdentifier("popper.hub.back")
            }
            ToolbarItem(placement: .principal) {
                BirdSortTitleCapsule(title: Text("Yarn Popper"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Gold.mid)
                        Text(verbatim: "\(popper.totalStars)")
                    }
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(theme.surface.opacity(0.95)))
                    BirdSortRoundButton(symbol: "rosette") { router.push(.badges(.popper)) }
                        .accessibilityLabel(Text("My Badges"))
                        .accessibilityIdentifier("popper.hub.badges")
                }
            }
        }
        .onAppear { region = popper.selectedRegion ?? popper.currentRegion }
        .onChange(of: region) { _, new in popper.selectedRegion = new }
    }

    private var regionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(YarnPopperRegion.all) { item in
                    let unlocked = popper.isRegionUnlocked(item.index)
                    Button {
                        guard unlocked else { return }
                        Haptics.selection()
                        region = item.index
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: unlocked ? item.symbol : "lock.fill")
                            Text(item.title)
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(region == item.index ? .white : theme.textPrimary.opacity(unlocked ? 1 : 0.45))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(region == item.index ? ModeStyle.popper.tint(theme) : theme.surface.opacity(0.9)))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("popper.region.\(item.index + 1)")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// Bölümler yukarı doğru zikzak çizer; aralarında yol.
    private func path(width: CGFloat, viewport: CGFloat) -> some View {
        let range = popper.regionRange(region)
        let spacing: CGFloat = 96
        let content = spacing * CGFloat(range.count) + 80
        let points: [CGPoint] = range.map { number in
            let index = number - range.lowerBound
            let x = width * (0.5 + 0.28 * sin(Double(index) * 0.85))
            return CGPoint(x: x, y: content - 60 - CGFloat(index) * spacing)
        }
        let current = popper.currentLevel
        let reached = current > range.upperBound ? points.count - 1 : (range.contains(current) ? current - range.lowerBound : 0)
        let target = range.contains(current) ? current - range.lowerBound : 0
        let anchorY = content > viewport ? min(max((points[target].y - viewport / 2) / (content - viewport), 0), 1) : 1
        return ScrollView(showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                BirdSortRoad(points: points, reached: reached)
                ForEach(Array(range), id: \.self) { number in
                    BirdSortLevelNode(number: number, stars: popper.stars(for: number), isUnlocked: popper.isUnlocked(number),
                                      isCurrent: number == current, tint: ModeStyle.popper.tint(theme)) {
                        router.push(.popperGame(level: number))
                    }
                    .position(points[number - range.lowerBound])
                    .accessibilityIdentifier("popper.level.\(number)")
                }
            }
            .frame(width: width, height: content, alignment: .topLeading)
        }
        .defaultScrollAnchor(UnitPoint(x: 0.5, y: anchorY))
    }

    private var footer: some View {
        Button {
            router.push(.popperGame(level: popper.currentLevel))
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Play Level \(popper.currentLevel)")
            }
            .font(.title3.weight(.heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#7FB8F5"), Color(hex: "#4A86D9")], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 2))
            .shadow(color: Color(hex: "#2F5FA8").opacity(0.4), radius: 8, y: 4)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
        .accessibilityIdentifier("popper.hub.play")
    }
}

/// Ana sayfa kartının çizimi: tavandan sarkan yumaklar, aralarında bir yavru ve atıcı yumak.
struct YarnPopperCardArt: View {
    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.height / 2.6, proxy.size.width / 5.2)
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .trailing, spacing: -d * 0.14) {
                    HStack(spacing: 0) {
                        YarnBallView(color: 0, size: d)
                        YarnPopperKittenBall(size: d, tangles: 2, breed: "scottish-fold")
                        YarnBallView(color: 1, size: d)
                        YarnBallView(color: 1, size: d)
                    }
                    HStack(spacing: 0) {
                        YarnBallView(color: 2, size: d)
                        YarnBallView(color: 0, size: d)
                        YarnBallView(color: 3, size: d)
                    }
                    .padding(.trailing, d / 2)
                }
                YarnBallView(color: 2, size: d)
                    .offset(x: -d * 1.3, y: d * 1.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .accessibilityHidden(true)
    }
}
