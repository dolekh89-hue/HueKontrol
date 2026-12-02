# Hue Kontrol: Bluetooth Hue ışıkları için iOS uygulaması

Philips Hue **Bluetooth** ışıklarını **Bridge olmadan**, doğrudan iPhone'dan yöneten küçük bir SwiftUI uygulaması.
İnternet ve hesap gerekmez.

## Özellikler

- **Işık ekleme:** Yakındaki Hue ışıklarını tarar, iOS eşleştirmesiyle ekler. Eklenen ışık "buradayım" diye yanıp söner.
- **Işıklar:** Aç/kapat, parlaklık, hazır renkler, beyaz tonları, özel renk, yeniden adlandırma.
- **Odalar:** Işıkları uygulamada gruplarsın (Salon, Yatak odası…) ve tek seferde yönetirsin.
- **Rutinler:** Birden fazla adımı tek dokunuşla çalıştırırsın (örn. *Film modu*).
- **Siri:** "Hue Kontrol ile Salon aç", "Hue Kontrol iyi geceler"…
- **Kestirmeler:** 7 eylem var. Saat, konum, alarm, Odak, NFC otomasyonlarında ve Eylem butonunda kullanılabilir.

## Kurulum: 3 yol

Apple, App Store dışındaki bir uygulamanın **imzalanıp** yüklenmesini istiyor. Bu adım sadece telefonla yapılamaz.
Ama Mac şart değil:

### Yol 1: Mac + Xcode (en kolay)

```bash
brew install xcodegen
cd HueKontrol && xcodegen
open HueKontrol.xcodeproj
```

Xcode'da: **Signing & Capabilities › Team** kısmından Apple ID'ni seç. Gerekirse *Bundle Identifier*'ı değiştir
(örn. `com.adin.huekontrol`). iPhone'u kabloyla bağla ve ▶︎'ye bas.
İlk seferde iPhone'da **Ayarlar › Gizlilik ve Güvenlik › Geliştirici Modu**'nu aç.

### Yol 2: Mac yok, Windows PC var (GitHub + AltStore/Sideloadly)

1. **IPA'yı GitHub derlesin:** github.com'da ücretsiz bir depo aç ve bu klasörün **içeriğini** depoya yükle.
   `project.yml` deponun kök dizininde olmalı. **Actions › IPA derle › Run workflow**'a bas.
   5–10 dakika sonra **Artifacts** altından `HueKontrol-ipa` dosyasını indir.
2. **Telefona yükle:** Windows'a **AltServer** (AltStore Classic) veya **Sideloadly** kur. Apple'ın sitesinden indirilen iTunes ve iCloud gerekir.
   iPhone'u bağla ve `.ipa`'yı kendi Apple ID'nle yükle.

### Yol 3: SideStore

SideStore kurulumu için bir kez bilgisayar gerekir (eşleştirme dosyası).
Sonrasında `.ipa`'yı telefondan yükleyip yenileyebilirsin.

> **Ücretsiz Apple ID ile:** Uygulama 7 günde bir yenilenmeli (AltStore/SideStore bunu otomatik yapar) ve
> aynı anda en fazla 3 yan yüklenmiş uygulama olabilir. Yıllık 99 $ geliştirici hesabıyla süre 1 yıl olur.

## Işık ekleme

1. Işığın elektriği açık olsun ve telefonu yaklaştır.
2. Uygulamada **Işıklar › +** ile listeden ışığa dokun.
3. iOS **"Bluetooth Eşleştirme İsteği"** gösterirse **Eşleştir**'e dokun.

**Işık eşleşmiyorsa:**

- **Hue uygulaması açıksa kapat.** Işık aynı anda tek cihaza bağlanır.
- Yeni ışıklar zaten eşleştirme modundadır. Daha önce kullanılan bir ışığı eşleştirme moduna almak için:
  Hue uygulaması › Ayarlar › Sesli asistanlar › Amazon Alexa veya Google Home › **Keşfedilebilir yap**.
- Bu da olmazsa ışığı fabrika ayarlarına döndür. Elektrik verildikten sonra birkaç dakika eşleştirme modunda kalır.
- Önceden eşleşip sorun çıkarıyorsa: iPhone **Ayarlar › Bluetooth › ışık › Bu Aygıtı Unut** de, sonra tekrar ekle.

## Siri

Apple, hazır cümlelerde uygulama adının geçmesini zorunlu tutuyor:

| Söyle | Ne yapar |
|---|---|
| "Hue Kontrol ile **Salon** aç" | Odayı veya ışığı açar |
| "Hue Kontrol ile **Masa lambası** kapat" | Odayı veya ışığı kapatır |
| "Hue Kontrol iyi geceler" | Tüm ışıkları kapatır |
| "Hue Kontrol ile **Salon** parlaklığını ayarla" | Siri yüzdeyi sorar |
| "Hue Kontrol ile ışıkları **mavi** yap" | Siri hangi oda olduğunu sorar |
| "Hue Kontrol ile **Film modu** çalıştır" | Rutini çalıştırır |

**Uygulama adı olmadan:** Kestirmeler › + › "Hue Kontrol" eylemini ekle ve kestirmeye **"Salonu aç"** adını ver.
Artık *"Hey Siri, salonu aç"* demen yeterli.

## Otomasyon (Kestirmeler › Otomasyon)

| Tetikleyici | Eylem |
|---|---|
| Günün Saati 07:00, hafta içi | Işığı Aç › Yatak odası, parlaklık 30 |
| Varış › Ev | Işığı Aç › Salon |
| Odak › Uyku açıldığında | Tüm Işıkları Kapat |
| NFC etiketi (kapı yanında) | Işığı Aç/Kapat › Antre |

**"Hemen Çalıştır"**ı seç ki sormadan çalışsın.

## Sınırlamalar (Bluetooth'tan kaynaklı)

- **Menzil yaklaşık 10 m.** Siri komutları ve otomasyonlar telefon ışıklara yakınken çalışır. Evden uzaktan kontrol edemezsin.
- Bir ışık aynı anda tek cihaza bağlanabilir. Evde başka bir telefon bağlıysa ya da Hue uygulaması açıksa bağlanılamayabilir.
- Uygulama arka plana geçince bağlantıları bırakır. Siri komutu geldiğinde 1–3 saniyede yeniden bağlanır.
- Hue'nun Bluetooth protokolü resmi olarak belgelenmemiştir. Kod, açık kaynak topluluğun (HueBLE, bleak) çözdüğü GATT kimliklerini kullanır.
  Philips bir ürün yazılımı güncellemesinde bunu değiştirebilir.

## Dosya yapısı

```
HueKontrol/
├─ project.yml                     XcodeGen tanımı
├─ .github/workflows/build-ipa.yml Mac'siz IPA derleme
├─ Config/Info.plist               Bluetooth izni, arka plan modu, Siri adları
└─ HueKontrol/
   ├─ App/                         Giriş, sekmeler
   ├─ Hue/                         Bluetooth katmanı (CoreBluetooth), renk dönüşümleri, modeller
   ├─ Store/                       Durum, kayıt, odalar, rutinler, komut katmanı
   ├─ Intents/                     Siri & Kestirmeler (App Intents)
   └─ Views/                       SwiftUI ekranları
```
