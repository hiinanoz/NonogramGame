import SwiftUI
import UIKit

/// Uygulamanın yazı boyutu, telefonun Erişilebilirlik > Yazı Boyutu ayarından bağımsız tutulur.
///
/// Oyun alanları, ızgaralar ve tahtalar ekrana sığacak şekilde çizilir; yazılar büyüyünce
/// çevresindeki düğmeler ve başlıklar da büyüyüp oyun alanını ezer, oyun oynanamaz. Bu yüzden
/// bütün ekranlar tasarlandıkları boyutta (Büyük, iOS'un varsayılanı) gösterilir. VoiceOver,
/// Kalın Yazı ve Daha Az Hareket gibi diğer erişilebilirlik ayarları etkilenmez.
enum FixedTextSize {
    static let size: DynamicTypeSize = .large
    static let category: UIContentSizeCategory = .large

    /// SwiftUI'nin `dynamicTypeSize` ayarı sayfalara (sheet), uyarılara ve UIKit ekranlarına
    /// (paylaşım, reklam, satın alma) her zaman geçmez: pencerenin özelliği de sabitlenir.
    struct WindowHook: UIViewRepresentable {
        func makeUIView(context: Context) -> HookView { HookView() }
        func updateUIView(_ uiView: HookView, context: Context) {}

        final class HookView: UIView {
            override func didMoveToWindow() {
                super.didMoveToWindow()
                guard let window else { return }
                // Aynı sahnedeki bütün pencereler (uyarılar ve sayfalar ayrı pencerede açılabilir)
                for other in window.windowScene?.windows ?? [window] {
                    other.traitOverrides.preferredContentSizeCategory = FixedTextSize.category
                }
            }
        }
    }
}
