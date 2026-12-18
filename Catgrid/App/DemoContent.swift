#if DEBUG
import Foundation
import NonogramKit

/// App Store ekran görüntüleri için örnek ilerleme (yalnızca Debug, `-screenshots` ile açılınca).
///
/// Eğitim ve ilk 4 tür bitmiş (kartları koleksiyonda), (Premium içeriği gösterilmez: Altın Kart yok),
/// 5. türün zor bölümü yarıya kadar çözülmüş olarak açılır. Veriler bellekte tutulur,
/// gerçek ilerlemeye dokunulmaz.
enum DemoContent {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-screenshots")
    }

    @MainActor
    static func seed(_ model: AppModel) {
        let catalog = model.catalog
        let breeds = catalog.chapters.filter { $0.kind == .breed }
        let now = Date()
        func complete(_ puzzle: Puzzle) {
            model.record(PuzzleCompletion(puzzleID: puzzle.id, completedAt: now, elapsed: 120, mistakes: 0))
        }
        catalog.chapters.first { $0.kind == .tutorial }?.puzzles.forEach(complete)
        breeds.prefix(4).forEach { $0.puzzles.forEach(complete) }

        guard breeds.count > 4 else { return }
        let current = breeds[4]
        current.puzzles.prefix(12).forEach(complete)
        let target = current.puzzles[min(12, current.puzzles.count - 1)]
        var game = NonogramGame(puzzle: target, rules: catalog.rules(for: target))
        // Dolu karelerin yaklaşık %60'ı: oynanmakta olan bir tahta
        for (index, position) in target.solution.positions.filter({ target.solution[$0] }).enumerated() where index % 5 < 3 {
            game.mark(.filled, at: position)
        }
        model.progress.saveGame(game.snapshot)

        seedDaily(model, now: now)
        seedCats(model)
        seedModes(model)
    }

    /// Miyav Crush ve Miyav Sort: ilk bölümler 1-3 yıldızla bitmiş (tanıtım kartları görülmüş).
    /// Kedi Kutusu: rekor ve yarım kalmış, yarısı dolu bir oyun ("Devam et"). Ardından iki yeni mod.
    @MainActor
    private static func seedModes(_ model: AppModel) {
        model.crush.seedDemoProgress(completed: 13)
        let birds = model.birds
        birds.markIntroSeen()
        for level in 1...20 {
            birds.recordWin(level: level, stars: level % 5 == 2 ? 2 : 3, moves: 20)
        }

        let blocks = model.blocks
        _ = blocks.report(score: 12_540)
        var game = CatBlockGame(seed: 7)
        // Satır ya da sütun tamamlamadan ~yarısı dolu tahta: her taş alttan başlayarak ilk boş yere
        for _ in 0..<12 {
            guard let slot = game.tray.indices.first(where: { game.tray[$0] != nil }), let piece = game.tray[slot] else { break }
            let size = CatBlockGame.size
            let spot = (0..<(size * size)).reversed().lazy.map { ($0 / size, $0 % size) }.first { row, column in
                guard game.canPlace(piece, row: row, column: column) else { return false }
                var trial = game
                return trial.place(trayIndex: slot, row: row, column: column)?.lineCount == 0
            }
            guard let (row, column) = spot else { break }
            game.place(trayIndex: slot, row: row, column: column)
        }
        blocks.saveGame(game)
        seedTaxiAndColony(model)
    }

    /// Yumak Taksi: ilk 17 bölüm bitmiş, 18. bölümde birkaç araba yola çıkmış.
    /// Pati Kolonisi: ilk 8 bölüm kazanılmış (hikâye ve kurallar görülmüş), 9. bölümde kediler
    /// yün yollarını açmış.
    @MainActor
    private static func seedTaxiAndColony(_ model: AppModel) {
        let taxi = model.taxi
        taxi.markIntroSeen()
        for level in 1...17 {
            taxi.recordWin(level: level, stars: level % 6 == 4 ? 2 : 3)
        }
        var ride = YarnTaxiCatalog.game(for: YarnTaxiCatalog.level(18))
        for _ in 0..<3 {
            guard let car = YarnTaxiSolver.hint(ride) else { break }
            ride.tap(carID: car)
        }
        if ride.status == .playing {
            taxi.saveGame(YarnTaxiSavedGame(level: 18, game: ride, boostersUsed: 0))
        }

        let colony = model.colony
        colony.markStorySeen(region: 0)
        colony.markRulesSeen()
        for level in 1...8 {
            colony.recordWin(level: level, stars: level % 4 == 2 ? 2 : 3)
        }
        // Kediler tur tur en yakın kazanılabilir eve yol açar, oyun ilerletilir. Hâlâ süren turlar
        // içinden kedilerin en güçlü göründüğü an seçilir (kedi sayısı ve ev sayısı birlikte): ekranda
        // birkaç yol, kazanılmış evler ve hâlâ fare evi olan bir orta oyun.
        var battle = PawColonyCatalog.game(for: PawColonyCatalog.level(9))
        var best: (score: Double, game: PawColonyGame)?
        for _ in 0..<8 where battle.status == .playing {
            for house in battle.nodes where house.owner == .cats {
                let target = battle.nodes.filter { $0.owner != .cats }
                    .sorted { $0.position.distance(to: house.position) < $1.position.distance(to: house.position) }
                    .first { battle.outlook(from: house.id, to: $0.id) != .cannot }
                if let target { battle.link(from: house.id, to: target.id) }
            }
            battle.advance(1.5)
            guard battle.status == .playing else { break }
            let ours = battle.nodes.filter { $0.owner == .cats }
            let score = Double(ours.count) * 15 + ours.reduce(0) { $0 + $1.count }
            if score > (best?.score ?? -1) { best = (score, battle) }
        }
        if let best {
            colony.saveGame(PawColonySavedGame(level: 9, game: best.game))
        }
        seedNewModes(model)
        model.refreshBadges()
    }

    /// Yeni modlar:
    /// - Yavru Birleştir: köşe stratejisiyle oynanmış, Bengal'e ulaşmış süren bir oyun.
    /// - Yumak Patlat: ilk 11 bölüm bitmiş, 12. bölümde iki atış yapılmış.
    /// - Kedi Şifresi: ilk 21 bölüm çözülmüş, 22. bölümde üç tahmin yapılmış; 4 günlük seri.
    @MainActor
    private static func seedNewModes(_ model: AppModel) {
        let merge = model.merge
        var board = KittenMergeGame(seed: 2026)
        let order: [KittenMergeDirection] = [.down, .left, .right, .up]
        for _ in 0..<600 where !board.isOver && board.bestLevel < 7 {
            for direction in order {
                if let move = board.move(direction) {
                    merge.record(game: board, merges: move.merges.count)
                    break
                }
            }
        }
        if !board.isOver { merge.saveGame(board) }

        let popper = model.popper
        popper.markRulesSeen()
        for level in 1...11 {
            popper.recordWin(level: level, stars: level % 5 == 3 ? 2 : 3)
            popper.recordShot(rescued: min(4, 1 + level / 35), cleared: 6 + level % 7)
        }
        var shots = YarnPopperGame(level: YarnPopperCatalog.level(12))
        for angle in [78.0, 104.0] where shots.status == .playing {
            shots.shoot(angle: angle)
        }
        if shots.status == .playing { popper.saveGame(shots) }

        // Kedi Taşları: 16 bölüm kazanılmış, 17. bölüm yarıda (birkaç üçlü eşleşmiş, tepside taş var)
        let tiles = model.tiles
        tiles.markRulesSeen()
        for level in 1...16 {
            let game = CatTilesCatalog.game(for: CatTilesCatalog.level(level))
            for _ in 0..<(game.totalTiles / 3) { tiles.recordTriple() }
            tiles.recordWin(level: level, stars: level % 4 == 2 ? 2 : 3, tiles: game.totalTiles)
        }
        var tileBoard = CatTilesCatalog.game(for: CatTilesCatalog.level(17))
        if let solution = CatTilesSolver.solve(tileBoard) {
            for id in solution.tiles.prefix(14) { tileBoard.tap(id) }
        }
        if tileBoard.status == .playing { tiles.saveGame(tileBoard) }

        let code = model.code
        code.markRulesSeen()
        for level in 1...21 {
            var game = CatCodeCatalog.game(level: level)
            while game.status == .playing, game.guesses.count < (level % 3 == 1 ? 3 : 4), let guess = game.bestGuess() {
                game.submit(guess)
            }
            if game.status == .playing { game.submit(game.code) }
            if game.status == .won { code.recordWin(game: game, day: nil) }
        }
        for daysAgo in 1...4 {
            var daily = CatCodeCatalog.daily(dayNumber: code.todayNumber - daysAgo)
            daily.submit(daily.code)
            code.recordWin(game: daily, day: code.todayNumber - daysAgo)
        }
        var open = CatCodeCatalog.game(level: 22)
        for _ in 0..<3 {
            guard let guess = open.bestGuess(), guess != open.code else { break }
            open.submit(guess)
        }
        if open.status == .playing, !open.guesses.isEmpty { code.saveGame(open, day: nil) }
    }

    /// Son 6 günün günlük bulmacası çözülmüş (seri); bugünkü oynanmayı bekliyor.
    @MainActor
    private static func seedDaily(_ model: AppModel, now: Date) {
        for daysAgo in 1...6 {
            let day = DayKey(now.addingTimeInterval(-86_400 * Double(daysAgo)))
            guard model.puzzle(withID: day.puzzleID) != nil else { continue }
            model.record(PuzzleCompletion(puzzleID: day.puzzleID, completedAt: now, elapsed: 240, mistakes: daysAgo % 3 == 0 ? 1 : 0))
        }
    }

    /// Kedi Bulmaca: ilk bölümler 1-3 yıldızla bitmiş, sıradaki bölüm yarıya kadar çözülmüş.
    @MainActor
    private static func seedCats(_ model: AppModel) {
        let cats = model.cats
        let levels = cats.levels
        guard levels.count > 24 else { return }
        for (index, level) in levels.prefix(23).enumerated() {
            let mistakes = index % 4 == 1 ? 1 : (index % 7 == 3 ? 2 : 0)
            cats.record(CatPuzzleModel.Completion(
                level: level, score: 900 + index * 35, mistakes: mistakes, usedHints: false,
                elapsed: 70 + Double(index) * 4, bestCombo: 3, perfectlyMarked: 2
            ))
        }
        // Oynanan bölüm: kedilerin yarısı bulunmuş, çevrelerine X'ler konmuş
        let current = levels[23]
        var game = CatGame(level: current)
        let n = current.size
        for region in 0..<(n / 2) {
            let cat = current.catPosition(ofRegion: region)
            game.placeCat(at: cat)
            for index in CatRules.attacked(by: cat.row * n + cat.column, in: current) {
                game.paint(cross: true, at: GridPosition(row: index / n, column: index % n))
            }
        }
        cats.save(game.snapshot, for: current)
        model.refreshBadges()
    }
}
#endif
