# Yeni Oyun Modları: Plan ve Ayrıntılı Analiz

Üç yeni mod, sırayla: **Yavru Birleştir**, **Yumak Patlat**, **Kedi Şifresi**. Üçü de
2000'lerin flash oyun sitelerinde ve bugün mobilde çok oynanan basit oyunlardan esinlenir. Dile
bağlı içerik yoktur (8 dilde aynı oynanır). İsim, çizim ve ses tamamen bizimdir. Orijinallerin
adını, görsellerini ya da bölümlerini kopyalamayız; yalnızca tür mekaniğini alırız.

Her mod mevcut düzeni izler:

- Oyun motoru `NonogramKit` içinde, yalnızca Foundation kullanır, `swift test` ile test edilir.
- Uygulamada `Features/<Mod>` klasörü: Model (ilerleme kaydı), GameViewModel, GameView, HubView.
- Uygulamaya bağlanma: `Route`, `RootView`, ana sayfa kartı, `ModeStyle` (renk ve kart çizimi).
- Rozetler: `BadgeMode` başına 20 rozet. Game Center sıralaması da eklenir (`GameCenterService` +
  `Tools/asc_gamecenter.py`).
- 8 dilde metinler, sesler (numpy ile üretilir), örnek veri ve ekran görüntüsü adımı.

---

## 1. Yavru Birleştir (Kitten Merge)

**Esin kaynakları:** 2048 (2014), Threes (2014), birleştirme (merge) oyunları.

### Orijinal mekanik (2048) ayrıntılı
- 4×4 tahta. Kaydırınca bütün taşlar o yöne, duvar ya da başka taş görene kadar kayar.
- Aynı değerli iki taş çarpışırsa birleşir: değer iki katına çıkar ve puana eklenir.
- **Bir taş bir hamlede en fazla bir kez birleşir.** `2 2 2 2` sola kayınca `4 4 . .` olur, `8` değil.
- Birleşme, hareket yönündeki uçtan başlar: `2 2 2` sola kayınca `4 2 .` olur.
- Tahtayı değiştiren her hamleden sonra rastgele boş bir kareye yeni taş gelir: %90 olasılıkla
  `2`, %10 olasılıkla `4`.
- Boş kare kalmazsa ve yan yana eşit taş da yoksa oyun biter. 2048'e ulaşmak "kazanmak"tır ama
  oyun sürer.
- Threes'ten alınan fikir: **sıradaki taşın önizlemesi** (stratejiyi derinleştirir, kolay anlaşılır).

### Kedi uyarlaması
- **Taşlar:** her basamak bir kedi. 1. basamak yün yumağı, 2. minik yavru, sonra 3–13. basamaklar
  koleksiyondaki türlerin portreleri (Siyam, British Shorthair, … Maine Coon). Bunlar mevcut
  `Portraits/portrait-<tür>` görselleri; türler nadirliğe göre sıralanır.
- Taşta sayı değil kedi görünür. Köşedeki küçük rozet basamağı gösterir (2, 4, 8 … erişilebilirlik
  için).
- **Hedef:** "En büyük kediye ulaş". Her yeni basamak ilk kez görüldüğünde "Yeni kedi: Siyam!"
  kartı açılır ve koleksiyon hissi verir.
- **Modlar:** sonsuz klasik oyun (en yüksek puan). İleride günlük meydan okuma eklenebilir; bu
  sürümde yok.
- **Yardımcılar** (Cat Block'taki gibi, sınırlı):
  - Geri al: oyun başına 1 ücretsiz, Premium'da 3.
  - Fırça: bir taşı kaldırır, 50 puandan sonra açılır.
  - Ödüllü reklamla +1 hak.
- **Yeni taş:** %90 en küçük, %10 bir üstü. Tahtanın üstünde "sıradaki" önizlemesi.

### Algoritma
- Tahta `[MergeTile?]` (16 eleman). `MergeTile { id, level }`. Kimlik, animasyonda taşı izlemek içindir.
- `move(direction)`, her satırı ya da sütunu hareket yönünde okur:
  1. Boş olmayanları sırayla al.
  2. Önden başlayarak eşit komşuları birleştir; birleşen taş "kullanıldı" diye işaretlenir.
  3. Yeni satırı yaz.
  4. `MergeMove { slides: [(id, from, to)], merges: [(keptID, removedID, at, newLevel)], spawned }` döner.
- Tahta değişmediyse yeni taş gelmez ve hamle sayılmaz.
- Rastgelelik tohumlu (`CrushRandom`): aynı tohum aynı oyunu verir, testler kararlı olur.
- Oyun sonu kontrolü: boş kare var mı, ya da yatay/dikey eşit komşu var mı.
- **Puan:** birleşen yeni taşın değeri (2^basamak). Bir hamlede birden çok birleşme olursa kombo
  çarpanı uygulanır (×1, ×1,5, ×2).

### Grafik ve efektler (2048 ve birleştirme oyunlarından)
- Kayma: 0,1 sn, yumuşak başlayıp yumuşak biten.
- Birleşme: "pop", ölçek 1 → 1,2 → 1 (0,15 sn), arkasında renkli halka ve küçük patiler.
- Yeni taş: kayma bittikten sonra 0 → 1 büyüyerek gelir.
- "+16" puan yazısı yukarı süzülür. Kombo olursa "Kombo ×2!".
- Yüksek basamaklarda taşın etrafında hafif ışıltı. Yeni kedi açılınca tam ekran kısa kutlama.
- Ses: birleşmede miyav, basamak yükseldikçe perde yükselir. Dokunsal geri bildirim: hafif ve orta.
- Tahta: krem kumaş zemin, yuvalar minder gibi.

### İlerleme ve rozetler
- En yüksek puan, en büyük basamak, oynanan oyun, toplam birleşme.
- Game Center: `catgrid.merge.best` (en yüksek puan).
- 20 rozet: ilk birleşme, 3–13. basamaklara ulaşma (11 rozet), 1k / 5k / 10k / 25k / 50k puan,
  10 / 50 / 100 oyun, tek hamlede 3 birleşme.

---

## 2. Yumak Patlat (Yarn Popper)

**Esin kaynakları:** Puzzle Bobble / Bust-a-Move (1994), flash dönemi Bubble Shooter (2002),
bugünün kurtarma hedefli balon oyunları.

### Orijinal mekanik ayrıntılı
- Altıgen ızgara, satırlar yarım top kaydırılır (çift satırlar 8, tek satırlar 7 top ya da kaydırmalı 8).
- Alttaki atıcıdan nişan alınır, top duvarlardan seker.
- Top bir topa ya da tavana değince en yakın boş altıgen yuvaya oturur.
- Aynı renkten 3 ya da daha fazla bağlı top patlar (taşma doldurma, flood fill).
- Patlamadan sonra tavana bağlı olmayan kümeler düşer; düşenler ek puan verir: 2^n.
- Sıradaki top görünür ve takas edilebilir. Gelen toplar yalnızca tahtada kalan renklerden seçilir.
- Puzzle Bobble'daki baskı: belli sayıda atıştan sonra tavan bir sıra iner. Top alt çizgiyi
  geçerse oyun biter.

### Kedi uyarlaması
- **Toplar:** yün yumakları (mevcut `YarnBallView` çizimi ve 8 renk, renk körleri için simgeli).
- **Hedef (bölüm modu, 150 bölüm):** tepedeki yumaklara dolanmış yavru kedileri kurtar. Kedinin
  bağlı olduğu yumaklar düşünce kedi kurtulur, sevinerek sepete atlar.
- **Atış sınırı:** kalan atışa göre yıldız. Atış biterse bölüm kaybedilir. Ek atış: ödüllü reklam
  ya da jeton.
- **Özel yumaklar:**
  - Bomba yumak: çevresindeki 1 halkayı patlatır.
  - Gökkuşağı yumak: değdiği rengin kümesini patlatır.
  - Taş yumak: patlamaz, yalnızca bağlı olduğu yer düşerse düşer.
- **Baskı:** zor bölümlerde 5 boş atıştan sonra tavan bir sıra iner.
- **Bölümler:** bölge temalarıyla (çatı katı, bahçe, …) yordamsal üretim. Desenler: üçgen, kalp,
  pati, kale. Renk sayısı 3'ten 7'ye çıkar. Her bölüm bir botla çözülebilirlik ve zorluk testinden
  geçer (Pati Kolonisi dengelemesindeki gibi).

### Algoritma
- Izgara: `row, col` ve satır kayması (`row % 2`). Komşular satırın çift/tek olmasına göre 6 yön.
  Piksel konumu: `x = col * d + (odd ? d/2 : 0) + r`, `y = row * d * 0.866 + r`.
- **Atış yolu:** sabit adımla ilerletilir (adım = yarıçap / 3; sürekli çarpışma kaçmaz).
  - Yan duvarda x yansır.
  - Tavana değince durur.
  - Merkez uzaklığı `< 0,85 · çap` olan bir topa değince durur (biraz affedici, orijinaldeki his).
- **Yerleşme:** değdiği topun boş komşularından ya da tavan satırının boş yuvalarından, topun
  konumuna en yakın olanı seçilir.
- **Eşleşme:** BFS ile aynı renkli bağlı küme bulunur; 3 ya da daha fazlaysa patlar.
- **Düşme:** tavan satırından BFS; ulaşılamayan bütün toplar düşer.
- **Nişan çizgisi:** aynı yol hesabıyla ilk sekmeye kadar noktalı çizgi. Kolay bölümlerde iki sekme
  gösterilir.
- **Sıradaki top:** tahtada kalan renklerden tohumlu rastgele seçilir.

### Grafik ve efektler
- Nişan: atıcıdan parmağa doğru noktalı çizgi. Noktalar kayar, sekme noktasında küçük parıltı.
- Uçuş: top dönerek gider. Duvara çarpınca hafif "tık" sesi ve sekme izi.
- Patlama: yumak liflere ayrılır; 6–8 renkli iplik parçası saçılır ve söner. Sesi küçük "pof".
  Patlamalar art arda sesler halinde zincirlenir.
- Düşme: yerçekimi, dönme ve hafif sekme. Alttaki sepete düşen her yumak "+20" verir.
- Kedi kurtarma: düğüm çözülür, kedi zıplar ve sepete iner, kalp patlaması. Ekranın üstündeki
  "kurtarılan kedi" sayacı büyüyerek artar.
- Tavan inişi: ekran hafif sarsılır, uyarı çizgisi kırmızı yanıp söner.
- Kombo: tek atışta 10'dan fazla top → "Harika atış!" yazısı.

### İlerleme ve rozetler
- Bölüm yıldızları, kurtarılan toplam kedi, en büyük tek düşüş.
- Game Center: `catgrid.popper.levels` (tamamlanan bölüm).
- 20 rozet: bölüm sayıları, yıldızlar, kurtarılan kedi sayısı, tek atışta 10 / 20 düşüş, bölge bitirme.

---

## 3. Kedi Şifresi (Cat Code)

**Esin kaynakları:** Mastermind (1970), Bulls and Cows (Türkiye'de "Sayı Bulmaca").

### Orijinal mekanik ayrıntılı
- Gizli şifre: 4 yuva, 6 renk, tekrar serbest. Oyuncunun 10 tahmin hakkı vardır.
- Her tahminden sonra geri bildirim verilir:
  - **Siyah:** doğru renk, doğru yer.
  - **Beyaz:** doğru renk, yanlış yer.
  - Geri bildirim sıralıdır, hangi yuvaya ait olduğu söylenmez.
- Hesap:
  - `siyah` = aynı yerde eşit olanların sayısı.
  - `toplam` = her renk için `min(şifredeki sayı, tahmindeki sayı)` değerlerinin toplamı.
  - `beyaz = toplam − siyah`.
- Knuth algoritması her şifreyi en fazla 5 tahminde bulur. İpucu sistemi bundan yararlanır.

### Kedi uyarlaması
- **Şifre:** kutulara saklanmış kediler. Kediler farklı renk ve desenli (tekir, siyah, beyaz,
  turuncu, üç renkli, siyam, gri, krem) ve hepsi kod ile çizilir.
- **Geri bildirim:**
  - Altın pati: doğru kedi, doğru kutu.
  - Gümüş pati: bu kedi var ama başka kutuda.
- **Zorluk basamakları (bölüm modu, 120 bölüm):**
  - 1–15: 3 kutu, 4 kedi, tekrar yok, **konumlu geri bildirim** (her kutunun altında; Wordle
    gibi, öğretici).
  - 16–50: 4 kutu, 6 kedi, tekrar yok, klasik sıralı patiler.
  - 51–90: 4 kutu, 6 kedi, tekrar var.
  - 91–120: 5 kutu, 8 kedi, tekrar var.
- Tahmin hakkı basamağa göre: 8–10. Yıldız: kullanılan tahmine göre.
- **Günlük şifre:** herkese aynı şifre (tarihten tohum), seri sayacı.
- **Not alma:** bir kediye uzun basınca "bu yok" diye üstü çizilir. Bu, oyuncunun çıkarımını
  kolaylaştırır ve orijinalde de oyuncuların kâğıtla yaptığı bir şeydir.
- **İpucu:** "bir kutuyu aç" (bölüm başına 1, sonrası ödüllü reklam) ya da Knuth tabanlı "en iyi tahmin".

### Algoritma
- Şifre: `[Int]`, tohumlu rastgele. Bölümler tohumla kararlıdır.
- `feedback(guess, code)`: yukarıdaki siyah/beyaz hesabı. Konumlu modda her yuva için
  `.exact`, `.present` ya da `.absent`; tekrarlarda Wordle kuralı uygulanır (önce tam eşleşmeler
  ayrılır).
- Çözücü, testler ve ipucu için:
  - Kalan olası şifre kümesi her geri bildirimle süzülür.
  - En iyi tahmin minimax ile seçilir: en kötü durumda kalan kümeyi en küçük yapan tahmin.
  - Boyutlar küçük: en fazla 8^5 = 32.768 şifre. İlk tahminler sabit tablodan alınır.

### Grafik ve efektler
- Tahta: ahşap raf, her satırda kutular. Seçilen kedi kutuya zıplayarak girer.
- Gönder: patiler tek tek, sırayla ve "pıt" sesiyle basılır (0,12 sn arayla).
- Çözülünce kutuların kapakları sırayla açılır, kediler başını çıkarıp miyavlar. Ardından konfeti
  ve yıldızlar.
- Kaybedince şifre açılır, kediler göz kırpar ("bir dahaki sefere!").
- Yanlış tahmin satırı hafifçe söner. Not alınan (üstü çizili) kediler gri ve çarpılı.

### İlerleme ve rozetler
- Bölüm yıldızları, günlük seri, ortalama tahmin sayısı.
- Game Center: `catgrid.code.levels`.
- 20 rozet: bölüm sayıları, ilk tahminde çözme, 3 tahminde çözme, günlük seri 3 / 7 / 30,
  zorluk basamağı bitirme, ipucusuz 10 bölüm.

---

## Uygulama sırası ve kontrol listesi

Her mod için sırayla:

1. Motor + birim testleri (Linux'ta `swift test`; dengeleme ve çözülebilirlik testleri).
2. Model (kayıt), görünüm modeli, oyun ekranı, mod sayfası.
3. Ana sayfa kartı, `ModeStyle` rengi ve kart çizimi, `Route`.
4. Sesler (numpy) ve dokunsal geri bildirim.
5. 20 rozet, Game Center sıralaması, `asc_gamecenter.py`.
6. 8 dilde metinler, mağaza açıklaması, "Yenilikler" metni.
7. Örnek veri ve ekran görüntüsü adımı.
8. CI yeşil → TestFlight. Mağazaya gönderim yalnızca onayla.

Ana sayfa 8 karttan 11 karta çıkıyor. Kartlar iki sütunda kalır, sayfa kaydırılır. Yeni modlar
"Yeni" etiketiyle gösterilir.

---

## Uygulama notları (yapılanlar ve plandan farklar)

- **Yavru Birleştir:** plandaki gibi. Basamaklar 14 türe kadar çıkar (Maine Coon hedef basamak).
  Yardımcılar: geri al ve fırça (oyun başına 1, Premium'da 3). Oyun bitince "son hamleyi geri al"
  kurtarması (reklam ya da Premium).
- **Yumak Patlat:**
  - Yavrular yalnızca en üst iki sırada durur; en az iki yumağa dolanmış olurlar.
  - Bir yavru, tavana bağlantısı kopunca ya da yanında hiç yumak kalmayınca kurtulur.
  - Renk sayısı en fazla 6, sıra sayısı en fazla 8. Bomba 24 yumaktan sonra dolar.
  - Atış sayıları botla ölçülür (`YarnPopperBalanceTests`, `POPPER_BALANCE=1`).
  - Hedef ortanca: ilk bölümlerde ~10 atış, sonlarda ~38 atış. Hedefi aşan bölümde başka üretim
    tuzu denenir. Pay ilk bölümlerde ×1,5, sonlarda ×1,2'dir.
- **Kedi Şifresi:**
  - İki ipucu var: "Kutu Aç" (bölüm başına 1 ücretsiz, sonrası reklam) ve "Öneri" (minimax, arka
    planda hesaplanır; reklam ya da Premium).
  - Öneri kullanılan çözüm "ipucusuz" sayılmaz.
  - Kaybedince +3 tahmin (bir kez).
  - Günlük şifre bölüm sayısına eklenmez; seri ve rozetler ayrı tutulur.

## Kedi Taşları (üçlü taş eşleştirme) — uygulama notları

- **Mekanik:** Katmanlı taşlar (yarım taş birimi, bir taş 2×2 yer kaplar; üst kat kesişiyorsa alttaki kapalı). Açık taşa dokununca 7 yerli tepsiye iner, aynı kedinin yanına yerleşir; üç aynı kedi silinir. Tepsi eşleşmeden dolarsa kayıp.
- **Güçlendiriciler:** Geri Al, Çıkar (tepsideki ilk 3 taş kenara; tepsi dolunca da oyunu sürdürür), Karıştır, İpucu. Her biri bölümde bir kez ücretsiz, sonrası ödüllü video (premium sınırsız). Yıldız: güçlendiricisiz 3, en fazla iki güçlendiriciyle 2, yoksa 1; ipucu en fazla 2 yıldız.
- **Üretim (her zaman çözülebilir):** Katmanlar soldan sağa simetrik seyreltilir, üst katlar yarım taş kayar. Rastgele "açık taşı al" sırası çıkarılır, kediler bu sıraya göre 3/6/9/12'lik bloklarda dağıtılır; her blok sırayla oynanınca tepsiyi taşırmaz (`fitsTray`).
- **Çözücü:** Derinlik öncelikli; tepsi durumu alınan taş kümesinden çıktığı için görülen durum yalnızca bit kümesi. 120 bölümün hepsi en fazla ~400 düğümde çözülür; rastgele dokunan oyuncu 6. bölümden sonra neredeyse hiç kazanamaz.
- **Görsel:** Fildişi taşlar, kart portreleri, kedi başına renk şeridi; bütün taşlar tek katmanda kimliğe göre çizilir (tahtadan tepsiye uçuş, geri alma), üçlü silinirken parlama ve yıldız patlaması.
- **Bağlantılar:** 4 bölge × 30 bölüm, 20 rozet, `catgrid.tiles.levels` sıralaması, `tiles_tap/match/shuffle` sesleri.
