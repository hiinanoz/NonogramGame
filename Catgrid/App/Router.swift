import SwiftUI

enum Route: Hashable {
    /// Kedi Kart Koleksiyonu (resimli bulmacalar) modunun giriş ekranı.
    case collectionHub
    case chapters
    case chapter(id: String)
    case game(puzzleID: String)
    /// Günlük bulmaca: bugün ve önceki 10 gün.
    case daily
    case settings
    case stats
    case badges(BadgeMode)
    case collection
    /// Kedi Bulmaca modu.
    case catHub
    case catLevels
    /// Kedi Bulmaca teması (1–4): o temanın boyutlarındaki bölümler.
    case catTheme(Int)
    case catGame(levelID: String)
    case catStats
    /// Miyav Crush (3'lü eşleştirme) modu.
    case crushHub
    case crushGame(levelID: String)
    case birdHub
    case birdIsland(Int)
    case birdGame(level: Int)
    case blockHub
    /// Her açılışta yeni kimlik: ekran yeniden kurulur (yeni oyun ya da kayıttan devam).
    case blockGame(String)
    /// Yumak Taksi (park et ve bindir) modu.
    case taxiHub
    case taxiGame(level: Int)
    /// Pati Kolonisi (yün yollarıyla evleri kazanma) modu.
    case colonyHub
    case colonyGame(level: Int)
    /// Yavru Birleştir (2048 tarzı birleştirme) modu; her açılışta yeni kimlik.
    case mergeHub
    case mergeGame(String)
    /// Yumak Patlat (balon atıcı) modu.
    case popperHub
    case popperGame(level: Int)
    /// Kedi Şifresi (Mastermind tarzı çıkarım) modu.
    case codeHub
    case codeGame(level: Int)
    case codeDaily
    /// Kedi Taşları (üçlü taş eşleştirme) modu.
    case tilesHub
    case tilesGame(level: Int)
}

/// Uygulama içi gezinme yığını. Ekranlar doğrudan `NavigationLink` yerine bunu kullanır
/// ki "Sonraki Bulmaca" gibi akışlar yığını kontrollü değiştirebilsin.
@MainActor
@Observable
final class Router {
    var path: [Route] = []

    func push(_ route: Route) {
        path.append(route)
    }

    /// En üstteki ekranı değiştirir (ör. oyun → sonraki oyun); geri tuşu bir önceki listeye döner.
    func replaceTop(with route: Route) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    func pop() {
        if !path.isEmpty { path.removeLast() }
    }

    /// Ana sayfaya döner.
    func popToRoot() {
        path.removeAll()
    }
}
