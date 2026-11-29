# OpenSound

macOS menü çubuğundan ses cihazı seçimi ve cihaz bazlı ses seviyesi. SoundSource'a basit alternatif, EQ ve efekt yok.

Tanıtım sayfası: **[https://akseyh.github.io/open-sound/](https://akseyh.github.io/open-sound/)**

## Özellikler

- Menü çubuğu popover, Dock'da ikon yok
- İki ayrı select: Çıkış (hoparlör, monitör, kulaklık) ve Giriş (mikrofon)
- Her cihaz için ayrı ses seviyesi, cihaz UID'si ile saklanır
- Cihaz takılınca otomatik geçiş: Kulaklık > Monitör > Diğer > Dahili
- Harici mikrofon takılınca giriş otomatik değişir, aynı sınıfta en yeni takılan kazanır
- Elle seçim korunur, cihaz takılma/çıkarma olayında otomatik kural tekrar uygulanır
- Cihaz türü yanlış tanınırsa dişli ikonundan düzeltilebilir
- Donanım ses kontrolü olmayan monitörlerde yazılım ses seviyesi: monitör maksimumda kalır, ses tuşları 0'a kadar kısar ve geri artırır
- Ses tuşları her zaman uygulama tarafından yönetilir, kendi HUD göstergesi gösterilir

## Gereksinimler

macOS 14.2+, Xcode komut satırı araçları. Yazılım ses kontrolü (process tap) bu sürümden itibaren kullanılabilir.

Ses tuşlarını yönetmek için **Accessibility (Erişilebilirlik)** izni gerekir. İlk açılışta dişli ikonundan verilebilir. Sistem sesini yazılım kazancı için yakalamak macOS'in sistem sesi erişim iznini kullanır. Ad-hoc imzalı geliştirme sürümlerinde her yeniden derlemede izin yeniden verilmelidir.

## Direkt indirme

En son sürümü DMG olarak indirip `OpenSound.app` uygulamasını Uygulamalar klasörüne sürükle:

**[OpenSound-0.1.0.dmg indir](https://github.com/akseyh/open-sound/releases/download/v0.1.0/OpenSound-0.1.0.dmg)**

- macOS 14.2+ · Sürüm 0.1.0
- SHA-256: `afb86942205b7ff27dc94684e5b156710f705a718f12ba8e32f48849de56d1cd`
- Ad-hoc imzalıdır; ilk açılışta `Control` + tıklayıp **Aç** gerekebilir.

Açılış sayfası: [akseyh.github.io/open-sound](https://akseyh.github.io/open-sound/)

## Homebrew ile kurulum

```bash
brew tap akseyh/tap
brew install --cask opensound
```

Güncelleme:

```bash
brew upgrade --cask opensound
```

Uygulama ad-hoc imzalıdır. İlk açılışta macOS "bilinmeyen geliştirici" uyarısı verebilir; `Control` + tıklayıp **Aç** seçeneğiyle geçebilirsin. Developer ID + notarization eklendiğinde bu adım kalkar.

## Yayıncılar için: imzalama ve notarization

Ücretli Apple Developer Program üyeliği ve **Developer ID Application** sertifikası gerekir.

1. Sertifikayı Apple Developer hesabından oluşturup Keychain'e yükle.
2. [appleid.apple.com](https://appleid.apple.com) → *Sign-In and Security* → *App-Specific Passwords* ile bir uygulama şifresi üret.
3. notarytool kimlik bilgilerini kaydet:

   ```bash
   xcrun notarytool store-credentials "OpenSound" \
     --apple-id "APPLE_ID" --team-id "TEAM_ID" --password "APP_SPECIFIC_PASSWORD"
   ```

4. Uygulamayı ve DMG'yi imzala, notarize et, ticket'ı staple et:

   ```bash
   SIGN_IDENTITY="Developer ID Application: Ad Soyad (TEAMID)" ./scripts/notarize.sh 0.1.0
   ```

Betik hardened runtime ile imzalar, uygulamayı ayrı ayrı notarize edip ticket'ı içine gömer, ardından DMG'yi imzalayıp notarize eder ve `spctl` ile doğrular. Notarized DMG yayınlandığında kurulum notlarındaki "Control + tıkla" adımı kaldırılır.

## Derleme

```bash
git clone https://github.com/akseyh/open-sound.git
cd open-sound
swift build
./scripts/build-app.sh
open dist/OpenSound.app
```

`.app` varsayılan olarak ad-hoc imzalanır. Kendi sertifikanla imzalamak için:

```bash
SIGN_IDENTITY="Developer ID Application: Ad Soyad (TEAMID)" ./scripts/build-app.sh
```

Ücretsiz Apple ID ile imzalarsan sertifika 7 günde bir yenilenir, paid Developer Program ile 1 yıl geçerli.

## Bilinen sınırlar

- Yazılım sesi, diğer uygulamaların sesini bir process tap ile yakalayıp gain uygulayarak çıkışa gönderir. Uygulama kapanırsa ses akışı da durur; küçük bir gecikme olabilir.
- Otomatik geçiş cihaz olaylarında uygulanır. Sesi başka bir yerden (örn. sistem ayarlarından) değiştirmek uygulamanın kayıtlı değerini güncellemez.
- Uygulama bazlı ses yönlendirme kapsam dışıdır, macOS açık API sunmaz.

## Yapı

```text
Sources/OpenSound/
├── OpenSoundApp.swift          @main, MenuBarExtra
├── CoreAudio/                  CoreAudio sarmalayıcı, cihaz modeli, olay dinleme
├── AutoSwitch/                 (kural mantığı AudioManager içinde)
├── Storage/                    (UserDefaults, AudioManager içinde)
└── UI/                         Popover, cihaz grubu, satır, ayarlar
```
