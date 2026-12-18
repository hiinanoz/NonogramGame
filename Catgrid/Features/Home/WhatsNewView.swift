import SwiftUI

/// Güncellemeden sonra bir kez açılan "Yenilikler" penceresi (yeni modları duyurmak için).
/// Yeni sürümde `version` ve madde listesi güncellenir; o sürümü gören oyuncuya tekrar çıkmaz.
enum WhatsNew {
    static let version = "1.3"
    static let seenKey = "whatsNew.seenVersion"

    /// Yalnızca daha önce oynamış (güncelleme yapan) oyunculara; yeni oyuncuya hiç gösterilmez.
    @MainActor
    static func shouldShow(isReturningPlayer: Bool, defaults: UserDefaults = .standard) -> Bool {
        guard defaults.string(forKey: seenKey) != version else { return false }
        if !isReturningPlayer {
            defaults.set(version, forKey: seenKey)
            return false
        }
        return true
    }

    static func markSeen(defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: seenKey)
    }
}

@MainActor
struct WhatsNewView: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            MuffinView(pose: .cheer, speechID: 1)
                .frame(height: 120)
                .padding(.top, 24)
            Text("What's New")
                .font(.largeTitle.bold())
                .foregroundStyle(theme.textPrimary)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    item("plus.square.on.square", "Kitten Merge", "Swipe to merge kittens into bigger breeds, all the way to the Maine Coon!")
                    item("circle.hexagongrid.fill", "Yarn Popper", "Aim, bounce and pop yarn balls to rescue tangled kittens. 150 levels!")
                    item("lock.square.stack.fill", "Cat Code", "Guess which cat hides in each box. Gold and silver paws are your clues. Plus a Daily Code!")
                    item("square.stack.3d.up.fill", "Cat Tiles", "Find three of the same cat in the stacked tiles and clear them all before the tray fills up. 120 levels!")
                    item("car.fill", "Yarn Taxi", "Tap the cars out of the parking lot and let the yarn balls hop in by color. 300 levels!")
                    item("house.fill", "Paw Colony", "Link houses with yarn paths and win Muffin's town back from the mice.")
                    item("medal.fill", "More badges", "120 new badges and six new Game Center leaderboards.")
                    item("play.slash.fill", "No Ads Between Levels", "Videos are now only optional, when you want an extra helper.")
                }
                .padding(.horizontal, 24)
            }
            Button {
                WhatsNew.markSeen()
                dismiss()
            } label: {
                Text("Let's Play!")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .accessibilityIdentifier("whatsNew.close")
        }
        .themedScreen()
        .onDisappear { WhatsNew.markSeen() }
    }

    private func item(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(theme.accent)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
