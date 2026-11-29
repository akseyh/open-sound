# OpenSound

macOS menü çubuğundan ses cihazı seçimi ve cihaz bazlı ses seviyesi. SoundSource'a basit alternatif, EQ ve efekt yok.

## Özellikler

- Menü çubuğu popover, Dock'da ikon yok
- İki ayrı select: Çıkış (hoparlör, monitör, kulaklık) ve Giriş (mikrofon)
- Her cihaz için ayrı ses seviyesi, cihaz UID'si ile saklanır
- Cihaz takılınca otomatik geçiş: Kulaklık > Monitör > Diğer > Dahili
- Harici mikrofon takılınca giriş otomatik değişir, aynı sınıfta en yeni takılan kazanır
- Elle seçim korunur, cihaz takılma/çıkarma olayında otomatik kural tekrar uygulanır
- Cihaz türü yanlış tanınırsa dişli ikonundan düzeltilebilir

## Gereksinimler

macOS 13+, Xcode komut satırı araçları.

## Derleme

```bash
cd ~/Developer/OpenSound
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

- Bazı HDMI/monitör cihazlarında donanım ses kontrolü yoktur. Bu cihazlarda slider devre dışı kalır ve uyarı gösterilir.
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
