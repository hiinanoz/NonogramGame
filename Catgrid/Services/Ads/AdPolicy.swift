import Foundation

/// Reklam modeli (saf mantık, test edilebilir):
///
/// - Bölüm geçişlerinde reklam YOK (geçiş reklamları kaldırıldı).
/// - Ödüllü reklam yalnızca isteğe bağlı (ek can, ipucu, yardımcılar gibi).
/// - Premium tanıtımı: günün 12. bölümünden sonra, günde en fazla bir kez.
final class AdPolicy {
    static let freeCompletionsPerDay = 12

    private enum Keys {
        static let today = "ads.completionsDay"
        static let completionsToday = "ads.completionsToday"
        static let lastPromoDay = "ads.lastPremiumPromoDay"
    }

    private let defaults: UserDefaults
    private let calendar: Calendar

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current, now: Date = Date()) {
        self.defaults = defaults
        self.calendar = calendar
    }

    private func dayKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    /// Bugün bitirilen (eğitim dışı) bölüm sayısı.
    func completionsToday(now: Date = Date()) -> Int {
        defaults.string(forKey: Keys.today) == dayKey(now) ? defaults.integer(forKey: Keys.completionsToday) : 0
    }

    func registerCompletion(isTutorial: Bool, now: Date = Date()) {
        guard !isTutorial else { return }
        let today = completionsToday(now: now)
        defaults.set(dayKey(now), forKey: Keys.today)
        defaults.set(today + 1, forKey: Keys.completionsToday)
    }

    /// Premium tanıtımı gösterilmeli mi: günün ilk 12 bölümü bittiyse ve bugün gösterilmediyse.
    func isPremiumPromoDue(now: Date = Date()) -> Bool {
        completionsToday(now: now) >= Self.freeCompletionsPerDay
            && defaults.string(forKey: Keys.lastPromoDay) != dayKey(now)
    }

    func recordPremiumPromoShown(now: Date = Date()) {
        defaults.set(dayKey(now), forKey: Keys.lastPromoDay)
    }
}
