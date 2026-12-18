import NonogramKit
import SwiftUI

/// Kedi Taşları haritası: üstte bölgeler, ortada bölgenin 30 bölümü kıvrımlı yol üstünde
/// (1. bölüm en altta), altta "Oyna". Açılışta kalınan bölüm ortalanır.
@MainActor
struct CatTilesHubView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.appTheme) private var theme
    @State private var region = 0

    private var tiles: CatTilesModel { model.tiles }

    var body: some View {
        VStack(spacing: 0) {
            regionPicker
                .padding(.top, 6)
            HStack(spacing: 8) {
                Image(systemName: "square.stack.3d.up.fill").foregroundStyle(ModeStyle.tiles.tint(theme))
                Text("\(tiles.progress.triples) triples matched")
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
        .background(LinearGradient(colors: CatTilesRegion.all[region].backgroundColors(dark: theme.isDark),
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                BirdSortRoundButton(symbol: "chevron.left") { router.pop() }
                    .accessibilityLabel(Text("Back"))
                    .accessibilityIdentifier("tiles.hub.back")
            }
            ToolbarItem(placement: .principal) {
                BirdSortTitleCapsule(title: Text("Cat Tiles"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Gold.mid)
                        Text(verbatim: "\(tiles.totalStars)")
                    }
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(theme.surface.opacity(0.95)))
                    BirdSortRoundButton(symbol: "rosette") { router.push(.badges(.tiles)) }
                        .accessibilityLabel(Text("My Badges"))
                        .accessibilityIdentifier("tiles.hub.badges")
                }
            }
        }
        .onAppear { region = tiles.selectedRegion ?? tiles.currentRegion }
        .onChange(of: region) { _, new in tiles.selectedRegion = new }
    }

    private var regionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CatTilesRegion.all) { item in
                    let unlocked = tiles.isRegionUnlocked(item.index)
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
                        .background(Capsule().fill(region == item.index ? ModeStyle.tiles.tint(theme) : theme.surface.opacity(0.9)))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("tiles.region.\(item.index + 1)")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// Bölümler yukarı doğru zikzak çizer; aralarında yol.
    private func path(width: CGFloat, viewport: CGFloat) -> some View {
        let range = tiles.regionRange(region)
        let spacing: CGFloat = 96
        let content = spacing * CGFloat(range.count) + 80
        let points: [CGPoint] = range.map { number in
            let index = number - range.lowerBound
            let x = width * (0.5 + 0.28 * sin(Double(index) * 0.85))
            return CGPoint(x: x, y: content - 60 - CGFloat(index) * spacing)
        }
        let current = tiles.currentLevel
        let reached = current > range.upperBound ? points.count - 1 : (range.contains(current) ? current - range.lowerBound : 0)
        let target = range.contains(current) ? current - range.lowerBound : 0
        let anchorY = content > viewport ? min(max((points[target].y - viewport / 2) / (content - viewport), 0), 1) : 1
        return ScrollView(showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                BirdSortRoad(points: points, reached: reached)
                ForEach(Array(range), id: \.self) { number in
                    BirdSortLevelNode(number: number, stars: tiles.stars(for: number), isUnlocked: tiles.isUnlocked(number),
                                      isCurrent: number == current, tint: ModeStyle.tiles.tint(theme)) {
                        router.push(.tilesGame(level: number))
                    }
                    .position(points[number - range.lowerBound])
                    .accessibilityIdentifier("tiles.level.\(number)")
                }
            }
            .frame(width: width, height: content, alignment: .topLeading)
        }
        .defaultScrollAnchor(UnitPoint(x: 0.5, y: anchorY))
    }

    private var footer: some View {
        Button {
            router.push(.tilesGame(level: tiles.currentLevel))
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Play Level \(tiles.currentLevel)")
            }
            .font(.title3.weight(.heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Capsule().fill(LinearGradient(colors: [Color(hex: "#5FD0BA"), Color(hex: "#23917F")], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 2))
            .shadow(color: Color(hex: "#145C50").opacity(0.4), radius: 8, y: 4)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
        .accessibilityIdentifier("tiles.hub.play")
    }
}

/// Ana sayfa kartının çizimi: üst üste dizilmiş kedi taşları.
struct CatTilesCardArt: View {
    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.height / 2.1, proxy.size.width / 4.6)
            ZStack(alignment: .topTrailing) {
                ForEach(Array(Self.tiles.enumerated()), id: \.offset) { index, item in
                    CatTileFace(breed: item.breed, ring: CatTilesBreed.ring(kind: index), size: d, isFree: item.free)
                        .offset(x: -item.x * d, y: item.y * d)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .accessibilityHidden(true)
    }

    private static let tiles: [(breed: String, x: Double, y: Double, free: Bool)] = [
        ("british-shorthair", 2.0, 0.1, false), ("ragdoll", 1.0, 0.1, false), ("bengal", 0.0, 0.1, false),
        ("siamese", 1.5, 0.65, true), ("persian", 0.5, 0.65, true),
    ]
}
