<img src="assets/SporVakti.png" width="96" align="right" alt="Spor Vakti ikonu">

# Spor Vakti

**[Türkçe](#türkçe) · [English](#english)**

![Spor vakti](docs/1-spor-vakti.png)

---

## Türkçe

Bilgisayar başında saatler geçiyor. **Spor Vakti**, belirlediğin aralıkla (varsayılan: her saat başı) ekranı kaplar ve tek bir şey söyler: *Hareket vakti.*

Sana ne yapacağını söylemez. Ama sana sorar: **gerçekten yapıyor musun, yoksa pas mı geçiyorsun?** Pas geçersen o gün kaç kez pas geçtiğini ve kaç dakika hareketten mahrum kaldığını söyler. Kaçamak yok.

### İndirdiğinde elinde neler var

- **Hazır spor müziği.** 10 enstrümantal, enerjik parça (her biri yaklaşık 5 dk, toplam 50 dk) uygulamayla birlikte gelir. Harekete başladığın an çalmaya başlar, süre bitince kendiliğinden susar. Ayrıca müzik aramana, hesap açmana, internete gerek yok.
- **Ne yapacağını bilirsin.** Seans sırasında dakikada bir yeni, ekipmansız hareket önerisi. Öneriler nerede olduğuna ve amacına göre seçilir:

  | | Hareketsiz kalmayayım | Spor yapayım |
  |---|---|---|
  | **Ofisteyim** | Ayakta, dikkat çekmeyen hareketler: yerinde yürü, ağırlık aktar, omuz çevir, kollarını aç, boynunu esnet… | Ofiste yapılabilen spor: sandalyeden kalk-otur, masaya dayanarak şınav, duvarda otur, geriye hamle, masada plank… |
  | **Evdeyim** | Olduğun yerde kalk ve hareket et: yerinde yürü, gerin, öne sarkıl, müzikle hareket et… | Gerçek antrenman: squat, şınav, jumping jack, plank, öne hamle, köprü, dağcı… |
- **Kendi ritmin.** Kaç saat kaç dakikada bir hareket edeceğini ve her seansın kaç dakika süreceğini ayar ekranından seçersin.
- **Dürüst bir hesap.** Her seans, her pas, kaçırılan her dakika kayda geçer; `rapor.command` son 7 günü gösterir.
- **Doğru anda susar.** Görüşmedeyken, ekran paylaşırken ya da bilgisayar başında değilken araya girmez. Son aralıkta zaten masadan kalktıysan o uyarıyı atlar.
- **Menü çubuğunda.** Sonraki hareket molasının saati hep gözünün önünde; tek tıkla duraklat, ayarla ya da haftalık raporuna bak.

### Nasıl çalışır

| | |
|---|---|
| ![Soru](docs/1-spor-vakti.png) | **Belirlediğin saatlerde ve aralıkla (varsayılan 07:00–23:00, saat başı):** Tam ekran "Hareket vakti." Bugünkü durumun altta: seans, dakika, pas. Sağ üstteki **Ayarlar** (ya da `A`) ile saatleri, aralığı, süreyi ve müziği oradan değiştirebilirsin; yeni süre hemen geçerli olur. |
| | **Şimdi olmuyorsa:** **5 dk ertele** (ya da `E`), ardından "Emin misin?" ekranında **Evet, ertele**. Pas sayılmaz; uyarı 5 dk sonra gelir ve o günün düzeni de 5 dk kayar (14:00 ertelendiyse 14:05, sonraki 15:05). Her erteleme 5 dk daha kaydırır; ertesi gün saat başına döner. |
| ![Emin misin](docs/2-emin-misin.png) | **Pas geçmek istersen:** "Emin misin? Bugün 2. pas olacak. Bugün toplam 20 dakika hareketten mahrum kalacaksın." **Evet, pas geç** düğmesine basınca pas kaydedilir. **Harekete başla** her zaman orada; **Geri dön** (ya da `Esc`) soruya döner. |
| ![Seans](docs/3-seans.png) | **Başlıyorum dersen:** Geri sayım başlar (varsayılan 10 dk), **hareket müziği çalmaya başlar** ve ekranda dakikada bir yeni **hareket önerisi** belirir (sıradaki de yazar). **Sonraki parça** (ya da `N`) ile şarkı değiştirirsin; kendi müziğini dinliyorsan **Müziği kapat** (ya da `K`) uygulamanın müziğini susturur, **Müziği aç** ile geri gelir; süre bitince müzik yavaşça susar. Telefon mu çaldı? **Duraklat** (ya da `Boşluk`) sayacı, hareketi ve müziği dondurur; **Devam et** ile kaldığın yerden sürersin. Erken bitirirsen eksik kalan dakikalar da sayılır. **Küçült** (ya da `M`) ile ekran köşede küçük bir sayaca dönüşür: müzik açabilir, bilgisayarı kullanabilirsin; seans sürer, pas sayılmaz. Süre bitince tam ekran geri gelir. |
| ![Tamamlandı](docs/4-tamamlandi.png) | **Bitince:** Bugün kaçıncı seans olduğu ve toplam hareket süresi. |
| ![Uyku hazırlığı](docs/5-uyku-hazirlik.png) | **Bitişten 30 dk sonra (varsayılan 23:30):** "Uyumak için hazırlıklarını yap." (Uyku uyarıları ayarlardan kapatılabilir.) |
| ![Uyku vakti](docs/6-uyku-vakti.png) | **Bitişten 1 saat sonra (varsayılan 00:00):** "Uyku vakti." Gece uyarıları yalnızca **Tamam** ile kapanır. |

### Menü çubuğu

Kurulumdan sonra menü çubuğunda koşan adam simgesi ve sonraki hareket molasının saati görünür (duraklatılmışsa ⏸). Tıklayınca:

- Sonraki hareket ne zaman, bugün kaç seans ve kaç dakika yaptın, kaç gündür her gün hareket ediyorsun (seri)
- **Şimdi hareket et**: saati beklemeden başla
- **1 saat duraklat** / **Bugünlük duraklat** / **Devam et**
- **Ayarlar…**
- **Haftalık rapor…**: son 7 günün grafiği (hareket ve kaçırılan dakikalar), toplamlar ve serin

Simge her girişte kendiliğinden açılır. "Menü çubuğundan kaldır" dersen bir sonraki girişe kadar gizlenir; hareket uyarıları bundan etkilenmez.

### Ne zaman görünmez

- **Toplantıdayken:** Kamera açıksa (uygulamada ya da tarayıcıda, ör. Google Meet), Zoom toplantısı sürüyorsa ya da bir görüşme uygulaması/tarayıcı mikrofonu kullanıyorsa uyarı açılmaz. Siri'nin "Hey Siri" dinlemesi ve dikte gibi sistem servisleri görüşme sayılmaz.
- **Ekran paylaşırken:** Zoom paylaşımı ya da Chrome'un paylaşım çubuğu varsa uyarı açılmaz. Pencereler ayrıca ekran yakalamadan hariç tutulacak şekilde işaretlenir. Karşı taraf görmez.
- Ekran kilitliyken, ekran koruyucu açıkken, 10 dakikadan uzun süredir klavye ya da fare kullanılmıyorsa.
- **Zaten kalktıysan:** son aralıkta (ör. son 30 dk) 10 dakikadan uzun bilgisayardan uzak kaldıysan o uyarı gelmez; hareket seansının kendisi bu sayıma girmez. Ayarlardan kapatılabilir.
- Bilgisayar uykudan geç uyandıysa (uyarı dakikasının üzerinden 5 dakika geçtiyse).
- Hareket saatlerinin dışında (varsayılan 07:00–23:00; ayarlardan değişir).
- Duraklatılmışken.

5 dakika içinde cevap verilmezse seans **cevapsız** (pas) sayılır.

### Kurulum

**Kolay yol (Xcode gerekmez):** [Releases](https://github.com/skagancelik/spor-vakti/releases/latest) sayfasından `SporVakti-x.y.z.zip` dosyasını indir, aç, içindeki `kur.command`'a çift tıkla. Paket hem Apple Silicon hem Intel Mac'te çalışır (macOS 13+), müzikler içinde gelir.

İlk açılışta macOS "geliştiricisi doğrulanamadı" diyebilir (uygulama Apple'a ücretli imzalatılmadı). O zaman `kur.command`'a **sağ tıkla → Aç** de, ya da **Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç**. Terminal'den de olur:

```bash
xattr -dr com.apple.quarantine ~/Downloads/SporVakti-*
```

**Geliştirici yolu (kaynak koddan derler):** macOS ve Xcode Command Line Tools (`xcode-select --install`) gerekir.

```bash
git clone https://github.com/skagancelik/spor-vakti.git
cd spor-vakti
./kur.command
```

Ya da Finder'da dosyalara çift tıkla:

| Dosya | Ne yapar |
|---|---|
| `kur.command` | Kurar, zamanlayıcıyı başlatır, Uygulamalar listesine **Spor Vakti** ikonunu ekler. Güncelleme için de tekrar çalıştır. |
| `deneme.command` | Ekranları dener (20 sn'lik hareket + iki gece uyarısı). İstatistiğe yazılmaz. |
| `rapor.command` | Son 7 günün tablosu, terminalde (grafikli hali menü çubuğunda). |
| `ayarlar.command` | Ayar ekranı: hareket aralığı, hareket süresi, müzik. |
| `duraklat.command` | Geçici olarak durdurur / yeniden açar. |
| `kaldir.command` | Kaldırır. Geçmiş verin silinmez. |

### Ayarlar

![Ayarlar](docs/7-ayarlar.png)

İstediğin zaman **Uygulamalar** listesinden ya da Spotlight'tan (⌘ Boşluk → "Spor Vakti") **Spor Vakti** ikonuna tıkla. Ya da menü çubuğundaki koşan adam → **Ayarlar…**, hareket ekranında sağ üstteki **Ayarlar** (ya da `A`), veya `ayarlar.command`:

| Ayar | Seçenekler | Varsayılan |
|---|---|---|
| **Hareket saatleri** | Başlangıç ve bitiş saati (5 dk adımlarla). Hareket uyarıları yalnızca bu saatler arasında gelir. Bitişi başlangıçtan önce seçersen ertesi gün sayılır: **09:00 – 01:00** sabah 9'dan gece 1'e kadar demektir (ekranda "ertesi gün" yazar). Gece yarısından sonraki seanslar önceki günün sayılarına eklenir. | 07:00 – 23:00 |
| **Hareket aralığı** | Kaç saat + kaç dakikada bir (5 dk adımlarla, en az 15 dk). Uyarılar başlangıç saatinden itibaren bu aralıkla tekrar eder: 09:00 ve 1 saat 30 dk → 09:00, 10:30, 12:00… Ekran örnek düzeni ve günde kaç uyarı geleceğini gösterir. | 1 saat |
| **Hareket süresi** | 1–60 dakika | 10 dk |
| **Uyku uyarıları** | Bitişten 30 dk sonra "Uyku hazırlığı", 1 saat sonra "Uyku vakti" ekranları (bitiş 01:00 ise 01:30 ve 02:00): açık / kapalı | Açık |
| **Hareket önerileri** | Açık / kapalı; **Ofisteyim / Evdeyim** ve **Hareketsiz kalmayayım / Spor yapayım** | Açık, ofis, spor |
| **Dil** | Sistem dili / Türkçe / English | Sistem dili |
| **Masadan zaten kalktıysan uyarma** | Son aralıkta 10 dakikadan uzun bilgisayardan uzaktaysan o uyarıyı atla | Açık |
| **Müzik** | Hareket boyunca müzik çal: açık / kapalı, ses seviyesi (%10–100) | Açık, %80 |

Kaydettiğin an geçerli olur; yeniden kurman gerekmez.

### Müzik

Repodaki [`muzik/`](muzik) klasöründe spor için hazırlanmış **10 enstrümantal parça** var. `kur.command` bunları uygulamayla birlikte kurar, yani repoyu indiren herkesin müziği hazırdır.

- Harekete başlayınca parçalar **karışık sırayla** çalar; her seans farklı bir parçayla açılır.
- Süre bitince ya da **Erken bitir** dersen ses yavaşça kısılır ve durur.
- Beğenmediğin parçayı **Sonraki parça** düğmesiyle (ya da `N`) geç.
- Kendi müziğinle çakışırsa **Müziği kapat** (ya da `K`) ile uygulamanın müziğini sustur; küçük sayaçta da bu düğme var.
- Ses seviyesini ayarlardan seç.
- **Küçült** ile ekranı köşeye aldığında da müzik çalmaya devam eder.
- **Kendi müziğini eklemek istersen:** ayar ekranındaki **Müzik klasörünü aç** düğmesi hazır parçaların durduğu klasörü (`~/Applications/SporVakti/muzik`) açar. Oraya mp3 ya da m4a at; parçaların hazır listeye karışır. Güncellemede (`kur.command`) eklediklerin silinmez.
- Müzik istemiyorsan ayar ekranından kapat.

Ayarlar `~/Library/Application Support/SporVakti/ayarlar` dosyasında durur. `SPOR_VAKTI_DK` ortam değişkeni seans süresinin önüne geçer.

### Gizlilik

- **İnternete hiç bağlanmaz.** Kodda tek bir ağ çağrısı yok; müzikler de bilgisayarındaki dosyalardan çalar.
- Geçmiş yalnızca kendi bilgisayarında, `~/Library/Application Support/SporVakti/gecmis.csv` içinde durur.
- Mikrofon ve kamera kontrolü **ses dinlemez, görüntü almaz.** macOS'a yalnızca "şu an mikrofonu/kamerayı kullanan bir uygulama var mı?" diye sorar.

---

## English

The app speaks English or Turkish: it follows your system language, and you can pick one in settings. (Screenshots below are from the Turkish UI.)

Hours slip by at the desk. **Spor Vakti** ("workout time" in Turkish) takes over your screen on a schedule you choose (by default, every hour) and says just one thing: *Time to move.*

It doesn't tell you what to do. It asks: **are you actually doing it, or skipping?** Skip, and it tells you how many times you've skipped today and how many minutes of exercise you've missed. No hiding.

### What you get out of the box

- **Built-in workout music.** 10 energetic instrumental tracks (about 5 minutes each, 50 minutes in total) ship with the app. They start the moment you start a session and stop on their own when time is up. No streaming service, no account, no internet.
- **You know what to do.** During the session a new no-equipment move appears every minute, picked for where you are and what you want:

  | | Just keep moving | Real exercise |
  |---|---|---|
  | **At the office** | Low-key standing moves: walk in place, shift your weight, shoulder rolls, arm raises, neck stretch… | Office-friendly training: chair squats, desk push-ups, wall sit, reverse lunges, desk plank… |
  | **At home** | Get up and move where you are: walk in place, big stretch, forward fold, move to the music… | A proper workout: squats, push-ups, jumping jacks, plank, lunges, glute bridge, mountain climbers… |
- **Your own rhythm.** Pick how often to move (hours + minutes) and how long each session lasts in the settings window.
- **An honest tally.** Every session, skip and missed minute is logged; `rapor.command` shows the last 7 days.
- **Quiet at the right time.** Stays out of the way during calls, screen sharing, or when you're away from the desk. If you already got up during the last interval, it skips that prompt.
- **In your menu bar.** The next workout time is always visible; pause, change settings, or open your weekly report in one click.

### How it works

- **On your schedule (default: every hour, 07:00–23:00):** a full-screen "Hareket vakti." (Time to move) prompt with today's tally (sessions, minutes, skips). The **Ayarlar** (Settings) button in the top-right corner (or `A`) opens the settings right there (hours, interval, length, music); a new session length applies immediately.
- **Not now?** **5 dk ertele** (or `E`), then **Evet, ertele** (Yes, snooze) on the "Are you sure?" screen, snoozes 5 minutes without counting as a skip, and shifts the rest of the day's schedule by 5 minutes too (snooze 14:00 → 14:05, next one at 15:05). Each snooze adds another 5; the next day starts on the hour again.
- **Skip?** An "Are you sure?" screen shows the cost ("This will be skip #2 today, 20 minutes missed"). Press **Evet, pas geç** (Yes, skip) to record the skip; **Harekete başla** (Start moving) is always there, and **Geri dön** (Go back, or `Esc`) returns to the prompt.
- **Start?** A countdown (10 minutes by default), **the workout music kicks in**, and a new **move suggestion** appears every minute (with the next one shown). **Sonraki parça** (Next track, or `N`) skips a song; listening to your own music? **Müziği kapat** (Mute music, or `K`) silences the app's music and **Müziği aç** brings it back; the music fades out when time is up. Phone ringing? **Duraklat** (Pause, or `Space`) freezes the timer, the moves and the music; **Devam et** (Resume) picks up where you left off. Ending early still counts the missing minutes. **Küçült** (Shrink, or `M`) shrinks it to a small corner timer so you can put on music or use the computer; the session keeps running and is not a skip. It returns to full screen when time is up.
- **Done:** today's session count and total exercise time.
- **30 minutes after the end time** (default 23:30): "Get ready for bed." **1 hour after** (default 00:00): "Bedtime." Night notices close only with **Tamam** (OK), and can be turned off in settings.

### Menu bar

After installing, a running-figure icon with the next workout time appears in the menu bar (⏸ when paused). Click it for:

- When the next workout is, today's sessions and minutes, and your streak (days in a row with at least one session)
- **Şimdi hareket et** (Move now): start without waiting
- **1 saat duraklat** / **Bugünlük duraklat** / **Devam et** (Pause 1 hour / Pause for today / Resume)
- **Ayarlar…** (Settings)
- **Haftalık rapor…** (Weekly report): a 7-day chart of exercise and missed minutes, totals and your streak

The icon starts at every login. "Menü çubuğundan kaldır" hides it until the next login; workout prompts keep working.

### When it stays hidden

- **In a meeting:** if a camera is on (in an app or a browser, e.g. Google Meet), a Zoom meeting is running, or a calling app/browser is capturing the microphone. System services such as "Hey Siri" listening and dictation don't count as a call.
- **While screen sharing:** Zoom sharing or Chrome's sharing bar detected. The windows are also excluded from screen capture where supported, so the people you share with don't see the reminder.
- Screen locked, screensaver running, or no keyboard or mouse activity for 10+ minutes.
- **Already up:** if you were away from the computer for more than 10 minutes during the last interval (e.g. the last 30 minutes), that prompt is skipped; the workout session itself doesn't count. Can be turned off in settings.
- Late wake from sleep, outside your workout hours (default 07:00–23:00, set in settings), or paused.

No answer within 5 minutes counts as a skip.

### Install

**Easy way (no Xcode needed):** download `SporVakti-x.y.z.zip` from [Releases](https://github.com/skagancelik/spor-vakti/releases/latest), unzip it and double-click `kur.command`. The package runs on both Apple Silicon and Intel Macs (macOS 13+) and includes the music.

macOS may say the developer can't be verified (the app isn't notarized by Apple). Then **right-click `kur.command` → Open**, or use **System Settings → Privacy & Security → Open Anyway**. Or from Terminal:

```bash
xattr -dr com.apple.quarantine ~/Downloads/SporVakti-*
```

**Developer way (builds from source):** requires macOS and Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/skagancelik/spor-vakti.git
cd spor-vakti
./kur.command
```

The `.command` scripts can also be double-clicked in Finder: `kur` (install/update; also adds the **Spor Vakti** icon to your Applications list), `deneme` (try the screens, nothing is recorded), `rapor` (7-day report), `ayarlar` (settings), `duraklat` (pause/resume), `kaldir` (uninstall; history is kept).

### Settings

![Settings](docs/7-ayarlar.png)

Anytime: click the **Spor Vakti** icon in your Applications list or Spotlight (⌘ Space → "Spor Vakti"). Or use the menu bar runner → **Ayarlar…**, the **Ayarlar** button (or `A`) on the workout prompt, or `ayarlar.command`:

| Setting | Options | Default |
|---|---|---|
| **Workout hours** (Hareket saatleri) | Start and end time, 5-minute steps. Workout prompts only appear in this window. Pick an end time earlier than the start and it means the next day: **09:00 – 01:00** runs from 9 am to 1 am (the window says "ertesi gün", next day). Sessions after midnight count toward the previous day. | 07:00 – 23:00 |
| **Interval** (Hareket aralığı) | Hours + minutes, 5-minute steps, at least 15 min. Prompts repeat from the start time: 09:00 and 1 h 30 min → 09:00, 10:30, 12:00… The window previews the schedule and how many prompts you'll get per day. | 1 hour |
| **Session length** (Hareket süresi) | 1–60 minutes | 10 min |
| **Sleep notices** (Uyku uyarıları) | "Get ready for bed" 30 minutes and "Bedtime" 1 hour after the end time (01:30 and 02:00 if you end at 01:00): on / off | On |
| **Move suggestions** (Hareket önerileri) | On / off; **At the office / At home** and **Just keep moving / Real exercise** | On, office, exercise |
| **Language** (Dil) | System language / Türkçe / English | System language |
| **Skip if already up** (Masadan zaten kalktıysan uyarma) | Skip the prompt if you were away for 10+ minutes during the last interval | On |
| **Music** (Müzik) | Play music during the session: on / off, volume (10–100%) | On, 80% |

Changes apply as soon as you save; no reinstall needed.

### Music

The repo's [`muzik/`](muzik) folder holds **10 instrumental workout tracks**. `kur.command` installs them with the app, so everyone who clones the repo gets the music too.

- Tracks play **shuffled** during the session, so each one opens with a different track.
- When time is up, or you end early, the music fades out and stops.
- Skip a track with **Sonraki parça** (Next track) or `N`.
- Clashes with your own music? **Müziği kapat** (Mute music) or `K` silences the app's music; the small corner timer has the same button.
- Set the volume in settings.
- It keeps playing when you shrink the session to the corner timer.
- **Want your own tracks?** **Müzik klasörünü aç** (Open music folder) in settings opens the folder holding the built-in tracks (`~/Applications/SporVakti/muzik`). Drop mp3 or m4a files there and they join the shuffle. Updates (`kur.command`) keep the files you added.
- Don't want music? Turn it off in settings.

### Privacy

- **No network access at all.** No network code in the codebase; music plays from files on your Mac.
- History stays on your machine only: `~/Library/Application Support/SporVakti/gecmis.csv`.
- The microphone and camera checks **never record audio or video.** They only ask macOS whether some app is currently using them.

---

## Lisans / License

[MIT](LICENSE)
