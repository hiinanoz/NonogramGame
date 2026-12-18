import XCTest
@testable import NonogramKit

final class PawPerfProbe: XCTestCase {
    func testProbe() {
        guard ProcessInfo.processInfo.environment["PAW_PROBE"] != nil else { return }
        for number in [9, 30, 60, 100] {
            var game = PawColonyCatalog.game(for: PawColonyCatalog.level(number))
            var bot = PawColonyBot(skill: 0.5, seed: 3)
            var maxLinks = 0
            let start = Date()
            var frames = 0
            var worst = 0.0
            while game.status == .playing, frames < 60 * 300 {
                let t0 = Date()
                game.advance(1.0 / 60)
                worst = max(worst, Date().timeIntervalSince(t0))
                frames += 1
                if frames % 30 == 0 { bot.play(&game, seconds: 0) }
                if frames % 60 == 0 { bot.play(&game, seconds: 0.5) }
                maxLinks = max(maxLinks, game.links.count)
            }
            print("PROBE level \(number) frames \(frames) status \(game.status) maxLinks \(maxLinks) total \(Date().timeIntervalSince(start)) worstFrame \(worst * 1000)ms")
        }
    }
}
