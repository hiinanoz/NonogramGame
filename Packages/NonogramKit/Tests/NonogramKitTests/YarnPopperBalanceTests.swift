import Foundation
import XCTest
@testable import NonogramKit

/// Atış tablosunu üretir: `POPPER_BALANCE=1 swift test --filter YarnPopperBalanceTests`.
/// Her bölüm için bot üç farklı renk sırasıyla oynar; üçünü de kazandığı ilk tuz seçilir.
/// Atış sayısı = botun ortanca atışı × pay (ilk bölümlerde cömert, sonlara doğru sıkı) + 1.
final class YarnPopperBalanceTests: XCTestCase {
    func testGenerateTuningTable() throws {
        guard ProcessInfo.processInfo.environment["POPPER_BALANCE"] != nil else { throw XCTSkip("POPPER_BALANCE yok") }
        var rows: [String] = []
        for number in 1...YarnPopperCatalog.levelCount {
            let t = Double(number - 1) / Double(YarnPopperCatalog.levelCount - 1)
            let slack = 1.5 - 0.3 * t
            // Hedef ortanca atış: ilk bölümlerde ~10, sonlarda ~38. Bot hedefi aşarsa başka tuz
            // denenir; hiçbiri tutmazsa en kısa süren tuz seçilir.
            let target = 10 + Int(28 * t)
            var chosen: (salt: Int, shots: Int, runs: [Int], median: Int)?
            for salt in 0..<10 {
                let level = YarnPopperCatalog.level(number, salt: salt, shots: 400)
                let seeds: [UInt64] = [UInt64(number) &* 7919 &+ 17, 11, 23]
                let runs = seeds.compactMap { YarnPopperBot.play(level, seed: $0) }
                guard runs.count == seeds.count else { continue }
                let median = runs.sorted()[1]
                let shots = max(8, Int((Double(median) * slack).rounded(.up)) + 1)
                if chosen == nil || median < chosen!.median { chosen = (salt, shots, runs, median) }
                if median <= target { break }
            }
            guard let chosen else { XCTFail("bölüm \(number): bot kazanamadı"); continue }
            rows.append("(\(chosen.salt), \(chosen.shots))")
            print("POPPER \(number) salt=\(chosen.salt) shots=\(chosen.shots) bot=\(chosen.runs)")
        }
        var lines: [String] = []
        for start in stride(from: 0, to: rows.count, by: 10) {
            lines.append("        " + rows[start..<min(start + 10, rows.count)].joined(separator: ", ") + ",")
        }
        print("POPPER_TABLE_BEGIN\n" + lines.joined(separator: "\n") + "\nPOPPER_TABLE_END")
    }
}
