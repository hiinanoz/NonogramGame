# Sıradaki güncelleme (1.3.0) listesi

1.2.0: derleme 136, 29 Ekim 2026'da incelemeye gönderildi ve yayında. 1.2.1 hiç yayınlanmadı;
onun değişiklikleri de 1.3.0'ın "Yenilikler" metnine eklendi. İki yeni mod (Yumak Taksi, Pati Kolonisi)
1–4. aşamalarla 140. derlemede TestFlight'ta; 5. aşama (aşağıda) ile sürüm 1.3.0 olur.

Güncelleme hazırlanmadan önce bu liste gözden geçirilir. Açık maddeler `Tools/release_check.py`
çıktısında ve TestFlight yükleme iş akışında hatırlatma olarak görünür. Biten madde `[x]` yapılır.

## Revizyon planı, 5. aşama (1.3.0)

- [x] **Game Center:** Yumak Taksi (`catgrid.taxi.levels`) ve Pati Kolonisi (`catgrid.colony.levels`)
  sıralamaları, 8 dilde adlarıyla (`Tools/asc_gamecenter.py`, uygulamada `GameCenterService`).
- [x] **Rozetler:** Yumak Taksi ve Pati Kolonisi için 20şer rozet; Rozetler sekmesinde kendi sekmeleri, mod
  haritalarında rozet düğmesi, bölüm sonunda "Yeni rozet".
- [x] **Sesler:** Yumak Taksi'de yumak binince yaylı "pop" (`taxi_board.wav`), dolan araba yola
  çıkarken korna (`taxi_horn.wav`); `Tools/generate_taxi_sounds.py`.
- [x] "Yenilikler" (8 dil), açıklama ve tanıtım metni, inceleme notu, sürüm 1.3.0.
- [x] Ekran görüntüleri: 10 görüntü (Yumak Taksi ve Pati Kolonisi eklendi, Kedi Bulmaca haritası çıktı),
  8 dilde başlıklar.
- [ ] **App Store Connect:** Game Center iş akışını çalıştır (iki yeni sıralama), 1.3.0 sürümünü aç,
  metinleri ve ekran görüntülerini yükle.
- [ ] **TestFlight'ta dene:** iki yeni modun rozetleri, sıralamalara skor gidişi, biniş ve korna sesleri
  (gerçek cihazda).
- [ ] İncelemeye gönder (yalnızca onaydan sonra).

## Önceki listeden açık kalan

- [ ] **TestFlight'ta dene:** dört modun ilk bölümleri ve reklam sıklığı (gerçek cihazda).

## İsteğe bağlı

- [ ] Koyu modda kedi gölgesi.
