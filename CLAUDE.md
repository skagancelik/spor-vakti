# Spor Vakti

Masa başında çalışanlara gün içinde kısa spor/hareket molası hatırlatan macOS uygulaması.
Tek Swift dosyası (`src/main.swift`, AppKit), launchd ile 5 dakikada bir çalışan `scripts/run.sh` ve `.command` betikleri.
Kullanıcıyla Türkçe konuş.

## Nerede çalışıyorsun? (önce `uname` bak)
Kullanıcı projeye çoğunlukla Claude Code'un bulut oturumlarından devam eder.
- **Bulut / Linux:** AppKit derlenmez, uygulama kurulamaz, ekran görülemez; aşağıdaki "Doğrulama" ve "Bir özellik bitince"
  adımlarındaki macOS'a özgü kısımlar (swiftc, kur.command, screencapture, preflight yolu) burada yok.
  Yapılacak iş: kodu dikkatle değiştir, varsa `bash -n scripts/run.sh` ve `scripts/run.sh --kuru` ile kabuk mantığını dene,
  dalı push et, PR aç. PR açıklamasına ve son mesaja "derlenmedi; Mac'te `git pull && ./kur.command` ile kur, `deneme.command` ile dene" yaz.
  Derlenmemiş kodu main'e merge etme; kullanıcı Mac'te deneyip onaylasın.
- **Kullanıcının Mac'i (Darwin):** aşağıdaki adımların hepsi geçerli.

## Yapı
- `src/main.swift` — her şey burada; bölümler `// MARK: -` ile ayrılır (Ayarlar, Kayıt defteri, Müzik, Hareket önerileri, Akış: soru → seans → özet, Ayar ekranı, Haftalık rapor, Menü çubuğu).
  Aynı ikili dosya argümana göre farklı ekran açar: (yok) spor sorusu, `--deneme`, `simdi`, `ayarlar`, `menu`, `rapor`, `uyku-hazirlik`, `uyku`.
- `scripts/run.sh` — ekranın açılıp açılmayacağına karar verir (saat aralığı, duraklatma, erteleme, görüşme, masadan kalkma).
- `kur.command` derler ve `~/Applications/SporVakti` altına kurar (+ `~/Applications/Spor Vakti.app`, LaunchAgent'lar). Kullanıcı verisi: `~/Library/Application Support/SporVakti` (`ayarlar` dosyası `anahtar=değer`).
- `muzik/` hazır parçalar; kurulumda `~/Applications/SporVakti/muzik`'e kopyalanır. Müzik için tek klasör var, ikincisini açma.
- `scripts/paketle.sh` Releases zip'i üretir; `dist/` git dışıdır.

## Kurallar
- Arayüzdeki her metin iki dilli: `T("Türkçe", "English")`. README de TR + EN; birini değiştirince ötekini de güncelle. Ekran görüntüleri (`docs/`) Türkçe.
- Yeni ayar eklerken `Settings.load()` ve `save()`'e birlikte ekle; `run.sh` de aynı dosyayı okur.
- Pencerelerde `sharingType = .none` kalmalı (ekran paylaşımında görünmesin).

## Doğrulama
- Derleme kapısı: `swiftc -O -o /tmp/sv src/main.swift` hatasız geçmeli.
- Zamanlama mantığı UI'sız: `SPOR_VAKTI_DATA=<geçici dizin> SPOR_VAKTI_SIMDI=HH:MM scripts/run.sh --kuru` (`SPOR_VAKTI_BOSTA=<sn>` ile boşta süresi).
- Ekranı görmek için: geçici bir kopyada `sharingType = .none` → `.readOnly` yap, derle, `SPOR_VAKTI_DATA=<geçici> SPOR_VAKTI_MUZIK=$PWD/muzik <ikili> --deneme` ile aç, `screencapture -x` ile çek. Asıl koddaki satırı değiştirme. Pencere harici ekranda açılabilir.
- Tıklama için erişilebilirlik izni yok; tıklanması gereken akışları kullanıcıya denet.

## Bir özellik bitince
1. Dal aç, commit et.
2. `./kur.command` ile kullanıcının makinesine kur.
3. PR aç ve main'e merge et (kullanıcı bunu bekler). Bu makinede PR öncesi bir hook preflight ister:
   `/Users/skagancelik/Documents/GitHub/mentornity-and-devlog/tools/pr-preflight.sh <repo>` çalıştır, sonra **ayrı bir komutta** `touch /tmp/claude-pr-check-<dal>.ok`.

## Sürüm çıkarma (yalnızca istenince)
1. `VERSION`'ı artır (PR ile).
2. `scripts/paketle.sh X.Y.Z` → `dist/SporVakti-X.Y.Z.zip` (universal, ~70 MB).
3. `gh release create vX.Y.Z dist/SporVakti-X.Y.Z.zip --target main --title "Spor Vakti X.Y.Z" --notes "<TR + EN>"` — yükleme birkaç dakika sürer, arka planda çalıştır.
