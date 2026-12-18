import NonogramKit
import SwiftUI

/// Yumak ve araba renkleri (8 renk; birbirinden kolay ayrılır).
enum YarnPalette {
    static let colors: [Color] = [
        Color(hex: "#F0506E"), // kırmızı
        Color(hex: "#3D9BE9"), // mavi
        Color(hex: "#F6B73C"), // sarı
        Color(hex: "#4CC38A"), // yeşil
        Color(hex: "#A970E8"), // mor
        Color(hex: "#FF8A3D"), // turuncu
        Color(hex: "#F27EC0"), // pembe
        Color(hex: "#3CC6C8"), // turkuaz
    ]

    static func color(_ index: Int) -> Color { colors[index % colors.count] }

    /// Her rengin simgesi: renkleri ayırt edemeyenler için (yumakta ve arabada aynı simge).
    static let symbols = ["heart.fill", "drop.fill", "star.fill", "leaf.fill", "moon.fill", "flame.fill", "bolt.fill", "snowflake"]

    static func symbol(_ index: Int) -> String { symbols[index % symbols.count] }
}

/// Kodla çizilmiş yün yumağı: renkli küre, üstünde kıvrımlı iplikler ve küçük bir ucu.
struct YarnBallView: View {
    let color: Int
    var size: CGFloat = 26

    var body: some View {
        let tint = YarnPalette.color(color)
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [tint.opacity(0.75), tint], center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: 1, endRadius: size * 0.6))
            // İplik kıvrımları
            ForEach(0..<3, id: \.self) { i in
                Ellipse()
                    .stroke(.white.opacity(0.45), lineWidth: max(1, size * 0.05))
                    .frame(width: size * (0.9 - Double(i) * 0.18), height: size * 0.4)
                    .rotationEffect(.degrees(Double(i) * 55 - 30))
            }
            Circle().strokeBorder(.black.opacity(0.12), lineWidth: 1)
            Image(systemName: YarnPalette.symbol(color))
                .font(.system(size: size * 0.42, weight: .heavy))
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.25), radius: 0.5, y: 0.5)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(alignment: .bottomTrailing) {
            // İpliğin ucu
            Capsule()
                .fill(tint)
                .frame(width: size * 0.32, height: max(1.5, size * 0.07))
                .rotationEffect(.degrees(25))
                .offset(x: size * 0.12, y: -size * 0.02)
        }
        .accessibilityHidden(true)
    }
}

/// Yukarıdan bakış kedi taksisi (yukarı bakacak şekilde çizilir, yönüne döndürülür).
///
/// Renkli gövde, iki yanda dama desenli taksi şeridi, tavanda yanan "TAXI" lambası, ön ve arka
/// cam, yan aynalar, farlar ve stop lambaları; önde kedi kulakları. Kaputtaki ok gidiş yönünü,
/// tavandaki koltuk yuvaları kaç yumak alacağını gösterir (durakta binen yumaklarla dolar).
struct YarnCarView: View {
    let color: Int
    let length: Int
    let seats: Int
    /// Kare boyu.
    let cell: CGFloat
    var direction: YarnDirection = .up
    var riders: Int? = nil
    /// Dolunca: tavan lambası parlar.
    var isFull = false

    var body: some View {
        let width = cell * 0.8
        let height = cell * CGFloat(length) - cell * 0.16
        car(width: width, height: height)
            .frame(width: width, height: height)
            .rotationEffect(angle)
            .frame(width: direction.isHorizontal ? height : width, height: direction.isHorizontal ? width : height)
    }

    private var angle: Angle {
        switch direction {
        case .up: .zero
        case .right: .degrees(90)
        case .down: .degrees(180)
        case .left: .degrees(-90)
        }
    }

    private func car(width: CGFloat, height: CGFloat) -> some View {
        let tint = YarnPalette.color(color)
        let corner = width * 0.3
        return ZStack(alignment: .top) {
            // Gölge
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(.black.opacity(0.28))
                .offset(x: width * 0.05, y: width * 0.07)
                .blur(radius: 1.5)
            // Tekerlekler (gövdenin iki yanından taşar)
            VStack {
                wheels(width: width)
                Spacer()
                wheels(width: width)
            }
            .padding(.vertical, height * 0.13)
            // Gövde: üstten ışık alan boya
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(LinearGradient(colors: [tint.mix(.white, 0.22), tint, tint.mix(.black, 0.12)],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(tint.mix(.black, 0.35), lineWidth: max(1, width * 0.035))
                )
            // Taksi şeridi: iki yanda dama deseni
            YarnCheckerStripe()
                .frame(width: width * 0.86, height: max(height - width * 1.35, width * 0.3))
                .padding(.top, width * 0.66)
            // Kedi kulakları (önde)
            HStack {
                ear(width * 0.27, tint: tint)
                Spacer()
                ear(width * 0.27, tint: tint)
            }
            .padding(.horizontal, width * 0.03)
            .offset(y: -width * 0.17)
            // Farlar
            HStack {
                headlight(width)
                Spacer()
                headlight(width)
            }
            .padding(.horizontal, width * 0.1)
            .padding(.top, width * 0.05)
            // Kaput oku (gidiş yönü)
            Image(systemName: "chevron.up")
                .font(.system(size: width * 0.2, weight: .black))
                .foregroundStyle(.white.opacity(0.9))
                .shadow(color: .black.opacity(0.3), radius: 0.5, y: 0.5)
                .padding(.top, width * 0.17)
            // Ön cam
            WindshieldShape()
                .fill(LinearGradient(colors: [Color(hex: "#E8F7FF"), Color(hex: "#9CC9E6")], startPoint: .top, endPoint: .bottom))
                .overlay(WindshieldShape().stroke(.black.opacity(0.2), lineWidth: 1))
                .frame(width: width * 0.7, height: width * 0.26)
                .padding(.top, width * 0.42)
            // Yan aynalar
            HStack {
                Capsule().fill(tint.mix(.black, 0.25)).frame(width: width * 0.16, height: width * 0.09)
                Spacer()
                Capsule().fill(tint.mix(.black, 0.25)).frame(width: width * 0.16, height: width * 0.09)
            }
            .padding(.horizontal, -width * 0.07)
            .padding(.top, width * 0.5)
            // Tavan: lamba ve koltuklar
            VStack(spacing: width * 0.06) {
                roofSign(width)
                seatGrid(width: width, height: height)
            }
            .rotationEffect(-angle)
            .frame(maxHeight: .infinity)
            .padding(.top, width * 0.62)
            .padding(.bottom, width * 0.42)
            // Arka cam ve stop lambaları
            VStack(spacing: width * 0.05) {
                Spacer()
                WindshieldShape()
                    .fill(Color(hex: "#9CC9E6").opacity(0.9))
                    .frame(width: width * 0.56, height: width * 0.14)
                    .rotationEffect(.degrees(180))
                HStack {
                    Capsule().fill(Color(hex: "#E5484D")).frame(width: width * 0.18, height: width * 0.07)
                    Spacer()
                    Capsule().fill(Color(hex: "#E5484D")).frame(width: width * 0.18, height: width * 0.07)
                }
                .padding(.horizontal, width * 0.1)
                .padding(.bottom, width * 0.05)
            }
        }
    }

    /// Tavanda "TAXI" lambası (dolunca parlar) ve rengin simgesi.
    private func roofSign(_ width: CGFloat) -> some View {
        HStack(spacing: 1) {
            Image(systemName: YarnPalette.symbol(color))
                .font(.system(size: max(5, width * 0.15), weight: .heavy))
                .foregroundStyle(YarnPalette.color(color))
            Text(verbatim: "TAXI")
                .font(.system(size: max(5, width * 0.15), weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: "#3A3340"))
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, width * 0.05)
        .padding(.vertical, width * 0.02)
        .background(
            RoundedRectangle(cornerRadius: width * 0.06, style: .continuous)
                .fill(isFull ? Color(hex: "#FFF3B0") : Color(hex: "#FFD84A"))
                .shadow(color: isFull ? Color(hex: "#FFE36B") : .clear, radius: isFull ? 6 : 0)
        )
        .overlay(RoundedRectangle(cornerRadius: width * 0.06, style: .continuous).strokeBorder(.black.opacity(0.25), lineWidth: 0.8))
    }

    /// Koltuk yuvaları: iki sıra; binen yumaklar dolu görünür. Yer azsa sayı yazılır.
    @ViewBuilder
    private func seatGrid(width: CGFloat, height: CGFloat) -> some View {
        let filled = riders ?? 0
        let columns = 2
        let rows = Int((Double(seats) / Double(columns)).rounded(.up))
        let dot = min(width * 0.22, (height - width * 1.4) / CGFloat(max(rows, 1)) * 0.78)
        if dot >= 5, !direction.isHorizontal || rows <= 2 {
            VStack(spacing: dot * 0.2) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: dot * 0.25) {
                        ForEach(0..<columns, id: \.self) { column in
                            let index = row * columns + column
                            if index < seats {
                                Circle()
                                    .fill(index < filled ? YarnPalette.color(color).mix(.white, 0.15) : .black.opacity(0.22))
                                    .overlay(Circle().strokeBorder(.white.opacity(index < filled ? 0.9 : 0.35), lineWidth: 1))
                                    .frame(width: dot, height: dot)
                            }
                        }
                    }
                }
            }
        } else {
            Text(verbatim: riders.map { "\($0)/\(seats)" } ?? "\(seats)")
                .font(.system(size: max(8, width * 0.28), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
        }
    }

    private func headlight(_ width: CGFloat) -> some View {
        Capsule()
            .fill(Color(hex: "#FFF4C2"))
            .overlay(Capsule().strokeBorder(Color(hex: "#E0B84A"), lineWidth: 0.8))
            .frame(width: width * 0.2, height: width * 0.09)
    }

    private func wheels(width: CGFloat) -> some View {
        HStack {
            Capsule().fill(Color(hex: "#2E2933")).frame(width: width * 0.15, height: width * 0.32)
            Spacer()
            Capsule().fill(Color(hex: "#2E2933")).frame(width: width * 0.15, height: width * 0.32)
        }
        .padding(.horizontal, -width * 0.05)
    }

    private func ear(_ size: CGFloat, tint: Color) -> some View {
        Triangle()
            .fill(tint)
            .overlay(Triangle().stroke(tint.mix(.black, 0.35), lineWidth: 1))
            .overlay(Triangle().fill(Color(hex: "#FFC7D6")).scaleEffect(0.5, anchor: .bottom))
            .frame(width: size, height: size * 0.9)
    }
}

/// Taksi şeridi: gövdenin iki yanında siyah-beyaz dama deseni.
struct YarnCheckerStripe: View {
    var body: some View {
        Canvas { context, size in
            let square = max(2, size.width * 0.075)
            let rows = Int(size.height / square)
            for side in 0..<2 {
                let x0 = side == 0 ? 0 : size.width - square * 2
                for row in 0..<rows {
                    for column in 0..<2 where (row + column) % 2 == 0 {
                        let rect = CGRect(x: x0 + CGFloat(column) * square, y: CGFloat(row) * square, width: square, height: square)
                        context.fill(Path(rect), with: .color(Color(hex: "#2E2933")))
                    }
                    for column in 0..<2 where (row + column) % 2 == 1 {
                        let rect = CGRect(x: x0 + CGFloat(column) * square, y: CGFloat(row) * square, width: square, height: square)
                        context.fill(Path(rect), with: .color(.white))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Ön cam: üstü dar, altı geniş yamuk (yukarı bakan araba için).
struct WindshieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.width * 0.14
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.35))
        path.addQuadCurve(to: CGPoint(x: rect.minX + inset, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

extension Color {
    /// İki rengin karışımı (0: kendisi, 1: diğeri).
    func mix(_ other: Color, _ amount: Double) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(amount)
        return Color(red: Double(r1 + (r2 - r1) * t), green: Double(g1 + (g2 - g1) * t),
                     blue: Double(b1 + (b2 - b1) * t), opacity: Double(a1 + (a2 - a1) * t))
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Otopark: ızgara zemin ve arabalar. Dokunulan araba yönüne doğru çıkar.
struct YarnLotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let game: YarnTaxiGame
    var hintCar: Int?
    var guideCar: Int?
    var shakingCar: Int?
    var shakeID: Int
    /// Önü kapalı arabayı engelleyen araba: kırmızı yanar.
    var blockerCar: Int?
    let onTap: (YarnCar) -> Void

    /// Izgaranın (otoparkın) kapsayıcı içindeki yeri; oyun ekranı araba yolunu buna göre hesaplar.
    static func gridRect(in size: CGSize, rows: Int, columns: Int) -> CGRect {
        let cell = min(size.width / CGFloat(columns), size.height / CGFloat(rows))
        let width = cell * CGFloat(columns), height = cell * CGFloat(rows)
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    var body: some View {
        GeometryReader { proxy in
            let cell = min(proxy.size.width / CGFloat(game.columns), proxy.size.height / CGFloat(game.rows))
            let width = cell * CGFloat(game.columns)
            let height = cell * CGFloat(game.rows)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: "#5E6472"))
                    .overlay(lines(cell: cell))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color(hex: "#F6D365"), style: StrokeStyle(lineWidth: 3, dash: [10, 7]))
                    )
                ForEach(game.lot) { car in
                    let frame = frame(of: car, cell: cell)
                    YarnCarView(color: car.color, length: car.length, seats: car.seats, cell: cell, direction: car.direction)
                        .overlay {
                            // Önü açık araba hafifçe parlar
                            if game.canExit(car) {
                                RoundedRectangle(cornerRadius: cell * 0.3)
                                    .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                                    .padding(1)
                            }
                        }
                        .overlay {
                            if car.id == blockerCar {
                                RoundedRectangle(cornerRadius: cell * 0.3)
                                    .fill(Color.red.opacity(0.45))
                                    .overlay(RoundedRectangle(cornerRadius: cell * 0.3).strokeBorder(.red, lineWidth: 3))
                                    .padding(2)
                            }
                        }
                        .overlay {
                            if car.id == hintCar || car.id == guideCar {
                                RoundedRectangle(cornerRadius: cell * 0.3)
                                    .strokeBorder(Gold.bright, lineWidth: 3)
                                    .shadow(color: Gold.bright, radius: 6)
                                    .padding(-4)
                            }
                        }
                        .modifier(YarnShake(amount: car.id == shakingCar && !reduceMotion ? CGFloat(shakeID) : 0))
                        .position(x: frame.midX, y: frame.midY)
                        .onTapGesture { onTap(car) }
                        .accessibilityElement()
                        .accessibilityLabel(Text("Car with \(car.seats) seats"))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("taxi.car.\(car.id)")
                }
                if let guideCar, let car = game.lot.first(where: { $0.id == guideCar }) {
                    let frame = frame(of: car, cell: cell)
                    PawPointer()
                        .position(x: frame.midX + 16, y: frame.midY + 26)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func frame(of car: YarnCar, cell: CGFloat) -> CGRect {
        let columns = car.direction.isHorizontal ? CGFloat(car.length) : 1
        let rows = car.direction.isHorizontal ? 1 : CGFloat(car.length)
        return CGRect(x: CGFloat(car.column) * cell, y: CGFloat(car.row) * cell, width: columns * cell, height: rows * cell)
    }

    private func lines(cell: CGFloat) -> some View {
        Canvas { context, size in
            var path = Path()
            for column in 1..<game.columns {
                let x = CGFloat(column) * cell
                path.move(to: CGPoint(x: x, y: 6))
                path.addLine(to: CGPoint(x: x, y: size.height - 6))
            }
            for row in 1..<game.rows {
                let y = CGFloat(row) * cell
                path.move(to: CGPoint(x: 6, y: y))
                path.addLine(to: CGPoint(x: size.width - 6, y: y))
            }
            context.stroke(path, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [4, 6]))
        }
    }
}

/// Önü kapalı araba sallanır.
struct YarnShake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 5 * sin(amount * .pi * 4), y: 0))
    }
}

/// Durak: yan yana yerler ve gelen arabalar. Arabalar durak yerine değil kendi kimliklerine
/// göre çizilir: dolan araba yola çıkınca yalnızca o gider, arkadakiler boşalan yere kayar.
/// Yoldaki araba varana kadar gizlidir; atlayan yumak inene kadar koltuğu dolmaz. Yer azalınca
/// boş yerin çerçevesi sararır, dolunca kızarır.
struct YarnStationView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let game: YarnTaxiGame
    var travelingCars: Set<Int> = []
    var flyingCar: Int?
    var bouncingCar: Int?
    var fullCar: Int?
    var bounceID = 0
    var confetti: [YarnConfettiBurst] = []

    /// Durak içinde araba için kare boyu (oyun ekranı yoldaki arabayı buna küçültür).
    static func carCell(in size: CGSize, slots: Int) -> CGFloat {
        min(size.width / CGFloat(max(slots, 1)), size.height * 0.7) * 0.62
    }

    private var warning: Color? {
        guard game.status != .won else { return nil }
        switch game.freeSlots {
        case 0: return Color(hex: "#E5484D")
        case 1: return Color(hex: "#F6B73C")
        default: return nil
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let count = max(game.station.count, 1)
            let width = proxy.size.width / CGFloat(count)
            let slot = min(width, proxy.size.height * 0.7)
            let cars = game.station.enumerated().compactMap { index, entry in entry.map { YarnParkedCar(index: index, entry: $0) } }
            ZStack(alignment: .topLeading) {
                // Durak yerleri
                ForEach(0..<game.station.count, id: \.self) { index in
                    let empty = game.station[index] == nil
                    YarnSlotFrame(color: (empty ? warning : nil) ?? Color.white.opacity(0.75),
                                  isWarning: empty && warning != nil && !reduceMotion)
                        .frame(width: slot * 0.82, height: proxy.size.height * 0.92)
                        .position(x: (CGFloat(index) + 0.5) * width, y: proxy.size.height / 2)
                }
                // Arabalar (kimliğe göre)
                ForEach(cars) { parked in
                    let index = parked.index, entry = parked.entry, id = parked.id
                    YarnCarView(color: entry.car.color, length: min(entry.car.length, 2), seats: entry.car.seats,
                                cell: slot * 0.62, riders: entry.riders - (flyingCar == id ? 1 : 0), isFull: fullCar == id)
                        .modifier(YarnBounce(amount: bouncingCar == id ? CGFloat(bounceID) : 0))
                        .overlay(alignment: .top) {
                            if fullCar == id {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20, weight: .heavy))
                                    .foregroundStyle(.white, Color(hex: "#3FA34D"))
                                    .offset(y: -10)
                                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                            }
                        }
                        .scaleEffect(fullCar == id ? 1.12 : 1)
                        .opacity(travelingCars.contains(id) ? 0 : 1)
                        .position(x: (CGFloat(index) + 0.5) * width, y: proxy.size.height / 2)
                        .transition(.asymmetric(
                            insertion: .identity,
                            removal: reduceMotion ? .opacity : .modifier(active: YarnDriveOff(progress: 1, distance: proxy.size.width),
                                                                          identity: YarnDriveOff(progress: 0, distance: proxy.size.width))
                        ))
                }
                ForEach(confetti) { burst in
                    YarnConfettiView(color: burst.color)
                        .position(x: (CGFloat(burst.slot) + 0.5) * width, y: proxy.size.height / 2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Station: \(game.freeSlots) free places"))
    }
}

/// Duraktaki araba ve bulunduğu yer.
struct YarnParkedCar: Identifiable {
    let index: Int
    let entry: YarnStationCar
    var id: Int { entry.car.id }
}

/// Durak yerinin kesik çizgili çerçevesi; yer azalınca nabız gibi atar (yalnızca uyarıdayken).
struct YarnSlotFrame: View {
    let color: Color
    let isWarning: Bool

    var body: some View {
        if isWarning {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                frame.scaleEffect(1 + 0.03 * (1 + sin(t * 5.7)))
            }
        } else {
            frame
        }
    }

    private var frame: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(color, style: StrokeStyle(lineWidth: isWarning ? 3 : 2, dash: [5, 4]))
    }
}

/// Dolan taksinin duraktan çıkışı: önce sağa döner, sonra hız çizgileriyle uzaklaşır.
struct YarnDriveOff: ViewModifier {
    let progress: CGFloat
    let distance: CGFloat

    func body(content: Content) -> some View {
        let turn = min(progress / 0.3, 1)
        let go = max(0, (progress - 0.2) / 0.8)
        content
            .rotationEffect(.degrees(90 * turn))
            .overlay(alignment: .leading) {
                // Hız çizgileri
                VStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Capsule()
                            .fill(.white.opacity(0.8))
                            .frame(width: 18 + CGFloat(index % 2) * 10, height: 3)
                    }
                }
                .offset(x: -26)
                .opacity(go > 0 && go < 0.9 ? 1 : 0)
            }
            .offset(x: distance * go * go, y: -6 * sin(go * .pi))
            .opacity(1 - Double(max(0, go - 0.7) / 0.3))
    }
}

/// Binişte arabanın yaylanması: aşağı basılıp (genişleyip) yukarı sekme.
struct YarnBounce: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let phase = sin(amount * .pi)
        let squash = 1 - 0.1 * abs(phase)
        let stretch = 1 + 0.08 * abs(phase)
        let lift = -4 * abs(phase)
        var transform = CGAffineTransform(translationX: size.width * (1 - stretch) / 2, y: size.height * (1 - squash) + lift)
        transform = transform.scaledBy(x: stretch, y: squash)
        return ProjectionTransform(transform)
    }
}

/// Dolan araba ayrılırken saçılan renkli parçalar.
struct YarnConfettiView: View {
    let color: Int
    @State private var burst = false

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { index in
                let angle = Double(index) / 10 * 2 * .pi
                RoundedRectangle(cornerRadius: 2)
                    .fill(index % 3 == 0 ? Gold.bright : YarnPalette.color(color + index % 2))
                    .frame(width: 7, height: 7)
                    .rotationEffect(.degrees(burst ? Double(index) * 80 : 0))
                    .offset(x: burst ? cos(angle) * 46 : 0, y: burst ? sin(angle) * 46 - 8 : 0)
            }
        }
        .opacity(burst ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { burst = true } }
    }
}

/// Yumak sırası: sıradaki ilk üç yumak büyük, arkadakiler küçülerek dizilir.
struct YarnQueueView: View {
    let game: YarnTaxiGame
    /// En öndeki yumağın boyu (oyun ekranı atlayan yumağı buradan başlatır).
    static let headSize: CGFloat = 36

    var body: some View {
        HStack(spacing: 4) {
            let start = game.head
            ForEach(start..<min(start + 11, game.queue.count), id: \.self) { index in
                let offset = index - start
                YarnBallView(color: game.queue[index], size: offset == 0 ? Self.headSize : (offset < 3 ? 30 : max(16, 26 - CGFloat(offset))))
                    .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .identity))
            }
            Spacer(minLength: 0)
            Text(verbatim: "\(game.remainingYarns)")
                .font(.headline.weight(.heavy).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(.black.opacity(0.3)))
                .contentTransition(.numericText())
        }
        .frame(height: Self.headSize)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(game.remainingYarns) yarn balls waiting"))
    }
}

/// Bir yol boyunca (köşeli çizgi) sabit hızla ilerleyen görünüm: araba otoparktan çıkıp yoldan
/// durağa gider. `content` ilerleme (0-1) ve gidiş açısını alır.
struct YarnPathFollower<Content: View>: View, Animatable {
    var progress: CGFloat
    let points: [CGPoint]
    @ViewBuilder let content: (CGFloat, Angle) -> Content

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let (point, angle) = location
        content(progress, angle).position(point)
    }

    private var location: (CGPoint, Angle) {
        guard points.count > 1 else { return (points.first ?? .zero, .zero) }
        let lengths = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let total = max(lengths.reduce(0, +), 0.001)
        var left = min(max(progress, 0), 1) * total
        for (index, length) in lengths.enumerated() {
            let a = points[index], b = points[index + 1]
            if left <= length || index == lengths.count - 1 {
                let t = length > 0 ? min(left / length, 1) : 1
                // Yukarı giderken açı 0 (araba yukarı bakacak şekilde çizilir)
                return (CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), .radians(atan2(b.x - a.x, -(b.y - a.y))))
            }
            left -= length
        }
        return (points[points.count - 1], .zero)
    }
}

/// Yoldaki araba: belirince yol boyunca sürülür; durağa yaklaşırken durak boyuna küçülür.
struct YarnTravelingCar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let car: YarnCar
    let points: [CGPoint]
    let cell: CGFloat
    let endScale: CGFloat
    let duration: Double
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            // Kalkışta egzoz dumanı
            if !reduceMotion, let start = points.first {
                YarnExhaustPuff().position(start)
            }
            YarnPathFollower(progress: progress, points: points) { progress, angle in
                YarnCarView(color: car.color, length: car.length, seats: car.seats, cell: cell, riders: 0)
                    .scaleEffect(1 + (endScale - 1) * max(0, (progress - 0.6) / 0.4))
                    .rotationEffect(angle)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.easeInOut(duration: duration)) { progress = 1 }
            }
        }
    }
}

/// Kalkan taksinin arkasında büyüyüp sönen gri duman bulutları.
struct YarnExhaustPuff: View {
    @State private var grow = false

    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                Circle()
                    .fill(Color(hex: "#E9E6EE"))
                    .frame(width: 12, height: 12)
                    .scaleEffect(grow ? 1.8 + CGFloat(index) * 0.2 : 0.4)
                    .offset(x: grow ? CGFloat(index - 1) * 9 : 0, y: grow ? -CGFloat(index % 2) * 8 : 0)
            }
        }
        .opacity(grow ? 0 : 0.85)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { withAnimation(.easeOut(duration: 0.7)) { grow = true } }
    }
}

/// Sıradan arabaya yay çizerek atlayan yumak.
struct YarnHop: View, Animatable {
    var progress: CGFloat
    let from: CGPoint
    let to: CGPoint
    let color: Int

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let x = from.x + (to.x - from.x) * progress
        let y = from.y + (to.y - from.y) * progress - sin(progress * .pi) * 34
        YarnBallView(color: color, size: YarnQueueView.headSize - 12 * progress)
            .position(x: x, y: y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct YarnHoppingBall: View {
    let from: CGPoint
    let to: CGPoint
    let color: Int
    let duration: Double
    @State private var progress: CGFloat = 0

    var body: some View {
        YarnHop(progress: progress, from: from, to: to, color: color)
            .onAppear { withAnimation(.easeIn(duration: duration)) { progress = 1 } }
    }
}

/// Ana sayfa kartının çizimi: yola çıkan kedi arabası ve arkasında yumaklar; araba hafifçe sallanır.
struct YarnTaxiCardArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        GeometryReader { proxy in
            let cell = min(proxy.size.height * 0.62, proxy.size.width * 0.3)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<3, id: \.self) { index in
                    YarnBallView(color: [3, 2, 1][index], size: cell * 0.42)
                        .offset(y: bounce && index == 1 ? -3 : 0)
                }
                YarnCarView(color: 0, length: 2, seats: 4, cell: cell, direction: .right)
                    .offset(y: bounce ? -2 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { bounce = true }
        }
        .accessibilityHidden(true)
    }
}
