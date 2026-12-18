import SwiftUI

@MainActor
struct RootView: View {
    @Environment(Router.self) private var router
    @Environment(ThemeManager.self) private var themeManager
    @Environment(AudioManager.self) private var audio
    @Environment(AdCoordinator.self) private var ads
    @Environment(StoreManager.self) private var store
    @Environment(AppModel.self) private var model
    @Environment(ReminderManager.self) private var reminders
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKeys.playMode) private var playMode = PlayMode.dopamine

    var body: some View {
        @Bindable var router = router
        @Bindable var ads = ads
        NavigationStack(path: $router.path) {
            MainTabsView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .collectionHub: CollectionHubView()
                    case .chapters: ChaptersView()
                    case .chapter(let id): ChapterView(chapterID: id)
                    case .game(let puzzleID): GameScreen(puzzleID: puzzleID)
                    case .daily: DailyHubView()
                    case .settings: SettingsView()
                    case .stats: StatsView()
                    case .badges(let mode): BadgesView(mode: mode)
                    case .collection: CollectionView()
                    case .catHub: CatHubView()
                    case .catLevels: CatLevelsView()
                    case .catTheme(let index): CatThemeLevelsView(catTheme: CatTheme(rawValue: index) ?? .spring)
                    case .catGame(let levelID): CatGameScreen(levelID: levelID)
                    case .catStats: CatStatsView()
                    case .crushHub: CrushHubView()
                    case .crushGame(let levelID): CrushGameScreen(levelID: levelID)
                    case .birdHub: BirdSortHubView()
                    case .birdIsland(let index): BirdSortPathView(island: BirdSortIsland(index: index))
                    // Kimlik bölüme bağlı: "Sonraki bölüm" ekranı yeniden kurar (yeni tahta)
                    case .blockHub: CatBlockHubView()
                    case .blockGame(let token):
                        CatBlockGameScreen(saved: model.blocks.savedGame, best: model.blocks.bestScore).id(token)
                    case .birdGame(let level): BirdSortGameScreen(levelNumber: level, saved: model.birds.savedSession(for: level)).id(level)
                    case .taxiHub: YarnTaxiHubView()
                    case .taxiGame(let level): YarnTaxiGameScreen(levelNumber: level, saved: model.taxi.savedGame(for: level)).id(level)
                    case .colonyHub: PawColonyHubView()
                    case .colonyGame(let level): PawColonyGameScreen(levelNumber: level, saved: model.colony.savedGame(for: level)).id(level)
                    case .mergeHub: KittenMergeHubView()
                    case .mergeGame(let token):
                        KittenMergeGameScreen(saved: model.merge.savedGame, best: model.merge.bestScore).id(token)
                    case .popperHub: YarnPopperHubView()
                    case .popperGame(let level):
                        YarnPopperGameScreen(levelNumber: level, saved: model.popper.savedGame(for: level)).id(level)
                    case .codeHub: CatCodeHubView()
                    case .codeGame(let level):
                        CatCodeGameScreen(levelNumber: level, day: nil, saved: model.code.savedGame(level: level, day: nil)).id(level)
                    case .codeDaily:
                        let day = model.code.todayNumber
                        CatCodeGameScreen(levelNumber: nil, day: day, saved: model.code.savedDailyGame(day: day))
                            .id("daily-\(day)")
                    case .tilesHub: CatTilesHubView()
                    case .tilesGame(let level):
                        CatTilesGameScreen(levelNumber: level, saved: model.tiles.savedGame(for: level)).id(level)
                    }
                }
        }
        // appChrome temayı okuduğu için environment'ın içinde kalmalı
        .appChrome()
        .environment(\.appTheme, themeManager.theme(for: colorScheme))
        .onAppear {
            themeManager.applyInterfaceStyle()
            audio.prepare()
            audio.setPlaylist(playMode.playlist)
            audio.startMusic()
        }
        .onChange(of: playMode) { _, mode in
            audio.setPlaylist(mode.playlist)
        }
        // Onay formu, izleme izni ve reklam SDK'sı; ekran çizildikten sonra
        .task {
            // Onay formu ve izleme izni açılış animasyonunun üstüne çıkmasın
            if !ThinksSplash.isSkipped { try? await Task.sleep(for: .seconds(3.7)) }
            await ads.start()
            // Game Center girişi, onay ve izleme pencereleri kapandıktan sonra (üst üste binmesin)
            try? await Task.sleep(for: .seconds(1.5))
            GameCenterService.shared.start { model.reportToGameCenter() }
        }
        .task { await store.start() }
        // Günün reklamsız bölümlerinden sonra Premium tanıtımı (günde en fazla bir kez)
        .sheet(isPresented: $ads.isPremiumPromoPresented) {
            PremiumPaywall(isPromo: true)
                .environment(\.appTheme, themeManager.theme(for: colorScheme))
        }
        .onChange(of: store.isPremium, initial: true) { _, removed in
            ads.interstitialsDisabled = removed
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                audio.resumeMusic()
                // Abonelik bu arada bitmiş ya da yenilenmiş olabilir
                Task { await store.refreshEntitlements() }
            } else if phase == .background {
                audio.pauseMusic()
                // Bugün oynandıysa bugünün hatırlatması atlanır
                let lastPlayed = model.lastPlayedAt
                let streak = model.dailyStreak
                Task { await reminders.reschedule(lastPlayedAt: lastPlayed, streak: streak) }
            }
        }
    }
}
