import SwiftUI
import UIKit

/// Oyun modlarının renk kimliği: Günlük Bulmaca lavanta, Kart Koleksiyonu şeftali,
/// Kedi Bulmaca nane, Miyav Crush ahududu, Miyav Sort gök mavisi. Kartlar, ikonlar ve ilerleme göstergeleri bunları kullanır.
enum ModeStyle: CaseIterable {
    case daily
    case collection
    case cats
    case crush
    case sort
    case block
    case taxi
    case colony
    case merge
    case popper
    case code
    case tiles

    /// Kayıt için sabit ad.
    var key: String { String(describing: self) }

    /// İkon, ok ve ilerleme rengi.
    func tint(_ theme: AppTheme) -> Color {
        switch (self, theme.isDark) {
        case (.daily, false): Color(hex: "#8A6BD6")
        case (.daily, true): Color(hex: "#B9A2F2")
        case (.collection, false): Color(hex: "#DE8A3A")
        case (.collection, true): Color(hex: "#F2B577")
        case (.cats, false): Color(hex: "#2F9E8F")
        case (.cats, true): Color(hex: "#7FD6C8")
        case (.crush, false): Color(hex: "#E0577E")
        case (.crush, true): Color(hex: "#F59AB5")
        case (.sort, false): Color(hex: "#2E8FC0")
        case (.sort, true): Color(hex: "#8FCDEB")
        case (.block, false): Color(hex: "#6A5BD0")
        case (.block, true): Color(hex: "#B3A8F5")
        case (.taxi, false): Color(hex: "#D9822B")
        case (.taxi, true): Color(hex: "#F5BD7C")
        case (.colony, false): Color(hex: "#4E9A4A")
        case (.colony, true): Color(hex: "#9ED69A")
        case (.merge, false): Color(hex: "#D9577F")
        case (.merge, true): Color(hex: "#F59BB8")
        case (.popper, false): Color(hex: "#3E7FD0")
        case (.popper, true): Color(hex: "#93C2F5")
        case (.code, false): Color(hex: "#7E57C9")
        case (.code, true): Color(hex: "#C3A6F2")
        case (.tiles, false): Color(hex: "#23917F")
        case (.tiles, true): Color(hex: "#7FD8C6")
        }
    }

    /// Kart zemini: yukarıdan aşağı yumuşak pastel geçiş.
    func background(_ theme: AppTheme) -> LinearGradient {
        LinearGradient(colors: backgroundColors(theme), startPoint: .top, endPoint: .bottom)
    }

    func backgroundColors(_ theme: AppTheme) -> [Color] {
        switch (self, theme.isDark) {
        case (.daily, false): [Color(hex: "#F1E9FF"), Color(hex: "#DDD0FA")]
        case (.daily, true): [Color(hex: "#352E4A"), Color(hex: "#2A243B")]
        case (.collection, false): [Color(hex: "#FFF2DD"), Color(hex: "#FBE0BC")]
        case (.collection, true): [Color(hex: "#43352A"), Color(hex: "#352A21")]
        case (.cats, false): [Color(hex: "#E2F6F1"), Color(hex: "#C3EAE1")]
        case (.cats, true): [Color(hex: "#25403C"), Color(hex: "#1D3330")]
        case (.crush, false): [Color(hex: "#FFE8EF"), Color(hex: "#FBD0DE")]
        case (.crush, true): [Color(hex: "#432A35"), Color(hex: "#35212A")]
        case (.sort, false): [Color(hex: "#E2F4FC"), Color(hex: "#C4E6F6")]
        case (.sort, true): [Color(hex: "#21384A"), Color(hex: "#1A2D3B")]
        case (.block, false): [Color(hex: "#ECEBFF"), Color(hex: "#D6D3FA")]
        case (.block, true): [Color(hex: "#2B2748"), Color(hex: "#211E38")]
        case (.taxi, false): [Color(hex: "#FFF3D9"), Color(hex: "#FBDDB0")]
        case (.taxi, true): [Color(hex: "#40342A"), Color(hex: "#332920")]
        case (.colony, false): [Color(hex: "#E8F6DF"), Color(hex: "#CDEABF")]
        case (.colony, true): [Color(hex: "#2B3D28"), Color(hex: "#21301F")]
        case (.merge, false): [Color(hex: "#FFF0E6"), Color(hex: "#FAD9CF")]
        case (.merge, true): [Color(hex: "#40303A"), Color(hex: "#33252E")]
        case (.popper, false): [Color(hex: "#E4F0FF"), Color(hex: "#C9DEFA")]
        case (.popper, true): [Color(hex: "#263447"), Color(hex: "#1D2838")]
        case (.code, false): [Color(hex: "#F3ECFF"), Color(hex: "#E0D3F7")]
        case (.code, true): [Color(hex: "#30293F"), Color(hex: "#251F33")]
        case (.tiles, false): [Color(hex: "#E2F5EF"), Color(hex: "#C3E8DD")]
        case (.tiles, true): [Color(hex: "#1F3833"), Color(hex: "#172B27")]
        }
    }

    /// Kartın yazı rengi (açık zeminde koyu, koyu zeminde açık).
    func ink(_ theme: AppTheme) -> Color {
        switch (self, theme.isDark) {
        case (.daily, false): Color(hex: "#5A3FA8")
        case (.collection, false): Color(hex: "#8A4E14")
        case (.cats, false): Color(hex: "#1F6B61")
        case (.crush, false): Color(hex: "#9B2C4F")
        case (.sort, false): Color(hex: "#1E5B7A")
        case (.block, false): Color(hex: "#3F3394")
        case (.taxi, false): Color(hex: "#8A4A12")
        case (.colony, false): Color(hex: "#2F6B2B")
        case (.merge, false): Color(hex: "#9A2F55")
        case (.popper, false): Color(hex: "#1F4E8C")
        case (.code, false): Color(hex: "#4E2F8A")
        case (.tiles, false): Color(hex: "#145C50")
        case (_, true): theme.textPrimary
        }
    }

    var icon: String {
        switch self {
        case .daily: "calendar"
        case .collection: "rectangle.portrait.on.rectangle.portrait.fill"
        case .cats: "square.grid.3x3.fill"
        case .crush: "sparkles"
        case .sort: "bird.fill"
        case .block: "square.grid.3x3.square"
        case .taxi: "car.fill"
        case .colony: "house.fill"
        case .merge: "plus.square.on.square"
        case .popper: "circle.hexagongrid.fill"
        case .code: "lock.square.stack.fill"
        case .tiles: "square.stack.3d.up.fill"
        }
    }

    /// Modun hareketli kedisi (videodan; yoksa sabit çizim gösterilir).
    var animation: String {
        switch self {
        case .daily: LoopingCatAnimation.dailyCat
        case .collection: LoopingCatAnimation.cardsCat
        case .cats: LoopingCatAnimation.yarnCat
        case .crush: LoopingCatAnimation.crushCat
        case .sort: LoopingCatAnimation.sortCat
        case .block: LoopingCatAnimation.blockCat
        // Kodla çizilen araba ve yumaklar (bkz. ModeCard)
        case .taxi: ""
        case .colony: ""
        case .merge: ""
        case .popper: ""
        case .code: ""
        case .tiles: ""
        }
    }

    /// Kullanıcının göndereceği çizim (Assets'te yoksa gösterilmez).
    var illustration: String {
        switch self {
        case .daily: "mode-daily"
        case .collection: "mode-collection"
        case .cats: "mode-cats"
        case .crush: "mode-crush"
        case .sort: "mode-sort"
        case .block: "mode-block"
        case .taxi: "mode-taxi"
        case .colony: "mode-colony"
        case .merge: "mode-merge"
        case .popper: "mode-popper"
        case .code: "mode-code"
        case .tiles: "mode-tiles"
        }
    }
}

/// Kullanıcının hazırladığı çizimler (Assets/Illustrations). Dosya yoksa hiçbir şey çizilmez:
/// tasarım çizimsiz de düzgün görünür, yer tutucu kullanılmaz.
enum Illustration {
    static func image(_ name: String) -> UIImage? {
        UIImage(named: name)
    }

    static func exists(_ name: String) -> Bool {
        image(name) != nil
    }
}

/// Assets'te varsa çizimi gösterir; yoksa boş kalır (yer kaplamaz).
struct IllustrationView: View {
    let name: String
    var contentMode: ContentMode = .fit

    var body: some View {
        if let image = Illustration.image(name) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .accessibilityHidden(true)
        }
    }
}

/// Yuvarlatılmış kare içinde mod ikonu (kartların üstünde).
struct ModeIcon: View {
    @Environment(\.appTheme) private var theme
    let style: ModeStyle
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: style.icon)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(style.tint(theme))
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(theme.isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.85))
            )
            .shadow(color: style.tint(theme).opacity(theme.isDark ? 0 : 0.18), radius: 4, y: 2)
            .accessibilityHidden(true)
    }
}

/// Ekranın üstündeki bölüm başlığı: solda başlık, sağda isteğe bağlı "Tümü".
struct SectionHeader: View {
    @Environment(\.appTheme) private var theme
    let title: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var actionIdentifier: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(theme.textPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(theme.accent)
                }
                .accessibilityIdentifier(actionIdentifier ?? "")
            }
        }
    }
}

/// Segmentli seçici: yuvarlak kapsüller, seçili olan vurgu renginde.
struct PillPicker<Value: Hashable>: View {
    @Environment(\.appTheme) private var theme
    @Binding var selection: Value
    let options: [(value: Value, title: Text)]
    var tint: Color?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let isSelected = option.value == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = option.value }
                } label: {
                    option.title
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(isSelected ? (tint ?? theme.accent) : .clear))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(theme.surfaceMuted))
    }
}
