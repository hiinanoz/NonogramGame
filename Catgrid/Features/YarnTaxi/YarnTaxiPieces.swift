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

/// Yukarıdan bakış kedi arabası (yukarı bakacak şekilde çizilir, yönüne döndürülür): yuvarlak
/// gövde, önde kedi kulakları ve farlar, ön camı ve tavanında koltuk sayısı.
struct YarnCarView: View {
    let color: Int
    let length: Int
    let seats: Int
    /// Kare boyu.
    let cell: CGFloat
    var direction: YarnDirection = .up
    var riders: Int? = nil

    var body: some View {
        let width = cell * 0.78
        let height = cell * CGFloat(length) - cell * 0.18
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
        return ZStack(alignment: .top) {
            // Tekerlekler
            VStack {
                wheels(width: width)
                Spacer()
                wheels(width: width)
            }
            .padding(.vertical, height * 0.12)
            // Gövde
            RoundedRectangle(cornerRadius: width * 0.32, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(0.85), tint], startPoint: .leading, endPoint: .trailing))
                .overlay(
                    RoundedRectangle(cornerRadius: width * 0.32, style: .continuous)
                        .strokeBorder(.black.opacity(0.18), lineWidth: 1.5)
                )
            // Kedi kulakları (önde)
            HStack {
                ear(width * 0.26, tint: tint)
                Spacer()
                ear(width * 0.26, tint: tint)
            }
            .padding(.horizontal, width * 0.04)
            .offset(y: -width * 0.16)
            // Ön cam
            RoundedRectangle(cornerRadius: width * 0.14, style: .continuous)
                .fill(Color(hex: "#DFF3FF").opacity(0.95))
                .frame(width: width * 0.68, height: min(height * 0.2, width * 0.42))
                .overlay {
                    // Gidiş yönü oku
                    Image(systemName: "chevron.up")
                        .font(.system(size: width * 0.26, weight: .black))
                        .foregroundStyle(Color(hex: "#3A3340"))
                }
                .padding(.top, width * 0.2)
            // Farlar
            HStack {
                Circle().fill(Color(hex: "#FFE08A")).frame(width: width * 0.14)
                Spacer()
                Circle().fill(Color(hex: "#FFE08A")).frame(width: width * 0.14)
            }
            .padding(.horizontal, width * 0.1)
            .padding(.top, width * 0.04)
            // Tavanda koltuk sayısı ya da binenler
            VStack {
                Spacer()
                VStack(spacing: 0) {
                    Image(systemName: YarnPalette.symbol(color))
                        .font(.system(size: max(7, width * 0.2), weight: .heavy))
                    Text(verbatim: riders.map { "\($0)/\(seats)" } ?? "\(seats)")
                        .font(.system(size: max(8, width * 0.3), weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                .rotationEffect(-angle)
                Spacer()
            }
            .padding(.top, height * 0.25)
        }
    }

    private func wheels(width: CGFloat) -> some View {
        HStack {
            Capsule().fill(Color(hex: "#3A3340")).frame(width: width * 0.16, height: width * 0.3)
            Spacer()
            Capsule().fill(Color(hex: "#3A3340")).frame(width: width * 0.16, height: width * 0.3)
        }
        .padding(.horizontal, -width * 0.06)
    }

    private func ear(_ size: CGFloat, tint: Color) -> some View {
        Triangle()
            .fill(tint)
            .overlay(Triangle().fill(Color(hex: "#FFC7D6")).scaleEffect(0.5, anchor: .bottom))
            .frame(width: size, height: size * 0.9)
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

/// Durak: yan yana yerler; gelen araba ve bindirdiği yumak sayısı. Yoldaki araba varana kadar
/// gizlidir; atlayan yumak inene kadar sayı artmaz. Yer azalınca çerçeve sararır, dolunca kızarır.
struct YarnStationView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let game: YarnTaxiGame
    var travelingCars: Set<Int> = []
    var flyingSlot: Int?
    var bouncingSlot: Int?
    var bounceID = 0
    var confetti: [YarnConfettiBurst] = []
    @State private var pulse = false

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
            let slot = min(proxy.size.width / CGFloat(count), proxy.size.height * 0.7)
            HStack(spacing: 0) {
                ForEach(Array(game.station.enumerated()), id: \.offset) { index, entry in
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder((entry == nil ? warning : nil) ?? Color.white.opacity(0.75),
                                          style: StrokeStyle(lineWidth: entry == nil && warning != nil ? 3 : 2, dash: [5, 4]))
                            .frame(width: slot * 0.82, height: proxy.size.height * 0.92)
                            .scaleEffect(entry == nil && warning != nil && pulse ? 1.06 : 1)
                        if let entry {
                            YarnCarView(color: entry.car.color, length: min(entry.car.length, 2), seats: entry.car.seats,
                                        cell: slot * 0.62, riders: entry.riders - (flyingSlot == index ? 1 : 0))
                                .modifier(YarnBounce(amount: bouncingSlot == index ? CGFloat(bounceID) : 0))
                                .opacity(travelingCars.contains(entry.car.id) ? 0 : 1)
                                .id(entry.car.id)
                                .transition(.asymmetric(
                                    insertion: .identity,
                                    removal: .offset(x: proxy.size.width, y: -12).combined(with: .opacity)
                                ))
                        }
                        ForEach(confetti.filter { $0.slot == index }) { burst in
                            YarnConfettiView(color: burst.color)
                        }
                    }
                    .frame(width: proxy.size.width / CGFloat(count), height: proxy.size.height)
                }
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Station: \(game.freeSlots) free places"))
    }
}

/// Binişte arabanın kısa zıplaması.
struct YarnBounce: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let lift = -6 * abs(sin(amount * .pi))
        return ProjectionTransform(CGAffineTransform(translationX: 0, y: lift))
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
        YarnPathFollower(progress: progress, points: points) { progress, angle in
            YarnCarView(color: car.color, length: car.length, seats: car.seats, cell: cell, riders: 0)
                .scaleEffect(1 + (endScale - 1) * max(0, (progress - 0.6) / 0.4))
                .rotationEffect(angle)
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
