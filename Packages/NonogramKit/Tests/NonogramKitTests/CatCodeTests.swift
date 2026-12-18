import XCTest
@testable import NonogramKit

final class CatCodeTests: XCTestCase {
    func testFeedbackCountsExactAndPresent() {
        XCTAssertEqual(CatCodeGame.feedback(guess: [0, 1, 2, 3], code: [0, 1, 2, 3]), .init(exact: 4, present: 0))
        XCTAssertEqual(CatCodeGame.feedback(guess: [3, 2, 1, 0], code: [0, 1, 2, 3]), .init(exact: 0, present: 4))
        XCTAssertEqual(CatCodeGame.feedback(guess: [0, 0, 1, 1], code: [0, 1, 0, 2]), .init(exact: 1, present: 2))
        // Tekrarlar fazladan sayılmaz
        XCTAssertEqual(CatCodeGame.feedback(guess: [5, 5, 5, 5], code: [5, 1, 2, 3]), .init(exact: 1, present: 0))
        XCTAssertEqual(CatCodeGame.feedback(guess: [1, 5, 5, 5], code: [5, 1, 2, 3]), .init(exact: 0, present: 2))
    }

    func testMarksFollowWordleRule() {
        XCTAssertEqual(CatCodeGame.marks(guess: [0, 1, 2], code: [0, 2, 3]), [.exact, .absent, .present])
        // Tam eşleşme önce ayrılır: ikinci 1 "var" sayılmaz
        XCTAssertEqual(CatCodeGame.marks(guess: [1, 1, 0], code: [2, 1, 3]), [.absent, .exact, .absent])
        XCTAssertEqual(CatCodeGame.marks(guess: [1, 1, 0], code: [1, 2, 1]), [.exact, .present, .absent])
    }

    func testWinAndLose() {
        var game = CatCodeGame(levelNumber: 1, rules: CatCodeCatalog.rules(for: 1), code: [0, 1, 2])
        XCTAssertNil(game.submit([0, 0, 1]), "tekrar yok kuralı")
        game.submit([1, 2, 3])
        XCTAssertEqual(game.status, .playing)
        game.submit([0, 1, 2])
        XCTAssertEqual(game.status, .won)
        XCTAssertEqual(game.stars, 3)
        var lost = CatCodeGame(levelNumber: 1, rules: CatCodeCatalog.rules(for: 1), code: [0, 1, 2])
        for _ in 0..<8 { lost.submit([3, 2, 1]) }
        XCTAssertEqual(lost.status, .lost)
        lost.addGuesses(2)
        XCTAssertEqual(lost.status, .playing)
        lost.submit([0, 1, 2])
        XCTAssertEqual(lost.status, .won)
        XCTAssertEqual(lost.stars, 1)
    }

    func testRevealBoxAndCandidates() {
        var game = CatCodeGame(levelNumber: 20, rules: CatCodeCatalog.rules(for: 20), code: [3, 1, 4, 0])
        XCTAssertEqual(game.revealBox(), 0)
        XCTAssertEqual(game.revealed[0], 3)
        XCTAssertTrue(game.candidates().allSatisfy { $0[0] == 3 })
        game.submit([1, 0, 2, 5])
        XCTAssertTrue(game.candidates().contains([3, 1, 4, 0]))
    }

    func testAllCodesCounts() {
        XCTAssertEqual(CatCodeCatalog.rules(for: 1).allCodes.count, 4 * 3 * 2)
        XCTAssertEqual(CatCodeCatalog.rules(for: 20).allCodes.count, 360)
        XCTAssertEqual(CatCodeCatalog.rules(for: 60).allCodes.count, 1296)
        XCTAssertEqual(CatCodeCatalog.rules(for: 100).allCodes.count, 32_768)
    }

    /// Çözücü her basamakta şifreyi hak içinde bulur.
    func testSolverFindsCodesWithinGuesses() {
        for number in [1, 7, 15, 16, 33, 51, 77, 91, 120] {
            var game = CatCodeCatalog.game(level: number)
            XCTAssertTrue(game.isValid(game.code), "bölüm \(number)")
            while game.status == .playing, let guess = game.bestGuess() {
                game.submit(guess)
            }
            XCTAssertEqual(game.status, .won, "bölüm \(number) \(game.guesses.count) tahmin")
        }
    }

    func testDailyIsStable() {
        XCTAssertEqual(CatCodeCatalog.daily(dayNumber: 100).code, CatCodeCatalog.daily(dayNumber: 100).code)
        XCTAssertNotEqual(CatCodeCatalog.daily(dayNumber: 100).code, CatCodeCatalog.daily(dayNumber: 101).code)
    }

    func testCodable() throws {
        var game = CatCodeCatalog.game(level: 40)
        game.submit([0, 1, 2, 3])
        XCTAssertEqual(try JSONDecoder().decode(CatCodeGame.self, from: JSONEncoder().encode(game)), game)
    }
}
