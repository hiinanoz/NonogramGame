import XCTest

/// App Store ekran görüntüleri. Yalnızca "Ekran görüntüleri" iş akışında çalışır
/// (`CATGRID_SCREENSHOTS=1`); normal CI'da atlanır.
///
/// Uygulama `-screenshots` ile örnek ilerlemeyle açılır, 10 ekran (App Store sınırı) sırayla gezilir ve her biri
/// test sonucuna `<dil>_<sıra>_<ad>` adlı ek olarak kaydedilir.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testCaptureStoreScreenshots() throws {
        let environment = ProcessInfo.processInfo.environment
        guard environment["CATGRID_SCREENSHOTS"] == "1" else {
            throw XCTSkip("Yalnızca ekran görüntüsü iş akışında çalışır")
        }
        let language = environment["CATGRID_LANG"] ?? "en"
        let locale = environment["CATGRID_LOCALE"] ?? "en_US"

        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", locale, "-screenshots", "-disableAds"]
        app.launch()

        // 1. Ana sayfa: "Devam et" kartı ve modlar
        let cats = app.buttons["home.mode.cats"]
        XCTAssertTrue(cats.waitForExistence(timeout: 20))
        settle(3)
        capture("01_home")

        // 2. Kedi Taşları: 17. bölüm yarıda, tepside birkaç taş
        tapHomeMode(app, "home.mode.tiles")
        let tilesPlay = app.buttons["tiles.hub.play"]
        XCTAssertTrue(tilesPlay.waitForExistence(timeout: 20))
        settle(1.5)
        tilesPlay.tap()
        XCTAssertTrue(app.descendants(matching: .any)["tiles.left"].waitForExistence(timeout: 20))
        settle(2)
        XCTAssertEqual(app.state, .runningForeground, "Kedi Taşları açılırken uygulama kapandı")
        capture("02_tiles")
        goHome(app)

        // 2. Yavru Birleştir: Bengal'e ulaşmış, süren oyun
        tapHomeMode(app, "home.mode.merge")
        let mergeContinue = app.buttons["merge.continue"]
        let mergeStart = app.buttons["merge.start"]
        XCTAssertTrue(mergeContinue.waitForExistence(timeout: 20) || mergeStart.exists)
        settle(1.5)
        (mergeContinue.exists ? mergeContinue : mergeStart.firstMatch).tap()
        XCTAssertTrue(app.descendants(matching: .any)["merge.board"].waitForExistence(timeout: 20))
        settle(2)
        XCTAssertEqual(app.state, .runningForeground, "Yavru Birleştir açılırken uygulama kapandı")
        capture("03_merge")
        goHome(app)

        // 3. Yumak Patlat: 12. bölüm, iki atış yapılmış, yavrular tepede
        tapHomeMode(app, "home.mode.popper")
        let popperPlay = app.buttons["popper.hub.play"]
        XCTAssertTrue(popperPlay.waitForExistence(timeout: 20))
        settle(1.5)
        popperPlay.tap()
        XCTAssertTrue(app.descendants(matching: .any)["popper.board"].waitForExistence(timeout: 20))
        settle(2)
        XCTAssertEqual(app.state, .runningForeground, "Yumak Patlat açılırken uygulama kapandı")
        capture("04_popper")
        goHome(app)

        // 4. Kedi Şifresi: 22. bölüm, üç tahmin ve patiler
        tapHomeMode(app, "home.mode.code")
        let codePlay = app.buttons["code.hub.play"]
        XCTAssertTrue(codePlay.waitForExistence(timeout: 20))
        settle(1.5)
        codePlay.tap()
        XCTAssertTrue(app.descendants(matching: .any)["code.secret"].waitForExistence(timeout: 20))
        settle(2)
        XCTAssertEqual(app.state, .runningForeground, "Kedi Şifresi açılırken uygulama kapandı")
        capture("05_code")
        goHome(app)

        // 5. Yumak Taksi: 18. bölüm, birkaç araba yola çıkmış
        tapHomeMode(app, "home.mode.taxi")
        let taxiPlay = app.buttons["taxi.hub.play"]
        XCTAssertTrue(taxiPlay.waitForExistence(timeout: 20))
        settle(1.5)
        taxiPlay.tap()
        XCTAssertTrue(app.descendants(matching: .any)["taxi.lot"].waitForExistence(timeout: 20))
        settle(2.5)
        XCTAssertEqual(app.state, .runningForeground, "Yumak Taksi açılırken uygulama kapandı")
        capture("06_taxi")
        goHome(app)

        // 6. Pati Kolonisi: 9. bölüm, kediler yün yollarıyla evleri kazanıyor
        tapHomeMode(app, "home.mode.colony")
        let colonyPlay = app.buttons["paw.hub.play"]
        XCTAssertTrue(colonyPlay.waitForExistence(timeout: 20))
        settle(1.5)
        colonyPlay.tap()
        XCTAssertTrue(app.descendants(matching: .any)["paw.board"].waitForExistence(timeout: 20))
        settle(2.5)
        XCTAssertEqual(app.state, .runningForeground, "Pati Kolonisi açılırken uygulama kapandı")
        capture("07_colony")
        goHome(app)

        // 8. Kedi Bulmaca oyunu (serüven haritasından): kedilerin yarısı bulunmuş
        tapHomeMode(app, "home.mode.cats")
        let play = app.buttons["hub.continue"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        settle(1)
        play.tap()
        let catBoard = app.descendants(matching: .any)["cat.board"]
        _ = catBoard.waitForExistence(timeout: 20)
        settle(2)
        capture("08_cat_game")
        goBack(app)
        goBack(app)

        // 9. Nonogram: yarısı çözülmüş bölüm
        let collectionMode = app.buttons["home.mode.collection"]
        XCTAssertTrue(collectionMode.waitForExistence(timeout: 20))
        collectionMode.tap()
        let start = app.buttons["hub.continue"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        let board = app.descendants(matching: .any)["game.board"]
        if !board.waitForExistence(timeout: 20), start.exists {
            start.tap()
        }
        XCTAssertTrue(board.waitForExistence(timeout: 30))
        settle(2.5)
        capture("09_nonogram")
        goBack(app)
        goBack(app)

        // 10. Kart koleksiyonu
        // Geri dönüş animasyonu bitmeden dokunulursa kaçabilir: ekran açılana kadar yeniden dene
        let collection = app.buttons["home.collection"]
        XCTAssertTrue(collection.waitForExistence(timeout: 20))
        settle(1)
        // Koleksiyon önizlemesi mod kartlarının altında: görünene kadar kaydır
        // Alt menü kendi çizimimiz: düğme onun altında kalsa bile "dokunulabilir" sayılır ve dokunuş
        // Ayarlar sekmesine gider. Düğme menünün üst kenarının belirgin biçimde üstüne çıkana kadar kaydır.
        let tabBarTop = app.buttons["tab.home"].waitForExistence(timeout: 5)
            ? app.buttons["tab.home"].frame.minY - 24 : app.frame.maxY - 140
        for _ in 0..<6 where !collection.isHittable || collection.frame.maxY > tabBarTop {
            app.swipeUp(velocity: .slow)
            settle(0.8)
        }
        // Kart, BreedTile'ın birleşik erişilebilirlik öğesi yüzünden "düğme" olarak görünmeyebilir: türü ne olursa olsun ara
        let card = app.descendants(matching: .any)["collection.card.siamese"]
        for _ in 0..<3 where collection.exists {
            if collection.isHittable { collection.tap() }
            settle(1)
        }
        XCTAssertFalse(collection.exists, "Koleksiyon ekranı açılmadı")
        XCTAssertFalse(app.navigationBars["Settings"].exists || app.staticTexts["Go Premium"].exists,
                       "Dokunuş alt menüye gitti, koleksiyon yerine Ayarlar açıldı")
        if !card.waitForExistence(timeout: 6) {
            // Kartlar tembel ızgarada, üst bilgi uzunsa ekran dışında kalır: biraz kaydır
            app.swipeUp(velocity: .slow)
            settle(1)
        }
        if !card.exists {
            // Teşhis için: ekranın erişilebilirlik ağacı günlüğe
            print("COLLECTION_TREE_BEGIN\n\(app.debugDescription)\nCOLLECTION_TREE_END")
        }
        settle(1.5)
        capture("10_collection")
    }

    /// Ana sayfadaki mod kartına dokunur (gerekirse kartı görünür yapmak için kaydırır).
    private func tapHomeMode(_ app: XCUIApplication, _ identifier: String) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 20), "\(identifier) yok")
        // Alttaki kartlar sekme çubuğunun arkasında "dokunulabilir" görünebilir: kart ekranın
        // alt beşte birinden yukarı çıkana kadar kaydırılır
        let limit = app.windows.firstMatch.frame.height * 0.8
        for _ in 0..<5 where !button.isHittable || button.frame.maxY > limit {
            app.swipeUp()
            settle(0.6)
        }
        button.tap()
    }

    /// Ana sayfaya dönmenin en sağlam yolu: uygulamayı yeniden açmak. Örnek ilerleme her açılışta
    /// aynı şekilde yeniden kurulur (bellekte), açılış animasyonu `-screenshots` ile atlanır.
    private func goHome(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["home.mode.cats"].waitForExistence(timeout: 30))
        settle(1.5)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(ProcessInfo.processInfo.environment["CATGRID_LANG"] ?? "en")_\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Animasyonların bitmesi için kısa bekleme.
    private func settle(_ seconds: TimeInterval = 1.2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 5) { back.tap() }
        settle(0.6)
    }
}
