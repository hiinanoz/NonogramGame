import Foundation

/// Rozetlerin ait olduğu oyun modu (her modun kendi "Rozetlerim" ekranı var).
enum BadgeMode: String, CaseIterable, Identifiable, Hashable {
    case collection
    case daily
    case cats
    case taxi
    case colony
    case merge
    case popper
    case code
    case tiles

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .collection: "Cat Card Collection"
        case .daily: "Daily Puzzle"
        case .cats: "Cat Puzzle"
        case .taxi: "Yarn Taxi"
        case .colony: "Paw Colony"
        case .merge: "Kitten Merge"
        case .popper: "Yarn Popper"
        case .code: "Cat Code"
        case .tiles: "Cat Tiles"
        }
    }

    /// Dar yerler (Rozetler sekmesindeki seçici) için kısa ad.
    var shortTitle: LocalizedStringResource {
        switch self {
        case .collection: "Card Collection"
        case .daily: "Daily Puzzle"
        case .cats: "Cat Puzzle"
        case .taxi: "Yarn Taxi"
        case .colony: "Paw Colony"
        case .merge: "Kitten Merge"
        case .popper: "Yarn Popper"
        case .code: "Cat Code"
        case .tiles: "Cat Tiles"
        }
    }
}

/// Oyuncunun kazanabileceği rozetler. Ham değerler kayıtta saklanır; değiştirilmemeli.
enum Badge: String, CaseIterable, Identifiable, Codable {
    // MARK: Kedi Kart Koleksiyonu
    case graduate
    case tenSolved
    case firstCard
    case fiveBreeds
    case tenBreeds
    case fifteenBreeds
    case twentyBreeds
    case allBreeds
    case firstGolden
    case threeGolden
    case tenGolden
    case fourStars
    case tenFourStars
    case perfectFive
    case perfectTen
    case perfectTwentyFive
    case fiftySolved
    case hundredSolved
    case twoHundredSolved
    case starHunter
    case fiveHundredStars
    case bigBoard

    // MARK: Günlük Bulmaca
    case dailyFirst
    case dailyStreak3
    case dailyWeek
    case dailyStreak14
    case dailyStreak30
    case dailyStreak60
    case dailyStreak100
    case daily10
    case daily25
    case daily50
    case daily100
    case daily200
    case daily365
    case dailyPerfect
    case dailyPerfect10
    case dailyFourStars
    case dailyFourStars10
    case dailyCatchUp
    case dailyCatchUp10
    case dailyWeekend
    case dailyFast
    case dailyFullWeek

    // MARK: Kedi Bulmaca
    case catFirst
    case catGraduate
    case catSolved10
    case catSolved25
    case catSolved50
    case catSolved100
    case catSolved200
    case catSolvedAll
    case catsFound100
    case catsFound500
    case catsFound1000
    case catsFound2500
    case catFlawless
    case catFlawless10
    case catFlawless50
    case catRun5
    case catRun15
    case catCombo4
    case catCombo7
    case catSharpEye
    case catGrid10
    case catGrid15
    case catScore
    case catFast

    // MARK: Yumak Taksi
    case taxiFirst
    case taxi10
    case taxi25
    case taxi50
    case taxi100
    case taxi150
    case taxi200
    case taxi250
    case taxiAll
    case taxiDistrict
    case taxiDistrict2
    case taxiDistrict3
    case taxiThreeStars
    case taxiThreeStars10
    case taxiThreeStars25
    case taxiThreeStars50
    case taxiThreeStars100
    case taxiStars100
    case taxiStars300
    case taxiPerfectDistrict

    // MARK: Pati Kolonisi
    case colonyFirst
    case colony5
    case colony10
    case colony25
    case colony50
    case colony75
    case colonyBoss
    case colonyBoss2
    case colonyBoss3
    case colonyBoss4
    case colonyAll
    case colonyThreeStars
    case colonyThreeStars10
    case colonyThreeStars25
    case colonyThreeStars50
    case colonyBossThreeStars
    case colonyPerfectRegion
    case colonyStars50
    case colonyStars150
    case colonyStars250
    // MARK: Yavru Birleştir
    case mergeSiamese
    case mergeBritish
    case mergeScottish
    case mergeRussian
    case mergePersian
    case mergeRagdoll
    case mergeBengal
    case mergeNorwegian
    case mergeMaineCoon
    case mergeAngora
    case mergeVan
    case mergeScore1k
    case mergeScore5k
    case mergeScore10k
    case mergeScore25k
    case mergeScore50k
    case mergeGames10
    case mergeGames50
    case mergeGames100
    case mergeTriple
    // MARK: Yumak Patlat
    case popperFirst
    case popper10
    case popper25
    case popper50
    case popper75
    case popper100
    case popperAll
    case popperThreeStars
    case popperThreeStars10
    case popperThreeStars25
    case popperThreeStars50
    case popperStars100
    case popperStars250
    case popperKittens10
    case popperKittens50
    case popperKittens200
    case popperShot10
    case popperShot20
    case popperRegion
    case popperPerfectRegion
    case codeFirst
    case code10
    case code25
    case code50
    case code75
    case code100
    case codeAll
    case codeThreeStars10
    case codeThreeStars50
    case codeFirstTry
    case codeInThree
    case codeInThree10
    case codeNoHints10
    case codeDailyFirst
    case codeStreak3
    case codeStreak7
    case codeStreak30
    case codeDaily50
    case codeTier
    case codeMaster
    case tilesFirst
    case tiles10
    case tiles25
    case tiles50
    case tiles75
    case tiles100
    case tilesAll
    case tilesThreeStars
    case tilesThreeStars10
    case tilesThreeStars25
    case tilesThreeStars50
    case tilesStars100
    case tilesStars300
    case tilesTriples100
    case tilesTriples500
    case tilesTriples2000
    case tilesBigBoard
    case tilesRegion
    case tilesAllRegions
    case tilesPerfectRegion

    var id: String { rawValue }

    var mode: BadgeMode {
        switch self {
        case .graduate, .tenSolved, .firstCard, .fiveBreeds, .tenBreeds, .fifteenBreeds, .twentyBreeds, .allBreeds,
             .firstGolden, .threeGolden, .tenGolden, .fourStars, .tenFourStars, .perfectFive, .perfectTen,
             .perfectTwentyFive, .fiftySolved, .hundredSolved, .twoHundredSolved, .starHunter, .fiveHundredStars, .bigBoard:
            .collection
        case .dailyFirst, .dailyStreak3, .dailyWeek, .dailyStreak14, .dailyStreak30, .dailyStreak60, .dailyStreak100,
             .daily10, .daily25, .daily50, .daily100, .daily200, .daily365, .dailyPerfect, .dailyPerfect10,
             .dailyFourStars, .dailyFourStars10, .dailyCatchUp, .dailyCatchUp10, .dailyWeekend, .dailyFast, .dailyFullWeek:
            .daily
        case .taxiFirst, .taxi10, .taxi25, .taxi50, .taxi100, .taxi150, .taxi200, .taxi250, .taxiAll,
             .taxiDistrict, .taxiDistrict2, .taxiDistrict3, .taxiThreeStars, .taxiThreeStars10, .taxiThreeStars25,
             .taxiThreeStars50, .taxiThreeStars100, .taxiStars100, .taxiStars300, .taxiPerfectDistrict:
            .taxi
        case .colonyFirst, .colony5, .colony10, .colony25, .colony50, .colony75, .colonyBoss, .colonyBoss2,
             .colonyBoss3, .colonyBoss4, .colonyAll, .colonyThreeStars, .colonyThreeStars10, .colonyThreeStars25,
             .colonyThreeStars50, .colonyBossThreeStars, .colonyPerfectRegion, .colonyStars50, .colonyStars150,
             .colonyStars250:
            .colony
        case .mergeSiamese, .mergeBritish, .mergeScottish, .mergeRussian, .mergePersian, .mergeRagdoll, .mergeBengal,
             .mergeNorwegian, .mergeMaineCoon, .mergeAngora, .mergeVan, .mergeScore1k, .mergeScore5k, .mergeScore10k,
             .mergeScore25k, .mergeScore50k, .mergeGames10, .mergeGames50, .mergeGames100, .mergeTriple:
            .merge
        case .popperFirst, .popper10, .popper25, .popper50, .popper75, .popper100, .popperAll, .popperThreeStars,
             .popperThreeStars10, .popperThreeStars25, .popperThreeStars50, .popperStars100, .popperStars250,
             .popperKittens10, .popperKittens50, .popperKittens200, .popperShot10, .popperShot20, .popperRegion,
             .popperPerfectRegion:
            .popper
        case .codeFirst, .code10, .code25, .code50, .code75, .code100, .codeAll, .codeThreeStars10, .codeThreeStars50, .codeFirstTry, .codeInThree, .codeInThree10, .codeNoHints10, .codeDailyFirst, .codeStreak3, .codeStreak7, .codeStreak30, .codeDaily50, .codeTier, .codeMaster:
            .code
        case .tilesFirst, .tiles10, .tiles25, .tiles50, .tiles75, .tiles100, .tilesAll, .tilesThreeStars, .tilesThreeStars10, .tilesThreeStars25, .tilesThreeStars50, .tilesStars100, .tilesStars300, .tilesTriples100, .tilesTriples500, .tilesTriples2000, .tilesBigBoard, .tilesRegion, .tilesAllRegions, .tilesPerfectRegion:
            .tiles
        default:
            .cats
        }
    }

    static func all(in mode: BadgeMode) -> [Badge] {
        allCases.filter { $0.mode == mode }
    }

    var icon: String {
        switch self {
        case .graduate: "graduationcap.fill"
        case .tenSolved: "flame"
        case .firstCard: "rectangle.portrait.fill"
        case .fiveBreeds: "cat.fill"
        case .tenBreeds: "pawprint.fill"
        case .fifteenBreeds: "books.vertical"
        case .twentyBreeds: "building.columns.fill"
        case .allBreeds: "books.vertical.fill"
        case .firstGolden: "crown.fill"
        case .threeGolden: "crown"
        case .tenGolden: "sparkles.rectangle.stack.fill"
        case .fourStars: "star.fill"
        case .tenFourStars: "star.square.on.square.fill"
        case .perfectFive: "sparkles"
        case .perfectTen: "hand.thumbsup.fill"
        case .perfectTwentyFive: "shield.lefthalf.filled"
        case .fiftySolved: "square.grid.3x3.fill"
        case .hundredSolved: "checkmark.seal.fill"
        case .twoHundredSolved: "trophy.fill"
        case .starHunter: "star.circle.fill"
        case .fiveHundredStars: "moon.stars.fill"
        case .bigBoard: "rectangle.split.3x3.fill"
        case .dailyFirst: "calendar"
        case .dailyStreak3: "flame"
        case .dailyWeek: "flame.fill"
        case .dailyStreak14: "flame.circle"
        case .dailyStreak30: "flame.circle.fill"
        case .dailyStreak60: "bolt.fill"
        case .dailyStreak100: "bolt.circle.fill"
        case .daily10: "10.circle.fill"
        case .daily25: "calendar.circle"
        case .daily50: "calendar.circle.fill"
        case .daily100: "rosette"
        case .daily200: "calendar.badge.checkmark"
        case .daily365: "globe.europe.africa.fill"
        case .dailyPerfect: "sun.max.fill"
        case .dailyPerfect10: "sun.horizon.fill"
        case .dailyFourStars: "star.fill"
        case .dailyFourStars10: "star.leadinghalf.filled"
        case .dailyCatchUp: "clock.arrow.circlepath"
        case .dailyCatchUp10: "arrow.uturn.backward.circle.fill"
        case .dailyWeekend: "sofa.fill"
        case .dailyFast: "hare.fill"
        case .dailyFullWeek: "gift.fill"
        case .catFirst: "cat.fill"
        case .catGraduate: "graduationcap.fill"
        case .catSolved10: "square.grid.2x2.fill"
        case .catSolved25: "square.grid.3x3.fill"
        case .catSolved50: "square.grid.4x3.fill"
        case .catSolved100: "checkmark.seal.fill"
        case .catSolved200: "trophy.fill"
        case .catSolvedAll: "crown.fill"
        case .catsFound100: "pawprint"
        case .catsFound500: "pawprint.fill"
        case .catsFound1000: "pawprint.circle"
        case .catsFound2500: "pawprint.circle.fill"
        case .catFlawless: "sparkles"
        case .catFlawless10: "sparkle"
        case .catFlawless50: "wand.and.stars"
        case .catRun5: "flame.fill"
        case .catRun15: "bolt.heart.fill"
        case .catCombo4: "bolt.fill"
        case .catCombo7: "bolt.circle.fill"
        case .catSharpEye: "eye.fill"
        case .catGrid10: "rectangle.split.3x3"
        case .catGrid15: "rectangle.split.3x3.fill"
        case .catScore: "star.circle.fill"
        case .catFast: "hare.fill"
        case .taxiFirst: "car.fill"
        case .taxi10: "car.2.fill"
        case .taxi25: "clock.fill"
        case .taxi50: "steeringwheel"
        case .taxi100: "road.lanes"
        case .taxi200: "building.2.fill"
        case .taxiAll: "crown.fill"
        case .taxiDistrict: "map.fill"
        case .taxiThreeStars: "star.fill"
        case .taxiThreeStars25: "star.square.on.square.fill"
        case .taxiThreeStars100: "star.circle.fill"
        case .taxiStars300: "sparkles"
        case .taxi150: "fuelpump.fill"
        case .taxi250: "moon.stars.fill"
        case .taxiDistrict2: "map.circle.fill"
        case .taxiDistrict3: "signpost.right.fill"
        case .taxiThreeStars10: "star.leadinghalf.filled"
        case .taxiThreeStars50: "medal.fill"
        case .taxiStars100: "star.circle"
        case .taxiPerfectDistrict: "trophy.fill"
        case .colonyFirst: "house.fill"
        case .colony10: "pawprint.fill"
        case .colony25: "point.3.connected.trianglepath.dotted"
        case .colony50: "house.and.flag.fill"
        case .colonyBoss: "shield.fill"
        case .colonyBoss3: "shield.lefthalf.filled"
        case .colonyAll: "crown.fill"
        case .colonyThreeStars: "star.fill"
        case .colonyThreeStars25: "star.square.on.square.fill"
        case .colonyStars150: "sparkles"
        case .colony5: "pawprint"
        case .colony75: "building.columns.fill"
        case .colonyBoss2: "checkmark.shield.fill"
        case .colonyBoss4: "flag.fill"
        case .colonyThreeStars10: "bolt.fill"
        case .colonyThreeStars50: "bolt.circle.fill"
        case .colonyStars50: "star.circle"
        case .colonyStars250: "moon.stars.fill"
        case .colonyPerfectRegion: "trophy.fill"
        case .colonyBossThreeStars: "hare.fill"
        case .mergeSiamese: "sparkles"
        case .mergeBritish: "cup.and.saucer.fill"
        case .mergeScottish: "ear.fill"
        case .mergeRussian: "moon.fill"
        case .mergePersian: "cloud.fill"
        case .mergeRagdoll: "bed.double.fill"
        case .mergeBengal: "leaf.fill"
        case .mergeNorwegian: "tree.fill"
        case .mergeMaineCoon: "crown.fill"
        case .mergeAngora: "star.circle.fill"
        case .mergeVan: "drop.fill"
        case .mergeScore1k: "pawprint.fill"
        case .mergeScore5k: "flame.fill"
        case .mergeScore10k: "bolt.fill"
        case .mergeScore25k: "trophy.fill"
        case .mergeScore50k: "medal.fill"
        case .mergeGames10: "gamecontroller.fill"
        case .mergeGames50: "heart.fill"
        case .mergeGames100: "house.fill"
        case .mergeTriple: "square.stack.3d.up.fill"
        case .popperFirst: "circle.hexagongrid.fill"
        case .popper10: "pawprint.fill"
        case .popper25: "scope"
        case .popper50: "target"
        case .popper75: "burst.fill"
        case .popper100: "sparkles"
        case .popperAll: "crown.fill"
        case .popperThreeStars: "star.fill"
        case .popperThreeStars10: "star.circle.fill"
        case .popperThreeStars25: "star.square.on.square.fill"
        case .popperThreeStars50: "bolt.fill"
        case .popperStars100: "moon.stars.fill"
        case .popperStars250: "sun.max.fill"
        case .popperKittens10: "cat.fill"
        case .popperKittens50: "heart.fill"
        case .popperKittens200: "house.fill"
        case .popperShot10: "flame.fill"
        case .popperShot20: "tornado"
        case .popperRegion: "map.fill"
        case .popperPerfectRegion: "trophy.fill"
        case .codeFirst: "lock.open.fill"
        case .code10: "key.fill"
        case .code25: "magnifyingglass"
        case .code50: "eyeglasses"
        case .code75: "brain.head.profile"
        case .code100: "sparkles"
        case .codeAll: "crown.fill"
        case .codeThreeStars10: "star.circle.fill"
        case .codeThreeStars50: "star.square.on.square.fill"
        case .codeFirstTry: "bolt.fill"
        case .codeInThree: "3.circle.fill"
        case .codeInThree10: "flame.fill"
        case .codeNoHints10: "lightbulb.slash.fill"
        case .codeDailyFirst: "calendar"
        case .codeStreak3: "calendar.badge.clock"
        case .codeStreak7: "calendar.badge.checkmark"
        case .codeStreak30: "medal.fill"
        case .codeDaily50: "calendar.circle.fill"
        case .codeTier: "checkmark.seal.fill"
        case .codeMaster: "trophy.fill"
        case .tilesFirst: "square.stack.3d.up.fill"
        case .tiles10: "square.grid.3x3.fill"
        case .tiles25: "rectangle.stack.fill"
        case .tiles50: "square.stack.fill"
        case .tiles75: "rosette"
        case .tiles100: "sparkles"
        case .tilesAll: "crown.fill"
        case .tilesThreeStars: "star.fill"
        case .tilesThreeStars10: "star.circle.fill"
        case .tilesThreeStars25: "eye.fill"
        case .tilesThreeStars50: "brain.head.profile"
        case .tilesStars100: "moon.stars.fill"
        case .tilesStars300: "sun.max.fill"
        case .tilesTriples100: "3.circle.fill"
        case .tilesTriples500: "3.square.fill"
        case .tilesTriples2000: "infinity"
        case .tilesBigBoard: "building.columns.fill"
        case .tilesRegion: "map.fill"
        case .tilesAllRegions: "building.2.fill"
        case .tilesPerfectRegion: "trophy.fill"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .graduate: "Graduate"
        case .tenSolved: "Warming Up"
        case .firstCard: "First Card"
        case .fiveBreeds: "Cat Collector"
        case .tenBreeds: "Cat Expert"
        case .fifteenBreeds: "Cat Scholar"
        case .twentyBreeds: "Cat Professor"
        case .allBreeds: "Cat Encyclopedia"
        case .firstGolden: "Golden Touch"
        case .threeGolden: "Golden Paws"
        case .tenGolden: "Treasure Hunter"
        case .fourStars: "Purrfect Score"
        case .tenFourStars: "Purrfectionist"
        case .perfectFive: "Flawless Five"
        case .perfectTen: "Steady Paws"
        case .perfectTwentyFive: "Untouchable"
        case .fiftySolved: "Puzzle Fan"
        case .hundredSolved: "Puzzle Master"
        case .twoHundredSolved: "Puzzle Legend"
        case .starHunter: "Star Hunter"
        case .fiveHundredStars: "Star Collector"
        case .bigBoard: "Big Thinker"
        case .dailyFirst: "Daily Debut"
        case .dailyStreak3: "Three in a Row"
        case .dailyWeek: "Daily Habit"
        case .dailyStreak14: "Two Weeks Strong"
        case .dailyStreak30: "Monthly Regular"
        case .dailyStreak60: "Unbreakable"
        case .dailyStreak100: "Century Streak"
        case .daily10: "Daily Ten"
        case .daily25: "Daily Regular"
        case .daily50: "Daily Fan"
        case .daily100: "Daily Hundred"
        case .daily200: "Daily Devotee"
        case .daily365: "A Year of Puzzles"
        case .dailyPerfect: "Flawless Day"
        case .dailyPerfect10: "Steady Hands"
        case .dailyFourStars: "Daily Star"
        case .dailyFourStars10: "Star of the Day"
        case .dailyCatchUp: "Time Traveler"
        case .dailyCatchUp10: "Catching Up"
        case .dailyWeekend: "Weekend Warrior"
        case .dailyFast: "Speedy Daily"
        case .dailyFullWeek: "Weekly Badge"
        case .catFirst: "First Whiskers"
        case .catGraduate: "Cat Puzzle Graduate"
        case .catSolved10: "Cat Spotter"
        case .catSolved25: "Cat Seeker"
        case .catSolved50: "Cat Tracker"
        case .catSolved100: "Cat Detective"
        case .catSolved200: "Cat Whisperer"
        case .catSolvedAll: "Queen of Cats"
        case .catsFound100: "Hundred Whiskers"
        case .catsFound500: "Cat Crowd"
        case .catsFound1000: "Thousand Cats"
        case .catsFound2500: "Cat Kingdom"
        case .catFlawless: "Clean Sweep"
        case .catFlawless10: "Sharp Mind"
        case .catFlawless50: "Logic Wizard"
        case .catRun5: "Hot Streak"
        case .catRun15: "On Fire"
        case .catCombo4: "Combo Cat"
        case .catCombo7: "Unstoppable"
        case .catSharpEye: "Sharp Eye"
        case .catGrid10: "Grid Master"
        case .catGrid15: "Giant Grid"
        case .catScore: "High Scorer"
        case .catFast: "Quick Paws"
        case .taxiFirst: "First Fare"
        case .taxi10: "Yarn Driver"
        case .taxi25: "Rush Hour"
        case .taxi50: "Taxi Pro"
        case .taxi100: "Road Veteran"
        case .taxi200: "City Legend"
        case .taxiAll: "Yarn Tycoon"
        case .taxiDistrict: "Neighborhood Hero"
        case .taxiThreeStars: "Smooth Ride"
        case .taxiThreeStars25: "Five-Star Driver"
        case .taxiThreeStars100: "Perfect Route"
        case .taxiStars300: "Star Taxi"
        case .taxi150: "Long Haul"
        case .taxi250: "Night Shift"
        case .taxiDistrict2: "Across Town"
        case .taxiDistrict3: "City Explorer"
        case .taxiThreeStars10: "Careful Driver"
        case .taxiThreeStars50: "Model Driver"
        case .taxiStars100: "Star Passenger"
        case .taxiPerfectDistrict: "Golden Route"
        case .colonyFirst: "Homecoming"
        case .colony10: "Yarn Builder"
        case .colony25: "Colony Leader"
        case .colony50: "Town Hero"
        case .colonyBoss: "Boss Buster"
        case .colonyBoss3: "Mouse Tamer"
        case .colonyAll: "Friends Again"
        case .colonyThreeStars: "Swift Paws"
        case .colonyThreeStars25: "Master Planner"
        case .colonyStars150: "Colony Star"
        case .colony5: "Paw Patrol"
        case .colony75: "Town Guardian"
        case .colonyBoss2: "Boss Chaser"
        case .colonyBoss4: "Mouse Whisperer"
        case .colonyThreeStars10: "Quick Thinker"
        case .colonyThreeStars50: "Lightning Paws"
        case .colonyStars50: "Rising Star"
        case .colonyStars250: "Shining Colony"
        case .colonyPerfectRegion: "Golden Region"
        case .colonyBossThreeStars: "Boss in a Flash"
        case .mergeSiamese: "First Breed"
        case .mergeBritish: "Tea Party"
        case .mergeScottish: "Folded Ears"
        case .mergeRussian: "Silver Coat"
        case .mergePersian: "Fluff Royalty"
        case .mergeRagdoll: "Floppy Friend"
        case .mergeBengal: "Little Leopard"
        case .mergeNorwegian: "Forest Walker"
        case .mergeMaineCoon: "Gentle Giant"
        case .mergeAngora: "Silky Star"
        case .mergeVan: "Odd Eyes"
        case .mergeScore1k: "Purring Start"
        case .mergeScore5k: "Busy Paws"
        case .mergeScore10k: "Merge Master"
        case .mergeScore25k: "High Scorer"
        case .mergeScore50k: "Legendary Litter"
        case .mergeGames10: "Regular Visitor"
        case .mergeGames50: "Devoted Friend"
        case .mergeGames100: "Kitten Keeper"
        case .mergeTriple: "Triple Merge"
        case .popperFirst: "First Pop"
        case .popper10: "Yarn Flinger"
        case .popper25: "Sharp Aim"
        case .popper50: "Sure Shot"
        case .popper75: "Pop Star"
        case .popper100: "Yarn Wizard"
        case .popperAll: "Every Kitten Home"
        case .popperThreeStars: "Clean Shot"
        case .popperThreeStars10: "Steady Paw"
        case .popperThreeStars25: "Precision Paw"
        case .popperThreeStars50: "Trick Shooter"
        case .popperStars100: "Starry Yarn"
        case .popperStars250: "Shining Shooter"
        case .popperKittens10: "Kitten Rescuer"
        case .popperKittens50: "Kitten Hero"
        case .popperKittens200: "Kitten Guardian"
        case .popperShot10: "Great Shot"
        case .popperShot20: "Yarn Avalanche"
        case .popperRegion: "Attic Cleared"
        case .popperPerfectRegion: "Perfect Region"
        case .codeFirst: "Code Cracker"
        case .code10: "Box Peeker"
        case .code25: "Box Detective"
        case .code50: "Sharp Whiskers"
        case .code75: "Code Whisperer"
        case .code100: "Mastermind Cat"
        case .codeAll: "Every Box Open"
        case .codeThreeStars10: "Quick Whiskers"
        case .codeThreeStars50: "Lightning Logic"
        case .codeFirstTry: "Lucky Paw"
        case .codeInThree: "Three and Done"
        case .codeInThree10: "Hot Streak Detective"
        case .codeNoHints10: "No Hints Needed"
        case .codeDailyFirst: "Daily Detective"
        case .codeStreak3: "Three Days Running"
        case .codeStreak7: "Code Week"
        case .codeStreak30: "Code Month"
        case .codeDaily50: "Code Regular"
        case .codeTier: "Stage Cleared"
        case .codeMaster: "Master of Boxes"
        case .tilesFirst: "First Triple"
        case .tiles10: "Tile Tapper"
        case .tiles25: "Tile Collector"
        case .tiles50: "Tile Expert"
        case .tiles75: "Tile Champion"
        case .tiles100: "Tile Legend"
        case .tilesAll: "Every Tile Cleared"
        case .tilesThreeStars: "No Help Needed"
        case .tilesThreeStars10: "Clear Mind"
        case .tilesThreeStars25: "Sharp Eyes"
        case .tilesThreeStars50: "Tile Sage"
        case .tilesStars100: "Starry Tiles"
        case .tilesStars300: "Shining Tiles"
        case .tilesTriples100: "Triple Trouble"
        case .tilesTriples500: "Triple Master"
        case .tilesTriples2000: "Triple Legend"
        case .tilesBigBoard: "Tall Tower"
        case .tilesRegion: "Parlor Tidied"
        case .tilesAllRegions: "Palace Keeper"
        case .tilesPerfectRegion: "Spotless Region"
        }
    }

    var detail: LocalizedStringResource {
        switch self {
        case .graduate: "Finish Muffin's School."
        case .tenSolved: "Solve 10 puzzles."
        case .firstCard: "Collect your first cat card."
        case .fiveBreeds: "Collect 5 cat breeds."
        case .tenBreeds: "Collect 10 cat breeds."
        case .fifteenBreeds: "Collect 15 cat breeds."
        case .twentyBreeds: "Collect 20 cat breeds."
        case .allBreeds: "Collect every cat breed."
        case .firstGolden: "Win your first Golden Card."
        case .threeGolden: "Win 3 Golden Cards."
        case .tenGolden: "Win 10 Golden Cards."
        case .fourStars: "Get 4 stars on a puzzle."
        case .tenFourStars: "Get 4 stars on 10 puzzles."
        case .perfectFive: "Solve 5 puzzles in a row without a mistake."
        case .perfectTen: "Solve 10 puzzles in a row without a mistake."
        case .perfectTwentyFive: "Solve 25 puzzles in a row without a mistake."
        case .fiftySolved: "Solve 50 puzzles."
        case .hundredSolved: "Solve 100 puzzles."
        case .twoHundredSolved: "Solve 200 puzzles."
        case .starHunter: "Collect 100 stars."
        case .fiveHundredStars: "Collect 500 stars."
        case .bigBoard: "Solve a puzzle 15 squares wide or bigger."
        case .dailyFirst: "Solve your first Daily Puzzle."
        case .dailyStreak3: "Solve the Daily Puzzle 3 days in a row."
        case .dailyWeek: "Solve the Daily Puzzle 7 days in a row."
        case .dailyStreak14: "Solve the Daily Puzzle 14 days in a row."
        case .dailyStreak30: "Solve the Daily Puzzle 30 days in a row."
        case .dailyStreak60: "Solve the Daily Puzzle 60 days in a row."
        case .dailyStreak100: "Solve the Daily Puzzle 100 days in a row."
        case .daily10: "Solve 10 Daily Puzzles."
        case .daily25: "Solve 25 Daily Puzzles."
        case .daily50: "Solve 50 Daily Puzzles."
        case .daily100: "Solve 100 Daily Puzzles."
        case .daily200: "Solve 200 Daily Puzzles."
        case .daily365: "Solve 365 Daily Puzzles."
        case .dailyPerfect: "Solve a Daily Puzzle without a mistake."
        case .dailyPerfect10: "Solve 10 Daily Puzzles without a mistake."
        case .dailyFourStars: "Get 4 stars on a Daily Puzzle."
        case .dailyFourStars10: "Get 4 stars on 10 Daily Puzzles."
        case .dailyCatchUp: "Solve a Daily Puzzle from a past day."
        case .dailyCatchUp10: "Solve 10 Daily Puzzles from past days."
        case .dailyWeekend: "Solve both the Saturday and Sunday puzzles of a weekend."
        case .dailyFast: "Solve a Daily Puzzle in under 3 minutes."
        case .dailyFullWeek: "Solve all 7 daily puzzles of a week, Monday to Sunday."
        case .catFirst: "Find your first cat."
        case .catGraduate: "Finish the first Cat Puzzle level."
        case .catSolved10: "Solve 10 Cat Puzzle levels."
        case .catSolved25: "Solve 25 Cat Puzzle levels."
        case .catSolved50: "Solve 50 Cat Puzzle levels."
        case .catSolved100: "Solve 100 Cat Puzzle levels."
        case .catSolved200: "Solve 200 Cat Puzzle levels."
        case .catSolvedAll: "Solve every Cat Puzzle level."
        case .catsFound100: "Find 100 cats."
        case .catsFound500: "Find 500 cats."
        case .catsFound1000: "Find 1,000 cats."
        case .catsFound2500: "Find 2,500 cats."
        case .catFlawless: "Solve a level with no mistakes and no hints."
        case .catFlawless10: "Solve 10 levels with no mistakes and no hints."
        case .catFlawless50: "Solve 50 levels with no mistakes and no hints."
        case .catRun5: "Solve 5 levels in a row with no mistakes and no hints."
        case .catRun15: "Solve 15 levels in a row with no mistakes and no hints."
        case .catCombo4: "Find 4 cats in a quick combo."
        case .catCombo7: "Find 7 cats in a quick combo."
        case .catSharpEye: "Find 25 cats after crossing out the rest of their color."
        case .catGrid10: "Solve a 10×10 level."
        case .catGrid15: "Solve a 15×15 level."
        case .catScore: "Score 100,000 points in total."
        case .catFast: "Solve a level in under a minute."
        case .taxiFirst: "Finish your first Yarn Taxi level."
        case .taxi10: "Finish 10 Yarn Taxi levels."
        case .taxi25: "Finish 25 Yarn Taxi levels."
        case .taxi50: "Finish 50 Yarn Taxi levels."
        case .taxi100: "Finish 100 Yarn Taxi levels."
        case .taxi200: "Finish 200 Yarn Taxi levels."
        case .taxiAll: "Finish every Yarn Taxi level."
        case .taxiDistrict: "Finish every level in a Yarn Taxi neighborhood."
        case .taxiThreeStars: "Get 3 stars on a Yarn Taxi level."
        case .taxiThreeStars25: "Get 3 stars on 25 Yarn Taxi levels."
        case .taxiThreeStars100: "Get 3 stars on 100 Yarn Taxi levels."
        case .taxiStars300: "Collect 300 stars in Yarn Taxi."
        case .taxi150: "Finish 150 Yarn Taxi levels."
        case .taxi250: "Finish 250 Yarn Taxi levels."
        case .taxiDistrict2: "Finish every level in 2 Yarn Taxi neighborhoods."
        case .taxiDistrict3: "Finish every level in 3 Yarn Taxi neighborhoods."
        case .taxiThreeStars10: "Get 3 stars on 10 Yarn Taxi levels."
        case .taxiThreeStars50: "Get 3 stars on 50 Yarn Taxi levels."
        case .taxiStars100: "Collect 100 stars in Yarn Taxi."
        case .taxiPerfectDistrict: "Get 3 stars on every level of a Yarn Taxi neighborhood."
        case .colonyFirst: "Win your first Paw Colony level."
        case .colony10: "Win 10 Paw Colony levels."
        case .colony25: "Win 25 Paw Colony levels."
        case .colony50: "Win 50 Paw Colony levels."
        case .colonyBoss: "Beat your first mouse boss."
        case .colonyBoss3: "Beat 3 mouse bosses."
        case .colonyAll: "Win every Paw Colony level and make friends with the mice."
        case .colonyThreeStars: "Get 3 stars on a Paw Colony level."
        case .colonyThreeStars25: "Get 3 stars on 25 Paw Colony levels."
        case .colonyStars150: "Collect 150 stars in Paw Colony."
        case .colony5: "Win 5 Paw Colony levels."
        case .colony75: "Win 75 Paw Colony levels."
        case .colonyBoss2: "Beat 2 mouse bosses."
        case .colonyBoss4: "Beat 4 mouse bosses."
        case .colonyThreeStars10: "Get 3 stars on 10 Paw Colony levels."
        case .colonyThreeStars50: "Get 3 stars on 50 Paw Colony levels."
        case .colonyStars50: "Collect 50 stars in Paw Colony."
        case .colonyStars250: "Collect 250 stars in Paw Colony."
        case .colonyPerfectRegion: "Get 3 stars on every level of a Paw Colony region."
        case .colonyBossThreeStars: "Get 3 stars against a mouse boss."
        case .mergeSiamese: "Merge your way to a Siamese in Kitten Merge."
        case .mergeBritish: "Merge your way to a British Shorthair in Kitten Merge."
        case .mergeScottish: "Merge your way to a Scottish Fold in Kitten Merge."
        case .mergeRussian: "Merge your way to a Russian Blue in Kitten Merge."
        case .mergePersian: "Merge your way to a Persian in Kitten Merge."
        case .mergeRagdoll: "Merge your way to a Ragdoll in Kitten Merge."
        case .mergeBengal: "Merge your way to a Bengal in Kitten Merge."
        case .mergeNorwegian: "Merge your way to a Norwegian Forest cat in Kitten Merge."
        case .mergeMaineCoon: "Reach the Maine Coon (2048) in Kitten Merge."
        case .mergeAngora: "Merge your way to a Turkish Angora in Kitten Merge."
        case .mergeVan: "Merge your way to a Turkish Van in Kitten Merge."
        case .mergeScore1k: "Score 1,000 points in one Kitten Merge game."
        case .mergeScore5k: "Score 5,000 points in one Kitten Merge game."
        case .mergeScore10k: "Score 10,000 points in one Kitten Merge game."
        case .mergeScore25k: "Score 25,000 points in one Kitten Merge game."
        case .mergeScore50k: "Score 50,000 points in one Kitten Merge game."
        case .mergeGames10: "Play 10 Kitten Merge games."
        case .mergeGames50: "Play 50 Kitten Merge games."
        case .mergeGames100: "Play 100 Kitten Merge games."
        case .mergeTriple: "Make 3 merges with a single swipe."
        case .popperFirst: "Win your first Yarn Popper level."
        case .popper10: "Win 10 Yarn Popper levels."
        case .popper25: "Win 25 Yarn Popper levels."
        case .popper50: "Win 50 Yarn Popper levels."
        case .popper75: "Win 75 Yarn Popper levels."
        case .popper100: "Win 100 Yarn Popper levels."
        case .popperAll: "Win every Yarn Popper level."
        case .popperThreeStars: "Get 3 stars on a Yarn Popper level."
        case .popperThreeStars10: "Get 3 stars on 10 Yarn Popper levels."
        case .popperThreeStars25: "Get 3 stars on 25 Yarn Popper levels."
        case .popperThreeStars50: "Get 3 stars on 50 Yarn Popper levels."
        case .popperStars100: "Collect 100 stars in Yarn Popper."
        case .popperStars250: "Collect 250 stars in Yarn Popper."
        case .popperKittens10: "Rescue 10 kittens in Yarn Popper."
        case .popperKittens50: "Rescue 50 kittens in Yarn Popper."
        case .popperKittens200: "Rescue 200 kittens in Yarn Popper."
        case .popperShot10: "Pop or drop 10 yarns with one shot."
        case .popperShot20: "Pop or drop 20 yarns with one shot."
        case .popperRegion: "Finish every level of a Yarn Popper region."
        case .popperPerfectRegion: "Get 3 stars on every level of a Yarn Popper region."
        case .codeFirst: "Crack your first Cat Code level."
        case .code10: "Crack 10 Cat Code levels."
        case .code25: "Crack 25 Cat Code levels."
        case .code50: "Crack 50 Cat Code levels."
        case .code75: "Crack 75 Cat Code levels."
        case .code100: "Crack 100 Cat Code levels."
        case .codeAll: "Crack every Cat Code level."
        case .codeThreeStars10: "Get 3 stars on 10 Cat Code levels."
        case .codeThreeStars50: "Get 3 stars on 50 Cat Code levels."
        case .codeFirstTry: "Crack a code with your very first guess."
        case .codeInThree: "Crack a code in 3 guesses or fewer."
        case .codeInThree10: "Crack 10 codes in 3 guesses or fewer."
        case .codeNoHints10: "Crack 10 codes without hints."
        case .codeDailyFirst: "Crack your first Daily Code."
        case .codeStreak3: "Crack the Daily Code 3 days in a row."
        case .codeStreak7: "Crack the Daily Code 7 days in a row."
        case .codeStreak30: "Crack the Daily Code 30 days in a row."
        case .codeDaily50: "Crack 50 Daily Codes."
        case .codeTier: "Finish every level of a Cat Code stage."
        case .codeMaster: "Finish every Master level of Cat Code."
        case .tilesFirst: "Win your first Cat Tiles level."
        case .tiles10: "Win 10 Cat Tiles levels."
        case .tiles25: "Win 25 Cat Tiles levels."
        case .tiles50: "Win 50 Cat Tiles levels."
        case .tiles75: "Win 75 Cat Tiles levels."
        case .tiles100: "Win 100 Cat Tiles levels."
        case .tilesAll: "Win every Cat Tiles level."
        case .tilesThreeStars: "Get 3 stars on a Cat Tiles level."
        case .tilesThreeStars10: "Get 3 stars on 10 Cat Tiles levels."
        case .tilesThreeStars25: "Get 3 stars on 25 Cat Tiles levels."
        case .tilesThreeStars50: "Get 3 stars on 50 Cat Tiles levels."
        case .tilesStars100: "Collect 100 stars in Cat Tiles."
        case .tilesStars300: "Collect 300 stars in Cat Tiles."
        case .tilesTriples100: "Match 100 triples in Cat Tiles."
        case .tilesTriples500: "Match 500 triples in Cat Tiles."
        case .tilesTriples2000: "Match 2,000 triples in Cat Tiles."
        case .tilesBigBoard: "Win a Cat Tiles level with 120 or more tiles."
        case .tilesRegion: "Finish every level of a Cat Tiles region."
        case .tilesAllRegions: "Finish every Cat Tiles region."
        case .tilesPerfectRegion: "Get 3 stars on every level of a Cat Tiles region."
        }
    }

    func isEarned(_ progress: BadgeProgress) -> Bool {
        switch self {
        case .graduate: progress.isTutorialDone
        case .tenSolved: progress.solvedCount >= 10
        case .firstCard: progress.collectedBreeds >= 1
        case .fiveBreeds: progress.collectedBreeds >= 5
        case .tenBreeds: progress.collectedBreeds >= 10
        case .fifteenBreeds: progress.collectedBreeds >= 15
        case .twentyBreeds: progress.collectedBreeds >= 20
        case .allBreeds: progress.totalBreeds > 0 && progress.collectedBreeds >= progress.totalBreeds
        case .firstGolden: progress.goldenCards >= 1
        case .threeGolden: progress.goldenCards >= 3
        case .tenGolden: progress.goldenCards >= 10
        case .fourStars: progress.hasFourStars
        case .tenFourStars: progress.fourStarCount >= 10
        case .perfectFive: progress.perfectRun >= 5
        case .perfectTen: progress.perfectRun >= 10
        case .perfectTwentyFive: progress.perfectRun >= 25
        case .fiftySolved: progress.solvedCount >= 50
        case .hundredSolved: progress.solvedCount >= 100
        case .twoHundredSolved: progress.solvedCount >= 200
        case .starHunter: progress.totalStars >= 100
        case .fiveHundredStars: progress.totalStars >= 500
        case .bigBoard: progress.largestSolvedSide >= 15
        case .dailyFirst: progress.dailySolved >= 1
        case .dailyStreak3: progress.dailyStreak >= 3
        case .dailyWeek: progress.dailyStreak >= 7
        case .dailyStreak14: progress.dailyStreak >= 14
        case .dailyStreak30: progress.dailyStreak >= 30
        case .dailyStreak60: progress.dailyStreak >= 60
        case .dailyStreak100: progress.dailyStreak >= 100
        case .daily10: progress.dailySolved >= 10
        case .daily25: progress.dailySolved >= 25
        case .daily50: progress.dailySolved >= 50
        case .daily100: progress.dailySolved >= 100
        case .daily200: progress.dailySolved >= 200
        case .daily365: progress.dailySolved >= 365
        case .dailyPerfect: progress.dailyPerfect >= 1
        case .dailyPerfect10: progress.dailyPerfect >= 10
        case .dailyFourStars: progress.dailyFourStars >= 1
        case .dailyFourStars10: progress.dailyFourStars >= 10
        case .dailyCatchUp: progress.dailyCatchUps >= 1
        case .dailyCatchUp10: progress.dailyCatchUps >= 10
        case .dailyWeekend: progress.hasDailyWeekend
        case .dailyFast: progress.fastestDaily.map { $0 < 180 } ?? false
        case .dailyFullWeek: progress.dailyFullWeeks >= 1
        case .catFirst: progress.catsFound >= 1
        case .catGraduate: progress.catLevelsSolved >= 1
        case .catSolved10: progress.catLevelsSolved >= 10
        case .catSolved25: progress.catLevelsSolved >= 25
        case .catSolved50: progress.catLevelsSolved >= 50
        case .catSolved100: progress.catLevelsSolved >= 100
        case .catSolved200: progress.catLevelsSolved >= 200
        case .catSolvedAll: progress.catLevelsTotal > 0 && progress.catLevelsSolved >= progress.catLevelsTotal
        case .catsFound100: progress.catsFound >= 100
        case .catsFound500: progress.catsFound >= 500
        case .catsFound1000: progress.catsFound >= 1000
        case .catsFound2500: progress.catsFound >= 2500
        case .catFlawless: progress.catFlawless >= 1
        case .catFlawless10: progress.catFlawless >= 10
        case .catFlawless50: progress.catFlawless >= 50
        case .catRun5: progress.catFlawlessRun >= 5
        case .catRun15: progress.catFlawlessRun >= 15
        case .catCombo4: progress.catBestCombo >= 4
        case .catCombo7: progress.catBestCombo >= 7
        case .catSharpEye: progress.catPerfectlyMarked >= 25
        case .catGrid10: progress.catLargestSolved >= 10
        case .catGrid15: progress.catLargestSolved >= 15
        case .catScore: progress.catTotalScore >= 100_000
        case .catFast: progress.catFastest.map { $0 < 60 } ?? false
        case .taxiFirst: progress.taxiLevelsSolved >= 1
        case .taxi10: progress.taxiLevelsSolved >= 10
        case .taxi25: progress.taxiLevelsSolved >= 25
        case .taxi50: progress.taxiLevelsSolved >= 50
        case .taxi100: progress.taxiLevelsSolved >= 100
        case .taxi200: progress.taxiLevelsSolved >= 200
        case .taxiAll: progress.taxiLevelsTotal > 0 && progress.taxiLevelsSolved >= progress.taxiLevelsTotal
        case .taxiDistrict: progress.taxiDistrictsDone >= 1
        case .taxiThreeStars: progress.taxiThreeStarLevels >= 1
        case .taxiThreeStars25: progress.taxiThreeStarLevels >= 25
        case .taxiThreeStars100: progress.taxiThreeStarLevels >= 100
        case .taxiStars300: progress.taxiStars >= 300
        case .taxi150: progress.taxiLevelsSolved >= 150
        case .taxi250: progress.taxiLevelsSolved >= 250
        case .taxiDistrict2: progress.taxiDistrictsDone >= 2
        case .taxiDistrict3: progress.taxiDistrictsDone >= 3
        case .taxiThreeStars10: progress.taxiThreeStarLevels >= 10
        case .taxiThreeStars50: progress.taxiThreeStarLevels >= 50
        case .taxiStars100: progress.taxiStars >= 100
        case .taxiPerfectDistrict: progress.taxiPerfectDistricts >= 1
        case .colonyFirst: progress.colonyLevelsSolved >= 1
        case .colony10: progress.colonyLevelsSolved >= 10
        case .colony25: progress.colonyLevelsSolved >= 25
        case .colony50: progress.colonyLevelsSolved >= 50
        case .colonyBoss: progress.colonyBossesBeaten >= 1
        case .colonyBoss3: progress.colonyBossesBeaten >= 3
        case .colonyAll: progress.colonyLevelsTotal > 0 && progress.colonyLevelsSolved >= progress.colonyLevelsTotal
        case .colonyThreeStars: progress.colonyThreeStarLevels >= 1
        case .colonyThreeStars25: progress.colonyThreeStarLevels >= 25
        case .colonyStars150: progress.colonyStars >= 150
        case .colony5: progress.colonyLevelsSolved >= 5
        case .colony75: progress.colonyLevelsSolved >= 75
        case .colonyBoss2: progress.colonyBossesBeaten >= 2
        case .colonyBoss4: progress.colonyBossesBeaten >= 4
        case .colonyThreeStars10: progress.colonyThreeStarLevels >= 10
        case .colonyThreeStars50: progress.colonyThreeStarLevels >= 50
        case .colonyStars50: progress.colonyStars >= 50
        case .colonyStars250: progress.colonyStars >= 250
        case .colonyPerfectRegion: progress.colonyPerfectRegions >= 1
        case .colonyBossThreeStars: progress.colonyBossThreeStars >= 1
        case .mergeSiamese: progress.mergeHighestLevel >= 2
        case .mergeBritish: progress.mergeHighestLevel >= 3
        case .mergeScottish: progress.mergeHighestLevel >= 4
        case .mergeRussian: progress.mergeHighestLevel >= 5
        case .mergePersian: progress.mergeHighestLevel >= 6
        case .mergeRagdoll: progress.mergeHighestLevel >= 7
        case .mergeBengal: progress.mergeHighestLevel >= 8
        case .mergeNorwegian: progress.mergeHighestLevel >= 9
        case .mergeMaineCoon: progress.mergeHighestLevel >= 10
        case .mergeAngora: progress.mergeHighestLevel >= 11
        case .mergeVan: progress.mergeHighestLevel >= 12
        case .mergeScore1k: progress.mergeBestScore >= 1_000
        case .mergeScore5k: progress.mergeBestScore >= 5_000
        case .mergeScore10k: progress.mergeBestScore >= 10_000
        case .mergeScore25k: progress.mergeBestScore >= 25_000
        case .mergeScore50k: progress.mergeBestScore >= 50_000
        case .mergeGames10: progress.mergeGames >= 10
        case .mergeGames50: progress.mergeGames >= 50
        case .mergeGames100: progress.mergeGames >= 100
        case .mergeTriple: progress.mergeBestCombo >= 3
        case .popperFirst: progress.popperLevelsSolved >= 1
        case .popper10: progress.popperLevelsSolved >= 10
        case .popper25: progress.popperLevelsSolved >= 25
        case .popper50: progress.popperLevelsSolved >= 50
        case .popper75: progress.popperLevelsSolved >= 75
        case .popper100: progress.popperLevelsSolved >= 100
        case .popperAll: progress.popperLevelsTotal > 0 && progress.popperLevelsSolved >= progress.popperLevelsTotal
        case .popperThreeStars: progress.popperThreeStarLevels >= 1
        case .popperThreeStars10: progress.popperThreeStarLevels >= 10
        case .popperThreeStars25: progress.popperThreeStarLevels >= 25
        case .popperThreeStars50: progress.popperThreeStarLevels >= 50
        case .popperStars100: progress.popperStars >= 100
        case .popperStars250: progress.popperStars >= 250
        case .popperKittens10: progress.popperKittensRescued >= 10
        case .popperKittens50: progress.popperKittensRescued >= 50
        case .popperKittens200: progress.popperKittensRescued >= 200
        case .popperShot10: progress.popperBestShot >= 10
        case .popperShot20: progress.popperBestShot >= 20
        case .popperRegion: progress.popperRegionsDone >= 1
        case .popperPerfectRegion: progress.popperPerfectRegions >= 1
        case .codeFirst: progress.codeLevelsSolved >= 1
        case .code10: progress.codeLevelsSolved >= 10
        case .code25: progress.codeLevelsSolved >= 25
        case .code50: progress.codeLevelsSolved >= 50
        case .code75: progress.codeLevelsSolved >= 75
        case .code100: progress.codeLevelsSolved >= 100
        case .codeAll: progress.codeLevelsTotal > 0 && progress.codeLevelsSolved >= progress.codeLevelsTotal
        case .codeThreeStars10: progress.codeThreeStarLevels >= 10
        case .codeThreeStars50: progress.codeThreeStarLevels >= 50
        case .codeFirstTry: progress.codeFirstTry >= 1
        case .codeInThree: progress.codeInThree >= 1
        case .codeInThree10: progress.codeInThree >= 10
        case .codeNoHints10: progress.codeNoHints >= 10
        case .codeDailyFirst: progress.codeDailyDays >= 1
        case .codeStreak3: progress.codeBestStreak >= 3
        case .codeStreak7: progress.codeBestStreak >= 7
        case .codeStreak30: progress.codeBestStreak >= 30
        case .codeDaily50: progress.codeDailyDays >= 50
        case .codeTier: progress.codeTiersDone >= 1
        case .codeMaster: progress.codeMasterDone
        case .tilesFirst: progress.tilesLevelsSolved >= 1
        case .tiles10: progress.tilesLevelsSolved >= 10
        case .tiles25: progress.tilesLevelsSolved >= 25
        case .tiles50: progress.tilesLevelsSolved >= 50
        case .tiles75: progress.tilesLevelsSolved >= 75
        case .tiles100: progress.tilesLevelsSolved >= 100
        case .tilesAll: progress.tilesLevelsTotal > 0 && progress.tilesLevelsSolved >= progress.tilesLevelsTotal
        case .tilesThreeStars: progress.tilesThreeStarLevels >= 1
        case .tilesThreeStars10: progress.tilesThreeStarLevels >= 10
        case .tilesThreeStars25: progress.tilesThreeStarLevels >= 25
        case .tilesThreeStars50: progress.tilesThreeStarLevels >= 50
        case .tilesStars100: progress.tilesStars >= 100
        case .tilesStars300: progress.tilesStars >= 300
        case .tilesTriples100: progress.tilesTriples >= 100
        case .tilesTriples500: progress.tilesTriples >= 500
        case .tilesTriples2000: progress.tilesTriples >= 2000
        case .tilesBigBoard: progress.tilesBigWins >= 1
        case .tilesRegion: progress.tilesRegionsDone >= 1
        case .tilesAllRegions: progress.tilesRegionsDone >= 4
        case .tilesPerfectRegion: progress.tilesPerfectRegions >= 1
        }
    }
}

/// Rozet kurallarının baktığı ilerleme özeti.
struct BadgeProgress: Equatable {
    // Kedi Kart Koleksiyonu
    var isTutorialDone = false
    var collectedBreeds = 0
    var totalBreeds = 0
    var goldenCards = 0
    var hasFourStars = false
    var fourStarCount = 0
    var perfectRun = 0
    var solvedCount = 0
    var totalStars = 0
    var largestSolvedSide = 0
    // Günlük
    var dailyStreak = 0
    var dailySolved = 0
    var dailyPerfect = 0
    var dailyFourStars = 0
    var dailyCatchUps = 0
    var hasDailyWeekend = false
    /// Pazartesiden pazara 7 günü de çözülmüş haftalar.
    var dailyFullWeeks = 0
    var fastestDaily: TimeInterval?
    // Kedi Bulmaca
    var catsFound = 0
    var catLevelsSolved = 0
    var catLevelsTotal = 0
    var catFlawless = 0
    var catFlawlessRun = 0
    var catBestCombo = 0
    var catPerfectlyMarked = 0
    var catLargestSolved = 0
    var catTotalScore = 0
    var catFastest: TimeInterval?
    // Yumak Taksi
    var taxiLevelsSolved = 0
    var taxiLevelsTotal = 0
    /// Tüm bölümleri bitmiş mahalleler.
    var taxiDistrictsDone = 0
    var taxiThreeStarLevels = 0
    var taxiStars = 0
    /// Tüm bölümleri 3 yıldızlı mahalleler.
    var taxiPerfectDistricts = 0
    // Pati Kolonisi
    var colonyLevelsSolved = 0
    var colonyLevelsTotal = 0
    /// Yenilen fare liderleri (bölgelerin son bölümleri).
    var colonyBossesBeaten = 0
    var colonyThreeStarLevels = 0
    var colonyStars = 0
    /// Tüm bölümleri 3 yıldızlı bölgeler.
    var colonyPerfectRegions = 0
    /// 3 yıldızla yenilen fare liderleri.
    var colonyBossThreeStars = 0
    // Yavru Birleştir
    var mergeBestScore = 0
    /// Ulaşılan en yüksek basamak (2: Siyam … 10: Maine Coon).
    var mergeHighestLevel = 0
    var mergeGames = 0
    /// Tek kaydırmadaki en çok birleşme.
    var mergeBestCombo = 0
    // Yumak Patlat
    var popperLevelsSolved = 0
    var popperLevelsTotal = 0
    var popperThreeStarLevels = 0
    var popperStars = 0
    var popperKittensRescued = 0
    /// Tek atışta patlayan + düşen en çok yumak.
    var popperBestShot = 0
    /// Tüm bölümleri bitmiş bölgeler.
    var popperRegionsDone = 0
    /// Tüm bölümleri 3 yıldızlı bölgeler.
    var popperPerfectRegions = 0
    // Kedi Şifresi
    var codeLevelsSolved = 0
    var codeLevelsTotal = 0
    var codeThreeStarLevels = 0
    var codeFirstTry = 0
    /// Üç ya da daha az tahminde çözülenler.
    var codeInThree = 0
    var codeNoHints = 0
    var codeDailyDays = 0
    var codeBestStreak = 0
    /// Tüm bölümleri bitmiş zorluk basamakları.
    var codeTiersDone = 0
    var codeMasterDone = false
    // Kedi Taşları
    var tilesLevelsSolved = 0
    var tilesLevelsTotal = 0
    var tilesThreeStarLevels = 0
    var tilesStars = 0
    var tilesTriples = 0
    /// 120 ya da daha çok taşlı kazanılan bölümler.
    var tilesBigWins = 0
    var tilesRegionsDone = 0
    var tilesPerfectRegions = 0
}

/// Kazanılan rozetler (kazanma tarihiyle) ve art arda hatasız çözüm sayısı. Rozetler bir kez
/// kazanılınca kalır; yalnızca "İlerlemeyi Sıfırla" siler.
@MainActor
@Observable
final class BadgeStore {
    static let earnedKey = "badges.earned"
    static let perfectRunKey = "badges.perfectRun"

    private let defaults: UserDefaults
    private(set) var earned: [Badge: Date]
    private(set) var perfectRun: Int

    init(defaults: UserDefaults) {
        self.defaults = defaults
        let stored = defaults.dictionary(forKey: Self.earnedKey) as? [String: Double] ?? [:]
        earned = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            Badge(rawValue: key).map { ($0, Date(timeIntervalSince1970: value)) }
        })
        perfectRun = defaults.integer(forKey: Self.perfectRunKey)
    }

    /// Testler ve ekran görüntüsü modu için kalıcı olmayan kayıt.
    static func inMemory() -> BadgeStore {
        let name = "badges-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return BadgeStore(defaults: defaults)
    }

    func isEarned(_ badge: Badge) -> Bool {
        earned[badge] != nil
    }

    /// Her çözümde: hatasızsa seri uzar, hatalıysa sıfırlanır.
    func recordSolve(mistakes: Int) {
        perfectRun = mistakes == 0 ? perfectRun + 1 : 0
        defaults.set(perfectRun, forKey: Self.perfectRunKey)
    }

    /// Yeni kazanılan rozetleri kaydeder ve döner (sıralı).
    @discardableResult
    func update(with progress: BadgeProgress, now: Date = Date()) -> [Badge] {
        let new = Badge.allCases.filter { !isEarned($0) && $0.isEarned(progress) }
        guard !new.isEmpty else { return [] }
        for badge in new { earned[badge] = now }
        save()
        return new
    }

    func reset() {
        earned = [:]
        perfectRun = 0
        defaults.removeObject(forKey: Self.earnedKey)
        defaults.removeObject(forKey: Self.perfectRunKey)
    }

    private func save() {
        defaults.set(Dictionary(uniqueKeysWithValues: earned.map { ($0.key.rawValue, $0.value.timeIntervalSince1970) }),
                     forKey: Self.earnedKey)
    }
}
