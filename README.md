# evim — mobil

Ev arkadaşlarının ortak hayatını tek uygulamada toplayan Flutter uygulaması:
alışveriş listesi, masraflar ve borçlar, ev işleri sırası, dolap, fişler, ev panosu ve evdeki Wi-Fi.

Sunucu: [evim-backend](https://github.com/buse213/evim-backend)

## Öne çıkanlar

- **Canlı:** Biri listeye bir şey eklediğinde herkesin ekranı anında güncellenir (WebSocket).
- **Masraflar:** Eşit bölüşüm, "kim kime borçlu" özeti, ödeşme, geçmiş aylar, kategori başına aylık bütçe ve aşım uyarısı.
- **Alışverişten masrafa:** Alınanları işaretle, tutarı yaz, masraf eklensin ve liste temizlensin.
- **Ev işleri:** Sıra, işi en uzun süredir yapmamış kişiye kendiliğinden geçer. Sıra sana gelince hatırlatma gelir.
- **Fişler:** Fotoğraftan mağaza, tarih ve tutarı **telefonda** okur (ML Kit, internete gönderilmez). Garanti bitmeden hatırlatır.
- **Dolap:** Barkod okutma, son kullanma tarihi yaklaşınca bildirim.
- **Ev panosu:** Wi-Fi şifresi gibi notlar, her not için kimlerin göreceği seçilir.
- **Evdeki ağ:** Wi-Fi'a tanımadığın bir cihaz bağlanınca bildirim gelir.
- Koyu tema, Türkçe takvim, profil ve hesap silme.

## Teknolojiler

Flutter / Dart, `material_ui`, `http`, `flutter_secure_storage` (oturum anahtarı),
`google_mlkit_text_recognition`, `mobile_scanner`, `image_picker`, `flutter_local_notifications`

## Çalıştırma

1. Sunucuyu aç ([evim-backend](https://github.com/buse213/evim-backend)).
2. Telefonu USB ile bağla, USB hata ayıklamayı aç.
3. Uygulamayı kur ve bağlan:

```powershell
flutter build apk --debug   # ilk seferde ya da yeni bir paket eklenince
.\dev.bat                   # sunucuyu telefona yönlendirir, uygulamayı açıp bağlanır
```

Uygulama şimdilik sunucuya `127.0.0.1:8080` üzerinden, USB kablosu ile (`adb reverse`) ulaşıyor.

## Testler

```powershell
flutter test
```

Fiş okuyucunun mağaza, tarih ve toplamı doğru bulduğunu dener.