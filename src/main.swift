// Spor Vakti — saat başı tam ekran spor hatırlatıcısı (macOS)
// Hiçbir ağ bağlantısı kurmaz; tüm veriler yerel CSV dosyasında kalır.

import AppKit
import AVFoundation
import CoreAudio
import CoreMediaIO
import Foundation

// MARK: - Ayarlar

let env = ProcessInfo.processInfo.environment
/// "Spor Vakti.app" içinden açıldıysa (Uygulamalar listesi, Spotlight, Finder) ayar ekranı açılır.
/// Asıl kurulum klasörü (zamanlayıcı, müzik) her durumda ~/Applications/SporVakti'dir.
let inAppBundle = Bundle.main.bundleURL.pathExtension == "app"
let args = Array(CommandLine.arguments.dropFirst()).filter { !$0.hasPrefix("-psn_") }
let isTrial = args.contains("--deneme")

/// Gece uyarıları: "uyku-hazirlik" (bitişten 30 dk sonra) ve "uyku" (bitişten 1 saat sonra). Yoksa hareket akışı.
enum Notice: String { case prepare = "uyku-hazirlik", sleep = "uyku" }
let notice = args.compactMap(Notice.init(rawValue:)).first

/// Ayar ekranı:  spor-vakti ayarlar
let isSettings = args.first == "ayarlar" || (inAppBundle && args.isEmpty)
/// Menü çubuğu simgesi:  spor-vakti menu  (girişte LaunchAgent başlatır)
let isMenu = args.first == "menu"
/// Menüden "Şimdi spor yap": saat beklemeden spor ekranı (kayıt tutulur)
let isNow = args.first == "simdi"

/// Verilerin durduğu klasör (geçmiş, erteleme, ayarlar, kişisel müzik)
let DATA_DIR: URL = {
    let base = env["SPOR_VAKTI_DATA"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SporVakti")
    try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    return base
}()

/// Kullanıcı ayarları: DATA_DIR/ayarlar (anahtar=değer satırları; run.sh de okur)
struct Settings {
    /// İki spor uyarısı arası (dakika, 5'in katı). Başlangıç saatinden itibaren sayılır.
    var intervalMin = 60
    /// Hareket uyarılarının geldiği saatler (gece yarısından beri dakika, 5'in katı). Bitiş dahil.
    /// Bitiş başlangıçtan önceyse ertesi gün sayılır (09:00–01:00 gibi).
    var startMin = 7 * 60
    var endMin = 23 * 60
    /// Bitişten 30 dk sonra "uyku hazırlığı", 1 saat sonra "uyku vakti" uyarıları
    var sleepNotices = true
    /// Bir seansın süresi (dakika)
    var sessionMin = 10
    /// Seans boyunca muzik klasöründeki parçaları çal
    var music = true
    /// Müzik ses seviyesi (%10–100)
    var volume = 80
    /// Seans sırasında dakikada bir değişen hareket önerileri
    var moves = true
    /// Son aralıkta 10 dk'dan uzun masadan uzaktaysan uyarı gelmez (zaten kalktın)
    var skipIfAway = true
    /// Arayüz dili: "auto" (sistem dili), "tr" ya da "en"
    var language = "auto"
    /// Hareket önerileri için: nerede ("ofis" / "ev") ve amaç ("hareket": hareketsiz kalmamak / "spor")
    var place = "ofis"
    var goal = "spor"

    static let url = DATA_DIR.appendingPathComponent("ayarlar")
    static let minInterval = 15

    static func load() -> Settings {
        var s = Settings()
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return s }
        for line in text.split(separator: "\n") {
            let kv = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard kv.count == 2 else { continue }
            switch kv[0] {
            case "aralik_dk": if let v = Int(kv[1]), v >= minInterval { s.intervalMin = v }
            case "sure_dk":   if let v = Int(kv[1]), v >= 1 { s.sessionMin = v }
            case "muzik":     s.music = kv[1] != "0"
            case "baslangic_dk": if let v = Int(kv[1]), (0..<1440).contains(v) { s.startMin = v }
            case "bitis_dk":     if let v = Int(kv[1]), (0..<1440).contains(v) { s.endMin = v }
            case "uyku_uyarisi": s.sleepNotices = kv[1] != "0"
            case "ses":          if let v = Int(kv[1]) { s.volume = min(100, max(10, v)) }
            case "hareket":      s.moves = kv[1] != "0"
            case "kalkinca_atla": s.skipIfAway = kv[1] != "0"
            case "dil":          if ["auto", "tr", "en"].contains(kv[1]) { s.language = kv[1] }
            case "ortam":        if ["ofis", "ev"].contains(kv[1]) { s.place = kv[1] }
            case "amac":         if ["hareket", "spor"].contains(kv[1]) { s.goal = kv[1] }
            default: break
            }
        }
        return s
    }

    func save() throws {
        let text = "aralik_dk=\(intervalMin)\nsure_dk=\(sessionMin)\nmuzik=\(music ? 1 : 0)\n"
            + "baslangic_dk=\(startMin)\nbitis_dk=\(endMin)\nuyku_uyarisi=\(sleepNotices ? 1 : 0)\n"
            + "ses=\(volume)\nhareket=\(moves ? 1 : 0)\nkalkinca_atla=\(skipIfAway ? 1 : 0)\n"
            + "dil=\(language)\nortam=\(place)\namac=\(goal)\n"
        try text.write(to: Settings.url, atomically: true, encoding: .utf8)
    }
}

var settings = Settings.load()

/// Arayüz İngilizce mi: ayarlardaki dil, "auto" ise sistemin tercih ettiği dil (Türkçe değilse İngilizce)
var EN: Bool {
    if settings.language == "tr" { return false }
    if settings.language == "en" { return true }
    return !(Locale.preferredLanguages.first ?? "tr").hasPrefix("tr")
}
/// Türkçe / İngilizce metin seçici
func T(_ tr: String, _ en: String) -> String { EN ? en : tr }

/// Bir seansın süresi (dakika). Ayar ekranından seçilir; SPOR_VAKTI_DK ortam değişkeni hepsinin önüne geçer.
var SESSION_MIN: Int = max(1, Int(env["SPOR_VAKTI_DK"] ?? "") ?? settings.sessionMin)
/// Deneme modunda seans 20 saniye sürer ve kayıt tutulmaz.
var SESSION_SEC: Double { isTrial ? 20 : Double(SESSION_MIN * 60) }

/// Kaydedilen ayarları bu çalışmaya da uygular (spor ekranından açılan ayarlar için)
func applySettings(_ s: Settings) {
    settings = s
    if env["SPOR_VAKTI_DK"] == nil { SESSION_MIN = s.sessionMin }
}
/// Bu süre içinde cevap verilmezse seans "cevapsız" (pas) sayılır.
let ANSWER_TIMEOUT: TimeInterval = isTrial ? 60 : 5 * 60
/// "Ertele" bu kadar dakika kaydırır; sonraki saat başı uyarılar da aynı kadar kayar.
let SNOOZE_MIN = 5
/// Özet ekranı bu süre sonra kendiliğinden kapanır.
let SUMMARY_SEC: TimeInterval = 10

// MARK: - Kayıt defteri

enum Outcome: String {
    case done = "yapildi", partial = "yarim", skipped = "pas", noAnswer = "cevapsiz"
    var isPass: Bool { self == .skipped || self == .noAnswer }
}

struct Entry {
    let day: String, time: String, outcome: Outcome, planned: Int, doneMin: Int
    var missed: Int { max(0, planned - doneMin) }
}

struct DayStats {
    var sessions = 0, sportMin = 0, passes = 0, missedMin = 0
    init(_ entries: [Entry]) {
        for e in entries {
            if e.outcome.isPass { passes += 1 } else { sessions += 1 }
            sportMin += e.doneMin
            missedMin += e.missed
        }
    }
}

extension Settings {
    /// Bitiş, başlangıç gününün dakikası olarak (gece yarısını geçiyorsa 1440'tan büyük)
    var endEff: Int { endMin <= startMin ? endMin + 1440 : endMin }
    var prepareMin: Int { endEff + 30 }
    var sleepMin: Int { endEff + 60 }
}

/// Bu anın ait olduğu günün başı. Gece yarısını geçen düzende 00:00'dan sonraki saatler
/// (uyku vaktine kadar) önceki güne aittir: kayıtlar, erteleme ve "bugün" sayıları ona yazılır.
func sessionDayStart(_ now: Date = Date(), s: Settings = settings) -> Date {
    let cal = Calendar.current
    let today = cal.startOfDay(for: now)
    let nowMin = Int(now.timeIntervalSince(today) / 60)
    if nowMin < s.startMin && nowMin + 1440 <= s.sleepMin { return cal.date(byAdding: .day, value: -1, to: today)! }
    return today
}

func dayKey(_ d: Date = Date()) -> String { Journal.dayFmt.string(from: sessionDayStart(d)) }

final class Journal {
    let url: URL
    /// Bugünkü erteleme kayması: "yyyy-MM-dd,dakika" (run.sh okur)
    let shiftURL: URL
    static let header = "tarih,saat,sonuc,plan_dk,yapilan_dk\n"

    init() {
        url = DATA_DIR.appendingPathComponent("gecmis.csv")
        shiftURL = DATA_DIR.appendingPathComponent("erteleme")
    }

    /// Bugünkü toplam kayma (dakika, aralıktan küçük). Başka güne aitse 0.
    func todayShift() -> Int {
        guard let text = try? String(contentsOf: shiftURL, encoding: .utf8) else { return 0 }
        let c = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",").map(String.init)
        guard c.count == 2, c[0] == dayKey(), let m = Int(c[1]) else { return 0 }
        return m % settings.intervalMin
    }

    /// Düzeni SNOOZE_MIN kaydırır: bu uyarı ve bugünkü sonrakiler o kadar geç gelir.
    func snooze() {
        if isTrial { return }
        let m = (todayShift() + SNOOZE_MIN) % settings.intervalMin
        try? "\(dayKey()),\(m)\n".write(to: shiftURL, atomically: true, encoding: .utf8)
    }

    static func fmt(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = pattern
        return f
    }
    static let dayFmt = fmt("yyyy-MM-dd")
    static let timeFmt = fmt("HH:mm")

    func all() -> [Entry] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").dropFirst().compactMap { line in
            let c = line.split(separator: ",").map(String.init)
            guard c.count == 5, let o = Outcome(rawValue: c[2]),
                  let p = Int(c[3]), let d = Int(c[4]) else { return nil }
            return Entry(day: c[0], time: c[1], outcome: o, planned: p, doneMin: d)
        }
    }

    func today() -> [Entry] {
        let d = dayKey()
        return all().filter { $0.day == d }
    }

    func append(_ o: Outcome, planned: Int, done: Int, at date: Date) {
        if isTrial { return }
        let line = "\(dayKey(date)),\(Journal.timeFmt.string(from: date)),\(o.rawValue),\(planned),\(done)\n"
        if !FileManager.default.fileExists(atPath: url.path) {
            try? Journal.header.write(to: url, atomically: true, encoding: .utf8)
        }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile()
            h.write(line.data(using: .utf8)!)
            try? h.close()
        }
    }
}

let journal = Journal()

extension Journal {
    /// Arka arkaya en az bir seans yapılan gün sayısı. Bugün henüz seans yoksa dünden geriye sayar.
    func streak() -> Int {
        let days = Set(all().filter { !$0.outcome.isPass && $0.doneMin > 0 }.map { $0.day })
        let cal = Calendar.current
        var d = sessionDayStart(), n = 0
        if !days.contains(Journal.dayFmt.string(from: d)) { d = cal.date(byAdding: .day, value: -1, to: d)! }
        while days.contains(Journal.dayFmt.string(from: d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d)!
        }
        return n
    }
}

// MARK: - Duraklatma ve sonraki uyarı (run.sh ile aynı kurallar)

let PAUSE_FILE = DATA_DIR.appendingPathComponent("DURAKLAT")
let PAUSE_UNTIL_FILE = DATA_DIR.appendingPathComponent("duraklat_bitis")

/// Duraklatılmış mı; süreliyse ne zamana kadar
func pauseState() -> (paused: Bool, until: Date?) {
    if FileManager.default.fileExists(atPath: PAUSE_FILE.path) { return (true, nil) }
    if let t = try? String(contentsOf: PAUSE_UNTIL_FILE, encoding: .utf8),
       let e = TimeInterval(t.trimmingCharacters(in: .whitespacesAndNewlines)), e > Date().timeIntervalSince1970 {
        return (true, Date(timeIntervalSince1970: e))
    }
    return (false, nil)
}

func pause(until date: Date) {
    try? "\(Int(date.timeIntervalSince1970))\n".write(to: PAUSE_UNTIL_FILE, atomically: true, encoding: .utf8)
}

func resume() {
    try? FileManager.default.removeItem(at: PAUSE_FILE)
    try? FileManager.default.removeItem(at: PAUSE_UNTIL_FILE)
}

/// Şu andan sonraki ilk spor uyarısı. Bugün kalmadıysa yarının ilk uyarısı.
func nextPrompt(from now: Date = Date(), s: Settings = settings) -> Date {
    let cal = Calendar.current
    let base = sessionDayStart(now, s: s)
    var t = s.startMin + journal.todayShift()
    while t <= s.endEff {
        let d = base.addingTimeInterval(Double(t) * 60)
        if d.timeIntervalSince(now) >= -59 { return d }
        t += s.intervalMin
    }
    return cal.date(byAdding: .day, value: 1, to: base)!.addingTimeInterval(Double(s.startMin) * 60)
}

// MARK: - Terminal raporu:  spor-vakti rapor

if args.first == "rapor" {
    let all = journal.all()
    let cal = Calendar.current
    print(T("\nSPOR VAKTİ — son 7 gün\n", "\nSPOR VAKTI — last 7 days\n"))
    print(T("Tarih        Seans  Hrkt   Pas  Mahrum", "Date      Sessions  Exer.  Skip  Missed"))
    print("──────────   ─────  ─────  ───  ──────")
    var total = DayStats([])
    for back in (0..<7).reversed() {
        let date = cal.date(byAdding: .day, value: -back, to: Date())!
        let key = Journal.dayFmt.string(from: date)
        let s = DayStats(all.filter { $0.day == key })
        total.sessions += s.sessions; total.sportMin += s.sportMin
        total.passes += s.passes; total.missedMin += s.missedMin
        print(String(format: "%@   %5d  %3d dk  %3d  %3d dk", key, s.sessions, s.sportMin, s.passes, s.missedMin))
    }
    print("──────────   ─────  ─────  ───  ──────")
    print(String(format: T("Toplam       %5d", "Total        %5d") + "  %3d dk  %3d  %3d dk\n", total.sessions, total.sportMin, total.passes, total.missedMin))
    print(T("Kayıt dosyası: ", "Log file: ") + "\(journal.url.path)\n")
    exit(0)
}

// MARK: - Görüşme / ekran paylaşımı kontrolü
// Karşı taraf uyarıyı görmesin diye görüşme ya da paylaşım varken hiçbir ekran açılmaz.

/// Mikrofonu sürekli dinleyen ama görüşme olmayan süreçler ("Hey Siri", dikte, sesli yazma).
/// Bunlar görüşme sayılırsa uyarı hiç gelmez (CoreSpeech neredeyse her zaman açıktır).
func isMeetingAudioProcess(_ bundle: String) -> Bool {
    let b = bundle.lowercased()
    if b.hasPrefix("com.apple.") {
        // Apple'ın görüşme uygulamaları sayılır; Siri, dikte, ses tanıma sayılmaz
        return ["com.apple.facetime", "com.apple.avconferenced", "com.apple.telephonyutilities"].contains { b.hasPrefix($0) }
    }
    let notMeeting = ["com.anthropic.claudefordesktop", "com.openai.chat", "com.superwhisper", "com.wisprflow", "ai.wispr"]
    return !notMeeting.contains { b.hasPrefix($0) }
}

/// Mikrofondan ses alan görüşme uygulaması (Meet, Zoom, Teams…). Yoksa nil.
/// Süreç bazında bakar; yalnızca hoparlörden ses çalınması görüşme sayılmaz.
func microphoneUser() -> String? {
    let sys = AudioObjectID(kAudioObjectSystemObject)
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                          mScope: kAudioObjectPropertyScopeGlobal,
                                          mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(sys, &addr, 0, nil, &size) == noErr else { return nil }
    var procs = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(sys, &addr, 0, nil, &size, &procs) == noErr else { return nil }

    for p in procs {
        var input = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyIsRunningInput,
                                               mScope: kAudioObjectPropertyScopeGlobal,
                                               mElement: kAudioObjectPropertyElementMain)
        var running: UInt32 = 0
        var rsize = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(p, &input, 0, nil, &rsize, &running) == noErr, running != 0 else { continue }
        var bundle = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyBundleID,
                                                mScope: kAudioObjectPropertyScopeGlobal,
                                                mElement: kAudioObjectPropertyElementMain)
        var name: Unmanaged<CFString>?
        var nsize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        _ = AudioObjectGetPropertyData(p, &bundle, 0, nil, &nsize, &name)
        let id = (name?.takeRetainedValue() as String?) ?? "bilinmeyen uygulama"
        if isMeetingAudioProcess(id) { return id }
    }
    return nil
}

/// Herhangi bir kamera (yerleşik, harici, sanal) şu an bir uygulama ya da tarayıcı tarafından kullanılıyor mu?
/// Kamera açıksa görüntülü görüşmedesin demektir.
func cameraInUse() -> String? {
    func prop(_ sel: Int) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(sel),
                                  mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                  mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    }
    let sys = CMIOObjectID(kCMIOObjectSystemObject)
    var addr = prop(kCMIOHardwarePropertyDevices)
    var size: UInt32 = 0, used: UInt32 = 0
    guard CMIOObjectGetPropertyDataSize(sys, &addr, 0, nil, &size) == 0, size > 0 else { return nil }
    var ids = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
    guard CMIOObjectGetPropertyData(sys, &addr, 0, nil, size, &used, &ids) == 0 else { return nil }
    for id in ids {
        var running = prop(kCMIODevicePropertyDeviceIsRunningSomewhere)
        var v: UInt32 = 0
        guard CMIOObjectGetPropertyData(id, &running, 0, nil, UInt32(MemoryLayout<UInt32>.size), &used, &v) == 0, v != 0 else { continue }
        var nameAddr = prop(kCMIOObjectPropertyName)
        var name: Unmanaged<CFString>?
        _ = CMIOObjectGetPropertyData(id, &nameAddr, 0, nil, UInt32(MemoryLayout<Unmanaged<CFString>?>.size), &used, &name)
        return (name?.takeRetainedValue() as String?) ?? "kamera"
    }
    return nil
}

/// Zoom toplantısı açık mı? Toplantı sırasında Zoom'un "CptHost" (paylaşım) ya da "aomhost" süreci çalışır.
func zoomMeetingActive() -> Bool {
    for app in ["CptHost", "aomhost"] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-x", app]
        p.standardOutput = FileHandle.nullDevice
        if (try? p.run()) != nil { p.waitUntilExit(); if p.terminationStatus == 0 { return true } }
    }
    return false
}

/// Ekranda bir paylaşım çubuğu/penceresi var mı? (Chrome, Zoom…)
/// Pencere adlarını okuyabilmek için ekran kaydı izni gerekir; izin yoksa bu kontrol sessizce atlanır.
func sharingWindowVisible() -> Bool {
    let markers = ["sharing your screen", "sharing a window", "sharing this tab", "stop sharing",
                   "ekranınızı paylaşıyor", "paylaşımı durdur", "paylaşılıyor", "zoom share"]
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
    for w in list {
        let name = (w[kCGWindowName as String] as? String ?? "").lowercased()
        if !name.isEmpty && markers.contains(where: { name.contains($0) }) { return true }
    }
    return false
}

if args.first == "paylasim-kontrol" {
    print("mikrofonu kullanan: \(microphoneUser() ?? "yok")")
    print("kamera: \(cameraInUse() ?? "kapalı")")
    print("zoom toplantısı: \(zoomMeetingActive())")
    print("paylaşım penceresi: \(sharingWindowVisible())")
    exit(0)
}

if !isTrial && !isSettings && !isMenu && !isNow {
    if let cam = cameraInUse() { print("atlandı: kamera açık (\(cam))"); exit(0) }
    if zoomMeetingActive() { print("atlandı: Zoom toplantısı"); exit(0) }
    if let app = microphoneUser() { print("atlandı: görüşmede, mikrofon kullanımda (\(app))"); exit(0) }
    if sharingWindowVisible() { print("atlandı: ekran paylaşılıyor"); exit(0) }
}

// MARK: - Müzik
// Seans başlayınca muzik klasörlerindeki parçalar karışık sırayla çalar, seans bitince durur.
// 1) Uygulamanın yanındaki "muzik" klasörü: repodaki 10 parça + kullanıcının eklediği parçalar.
//    kur.command repodakileri kopyalar, kullanıcının eklediklerini silmez.
// 2) DATA_DIR/muzik: eski sürümlerden kalan kişisel klasör (hâlâ taranır)

let MUSIC_EXT: Set<String> = ["mp3", "m4a", "aac", "wav", "aiff", "aif"]
let INSTALL_DIR: URL = inAppBundle
    ? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/SporVakti")
    : (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])).resolvingSymlinksInPath().deletingLastPathComponent()
let APP_MUSIC_DIR: URL = INSTALL_DIR.appendingPathComponent("muzik")
let USER_MUSIC_DIR: URL = DATA_DIR.appendingPathComponent("muzik")

func musicFiles() -> [URL] {
    var dirs = [APP_MUSIC_DIR, USER_MUSIC_DIR]
    if let extra = env["SPOR_VAKTI_MUZIK"] { dirs.insert(URL(fileURLWithPath: extra), at: 0) }
    return dirs.flatMap { dir -> [URL] in
        let items = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return items.filter { MUSIC_EXT.contains($0.pathExtension.lowercased()) }
    }.sorted { $0.lastPathComponent < $1.lastPathComponent }
}

final class MusicPlayer: NSObject, AVAudioPlayerDelegate {
    private var queue: [URL] = []
    private var player: AVAudioPlayer?
    private var playing = false
    private var failures = 0

    func start() {
        queue = musicFiles().shuffled()
        guard !queue.isEmpty else { print("müzik: parça yok (\(APP_MUSIC_DIR.path))"); return }
        playing = true
        failures = 0
        playNext()
    }

    /// Liste bitince başa döner; seans sürdükçe çalar.
    private func playNext() {
        guard playing, !queue.isEmpty else { return }
        let url = queue.removeFirst()
        queue.append(url)
        if let p = try? AVAudioPlayer(contentsOf: url) {
            p.volume = Float(settings.volume) / 100
            guard p.play() else { failures += 1; if failures < queue.count { playNext() }; return }
            p.delegate = self
            player = p
            failures = 0
        } else {
            print("müzik: çalınamadı \(url.lastPathComponent)")
            failures += 1
            if failures < queue.count { playNext() } else { playing = false }
        }
    }

    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) { playNext() }

    var isPlaying: Bool { playing }

    /// Kullanıcı "Müziği kapat" dedi: kendi müziğiyle çakışmasın diye susar, "Müziği aç" ile kaldığı yerden sürer.
    private(set) var muted = false

    func toggleMute() {
        guard playing else { return }
        muted.toggle()
        if muted || held { player?.pause() } else if let p = player { p.play() } else { playNext() }
    }

    /// Seans duraklatılınca müzik de bekler; devam edince (susturulmamışsa) kaldığı yerden sürer.
    private(set) var held = false

    func hold(_ on: Bool) {
        guard playing else { return }
        held = on
        if on { player?.pause() } else if !muted { if let p = player { p.play() } else { playNext() } }
    }

    /// Sıradaki parçaya geç
    func skip() {
        guard playing, !muted, !held else { return }
        player?.stop()
        playNext()
    }

    /// Sesi kısarak durdurur.
    func stop() {
        guard playing else { return }
        playing = false
        guard let p = player else { return }
        p.setVolume(0, fadeDuration: 1.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { p.stop() }
    }
}

// MARK: - Hareket önerileri
// Ekipmansız, masa başında yapılabilen hareketler. Seans boyunca dakikada bir sıradakine geçilir.

struct Move { let name: String; let how: String }
/// Nerede ve ne amaçla: dört ayrı hareket listesi
func movesFor(place: String, goal: String) -> [Move] {
    switch (place, goal) {
    case ("ofis", "hareket"): return [
        Move(name: T("Yerinde yürü", "Walk in place"), how: T("Masanın yanında ayakta, adımlarını yere hafifçe basarak yürü.", "Standing by your desk, march in place with light, quiet steps.")),
        Move(name: T("Ağırlık aktar", "Shift your weight"), how: T("Ayakta dur, ağırlığını yavaşça bir bacaktan diğerine aktar.", "Stand and slowly shift your weight from one leg to the other.")),
        Move(name: T("Omuz çevir", "Shoulder rolls"), how: T("Omuzlarını büyük daireler çizerek geriye, sonra öne çevir.", "Roll your shoulders in big circles backwards, then forwards.")),
        Move(name: T("Kollarını aç", "Arm raises"), how: T("Kollarını yanlardan yavaşça yukarı kaldır, sonra indir.", "Raise your arms slowly out to the sides and overhead, then lower them.")),
        Move(name: T("Boynunu esnet", "Neck stretch"), how: T("Başını yavaşça sağa, sonra sola eğ; zorlamadan bekle.", "Tilt your head gently to the right, then the left; hold without forcing.")),
        Move(name: T("Belini çevir", "Waist twists"), how: T("Ellerin belinde, gövdeni yavaşça sağa ve sola çevir.", "Hands on your hips, slowly rotate your torso left and right.")),
        Move(name: T("Bileklerini aç", "Wrist and finger stretch"), how: T("Bileklerini çevir, parmaklarını açıp kapa.", "Circle your wrists, then open and close your fingers.")),
        Move(name: T("Parmak ucunda yüksel", "Calf raises"), how: T("Topuklarını kaldır, bir saniye bekle, yavaşça indir.", "Rise onto your toes, hold for a second, lower slowly.")),
    ]
    case ("ofis", "spor"): return [
        Move(name: T("Sandalyeden kalk, otur", "Chair squats"), how: T("Sandalyenin önünde dur; oturur gibi in, dokunmadan kalk. Sırtın dik.", "Stand in front of your chair; lower as if to sit, rise before touching it. Keep your back straight.")),
        Move(name: T("Masaya dayanarak şınav", "Desk push-ups"), how: T("Ellerini masanın kenarına koy, gövdeni düz tutarak in ve it.", "Hands on the edge of the desk; keep your body straight, lower and push back up.")),
        Move(name: T("Duvarda otur", "Wall sit"), how: T("Sırtını duvara daya, dizlerin 90 derece olana kadar in, bekle.", "Back against the wall, slide down until your knees are at 90 degrees, hold.")),
        Move(name: T("Geriye hamle", "Reverse lunges"), how: T("Bir adım geri at, arka dizini yere yaklaştır, dön; bacak değiştir.", "Step back, lower your back knee toward the floor, return; switch legs.")),
        Move(name: T("Masada plank", "Desk plank"), how: T("Ön kolların masada, vücudun düz bir çizgi; karnını sık, bekle.", "Forearms on the desk, body in a straight line; brace your core and hold.")),
        Move(name: T("Tempolu parmak ucu", "Fast calf raises"), how: T("Parmak ucunda hızlı ve kontrollü yüksel, in; tempo yüksek.", "Rise onto your toes and lower, fast but controlled.")),
        Move(name: T("Yerinde diz çek", "High knees"), how: T("Dizlerini sırayla bel hizasına kaldır; kollar da eşlik etsin.", "Bring your knees up to hip height in turn; swing your arms too.")),
        Move(name: T("Koridorda tempolu yürü", "Brisk hallway walk"), how: T("Koridorda ya da merdivende hızlı adımlarla yürü.", "Walk briskly down the hall or take the stairs.")),
    ]
    case ("ev", "hareket"): return [
        Move(name: T("Yerinde yürü", "Walk in place"), how: T("Olduğun yerde dizlerini hafifçe kaldırarak yürü.", "Walk in place, lifting your knees a little.")),
        Move(name: T("Gerin", "Big stretch"), how: T("Kollarını tavana uzat, parmak ucunda yüksel, derin nefes al.", "Reach for the ceiling, rise onto your toes, take a deep breath.")),
        Move(name: T("Belini çevir", "Waist twists"), how: T("Ellerin belinde, gövdeni yavaşça sağa ve sola çevir.", "Hands on your hips, slowly rotate your torso left and right.")),
        Move(name: T("Omuz çevir", "Shoulder rolls"), how: T("Omuzlarını büyük daireler çizerek geriye, sonra öne çevir.", "Roll your shoulders in big circles backwards, then forwards.")),
        Move(name: T("Öne sarkıl", "Forward fold"), how: T("Dizler hafif bükük, öne eğil, kollar ve başın sarksın; yavaşça doğrul.", "Knees soft, fold forward and let your arms and head hang; roll up slowly.")),
        Move(name: T("Ayak bileklerini çevir", "Ankle circles"), how: T("Bir ayağını kaldır, bileğini iki yöne çevir; ayak değiştir.", "Lift one foot and circle the ankle both ways; switch feet.")),
        Move(name: T("Müzikle hareket et", "Move to the music"), how: T("Müziğin ritmine göre hafifçe dans et; keyfine bak.", "Dance lightly to the beat; just enjoy it.")),
        Move(name: T("Göğsünü aç", "Chest opener"), how: T("Ellerini arkada birleştir, göğsünü öne it, derin nefes al.", "Clasp your hands behind you, push your chest forward, breathe deeply.")),
    ]
    default: return [
        Move(name: T("Squat", "Squats"), how: T("Ayaklar omuz genişliğinde, kalçanı geriye it, in ve kalk.", "Feet shoulder-width apart, push your hips back, lower and stand up.")),
        Move(name: T("Şınav", "Push-ups"), how: T("Yerde şınav; zor gelirse dizlerini yere koy.", "Push-ups on the floor; drop to your knees if needed.")),
        Move(name: T("Jumping jack", "Jumping jacks"), how: T("Zıplayarak bacaklarını aç, kollarını başının üstünde birleştir.", "Jump your feet apart while bringing your arms overhead.")),
        Move(name: T("Plank", "Plank"), how: T("Ön kollar ve ayak uçları yerde, vücut düz; karnını sık, bekle.", "Forearms and toes on the floor, body straight; brace and hold.")),
        Move(name: T("Öne hamle", "Lunges"), how: T("Bir adım öne at, iki diz 90 derece, geri dön; bacak değiştir.", "Step forward, both knees at 90 degrees, return; switch legs.")),
        Move(name: T("Köprü", "Glute bridge"), how: T("Sırtüstü yat, dizler bükük; kalçanı kaldır, sık, indir.", "Lie on your back, knees bent; lift your hips, squeeze, lower.")),
        Move(name: T("Dağcı", "Mountain climbers"), how: T("Şınav pozisyonunda dizlerini sırayla göğsüne çek, hızlı.", "In a push-up position, drive your knees to your chest in turn, fast.")),
        Move(name: T("Yerinde koş", "Run in place"), how: T("Yerinde hafif koş; son 20 saniye hızlan.", "Jog in place; speed up for the last 20 seconds.")),
    ]
    }
}
var MOVES: [Move] { movesFor(place: settings.place, goal: settings.goal) }
/// Bir hareketin süresi (saniye)
let MOVE_SEC: Double = isTrial ? 5 : 60

// MARK: - Arayüz yardımcıları

let C_BG1    = NSColor(srgbRed: 0.07, green: 0.10, blue: 0.13, alpha: 1)
let C_BG2    = NSColor(srgbRed: 0.02, green: 0.03, blue: 0.045, alpha: 1)
let C_WHITE  = NSColor(srgbRed: 0.95, green: 0.96, blue: 0.99, alpha: 1)
let C_MUTED  = NSColor(srgbRed: 0.60, green: 0.64, blue: 0.74, alpha: 1)
let C_FAINT  = NSColor(srgbRed: 0.38, green: 0.42, blue: 0.51, alpha: 1)
let C_ACCENT = NSColor(srgbRed: 0.36, green: 0.82, blue: 0.66, alpha: 1)
let C_WARN   = NSColor(srgbRed: 0.97, green: 0.47, blue: 0.42, alpha: 1)
let C_NIGHT  = NSColor(srgbRed: 0.58, green: 0.64, blue: 0.98, alpha: 1)

final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class ActionButton: NSButton {
    var handler: (() -> Void)?
    private var icon: String?
    /// Dar yerlerde (küçük sayaç) yalnızca ikon gösterilir; yazı ipucu olur
    var iconOnly = false
    private let titleFont: NSFont
    private let titleColor: NSColor

    /// icon: SF Symbols adı; yazının soluna aynı renkte çizilir
    init(_ title: String, icon: String? = nil, primary: Bool, frame: NSRect, fontSize: CGFloat, color: NSColor = C_ACCENT) {
        titleFont = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        titleColor = primary ? C_BG2 : C_WHITE
        self.icon = icon
        super.init(frame: frame)
        isBordered = false
        wantsLayer = true
        layer?.cornerRadius = frame.height / 2
        layer?.backgroundColor = primary ? color.cgColor : NSColor(white: 1, alpha: 0.08).cgColor
        layer?.borderWidth = primary ? 0 : 1
        layer?.borderColor = NSColor(white: 1, alpha: 0.16).cgColor
        setTitle(title)
        target = self
        action = #selector(fire)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc func fire() { handler?() }

    /// Biçimi koruyarak yazıyı (ve istenirse ikonu) değiştirir
    func setTitle(_ t: String, icon newIcon: String? = nil) {
        if let i = newIcon { icon = i }
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: titleColor, .paragraphStyle: ps]
        let out = NSMutableAttributedString()
        if let name = icon, let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) {
            let cfg = NSImage.SymbolConfiguration(pointSize: titleFont.pointSize * 0.92, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [titleColor]))
            if let img = base.withSymbolConfiguration(cfg) {
                let att = NSTextAttachment()
                att.image = img
                att.bounds = NSRect(x: 0, y: (titleFont.capHeight - img.size.height) / 2,
                                    width: img.size.width, height: img.size.height)
                out.append(NSAttributedString(attachment: att))
                out.append(NSAttributedString(string: "  "))
            }
        }
        if iconOnly && out.length > 0 {
            out.deleteCharacters(in: NSRange(location: out.length - 2, length: 2))
            toolTip = t
        } else {
            out.append(NSAttributedString(string: t))
        }
        out.addAttributes(attrs, range: NSRange(location: 0, length: out.length))
        attributedTitle = out
    }

    func setActive(_ on: Bool) {
        isEnabled = on
        alphaValue = on ? 1 : 0.3
    }
}

func label(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor,
           _ frame: NSRect, mono: Bool = false, tracking: CGFloat = 0) -> NSTextField {
    let t = NSTextField(labelWithString: text)
    t.frame = frame
    t.drawsBackground = false
    t.isBezeled = false
    t.isEditable = false
    t.isSelectable = false
    t.lineBreakMode = .byTruncatingTail
    t.maximumNumberOfLines = 1
    let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
                    : NSFont.systemFont(ofSize: size, weight: weight)
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    t.attributedStringValue = NSAttributedString(string: text, attributes: [
        .font: font, .foregroundColor: color, .kern: tracking, .paragraphStyle: ps
    ])
    return t
}

/// Ekran ölçüsüne göre yerleşim bilgisi
struct Canvas {
    let view: NSView, w: CGFloat, h: CGFloat, s: CGFloat
    var cy: CGFloat { h / 2 }
    func row(_ y: CGFloat, _ height: CGFloat) -> NSRect { NSRect(x: 0, y: y, width: w, height: height) }
}

// MARK: - Akış: soru → seans → özet

final class Controller {
    enum Phase { case prompt, confirm, settings, workout, summary, notice }

    var phase = Phase.prompt
    var roots: [NSView] = []
    var windows: [KeyWindow] = []
    var contents: [NSView] = []
    var clocks: [NSTextField] = []
    var fills: [NSView] = []
    var barW: [CGFloat] = []
    var timer: Timer?
    var deadline: Timer?
    /// Küçültülmüş seansta köşede duran küçük sayaç (müzik açmak vb. için bilgisayar kullanılabilir)
    var mini: NSPanel?
    var miniClock: NSTextField?
    /// Spor ekranından açılan ayar penceresi
    var settingsWindow: SettingsWindow?
    /// Hareket önerisi etiketleri (her ekranda) ve bu seansın başlangıç hareketi
    var moveNames: [NSTextField] = []
    var moveHows: [NSTextField] = []
    var moveNexts: [NSTextField] = []
    var moveOffset = Int.random(in: 0..<MOVES.count)
    var moveIndex = -1
    var start = Date()
    let triggeredAt = Date()
    let music = MusicPlayer()
    /// Seans ekranlarındaki (ve küçük sayaçtaki) müzik düğmeleri
    var muteButtons: [ActionButton] = []
    var skipButtons: [ActionButton] = []
    /// Duraklatma: duraklatıldığı an (nil = sayaç akıyor); devam edince başlangıç o kadar ileri kayar
    var pausedAt: Date?
    var pauseButtons: [ActionButton] = []
    var kickers: [NSTextField] = []
    var miniKicker: NSTextField?

    // MARK: Pencereler

    func setup() {
        for (i, screen) in NSScreen.screens.enumerated() {
            let f = screen.frame
            let win = KeyWindow(contentRect: f, styleMask: .borderless, backing: .buffered, defer: false)
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            win.isOpaque = true
            win.hasShadow = false
            win.backgroundColor = C_BG2
            win.isReleasedWhenClosed = false
            // Ekran yakalama/paylaşımında bu pencere gösterilmesin (destekleyen yakalayıcılarda)
            win.sharingType = .none

            let root = NSView(frame: NSRect(origin: .zero, size: f.size))
            root.wantsLayer = true
            let grad = CAGradientLayer()
            grad.frame = root.bounds
            grad.colors = [C_BG1.cgColor, C_BG2.cgColor]
            grad.startPoint = CGPoint(x: 0.5, y: 1)
            grad.endPoint = CGPoint(x: 0.5, y: 0)
            root.layer?.addSublayer(grad)
            win.contentView = root

            if i == 0 { win.makeKeyAndOrderFront(nil) } else { win.orderFrontRegardless() }
            windows.append(win); roots.append(root)
        }

        NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] ev in
            guard let self = self else { return ev }
            // Ayar penceresi açıkken tuşlar ona gitsin
            if self.phase == .settings { return ev }
            self.key(ev.keyCode); return nil
        }
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] ev in
            if self?.phase == .summary { self?.quit() }
            return ev
        }
        if let n = notice { showNotice(n) } else { showPrompt() }
    }

    /// Her ekranın içeriğini yeniden kurar
    func render(_ build: (Canvas, Int) -> Void) {
        contents.forEach { $0.removeFromSuperview() }
        contents = []; clocks = []; fills = []; barW = []
        moveNames = []; moveHows = []; moveNexts = []; muteButtons = []; skipButtons = []
        pauseButtons = []; kickers = []
        for (i, root) in roots.enumerated() {
            let c = NSView(frame: root.bounds)
            c.alphaValue = 0
            root.addSubview(c)
            let s = max(0.62, min(1.05, root.bounds.width / 1512.0))
            build(Canvas(view: c, w: root.bounds.width, h: root.bounds.height, s: s), i)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.4
                c.animator().alphaValue = 1
            }
            contents.append(c)
        }
    }

    func key(_ code: UInt16) {
        let enter = code == 36 || code == 76, esc = code == 53
        switch phase {
        case .prompt:  if enter { startWorkout() } else if esc { askToSkip() }
                       else if code == 14 { askToSnooze() } else if code == 0 { openSettings() }  // E, A
        case .settings: break
        case .confirm: if esc { showPrompt(first: false) }
        case .workout: if esc { finishWorkout(early: true) } else if code == 46 { minimize() }  // M
                       else if code == 49 { togglePause() }  // Boşluk
                       else if code == 45 { music.skip() }  // N
                       else if code == 40 { toggleMusic() }  // K
        case .summary: quit()
        case .notice:  if enter { quit() }
        }
    }

    // MARK: 0) Gece uyarıları — yalnızca "Tamam" ile kapanır

    func showNotice(_ n: Notice) {
        phase = .notice
        let hour = Journal.timeFmt.string(from: triggeredAt)
        let title = n == .prepare ? T("Uyku hazırlığı.", "Wind down.") : T("Uyku vakti.", "Bedtime.")
        let line = n == .prepare ? T("Uyumak için hazırlıklarını yap.", "Start getting ready for bed.") : T("Bilgisayarı kapat, iyi geceler.", "Shut the computer down. Good night.")
        let t = todayStats()
        let footer = T("Bugün: \(t.sessions) seans · \(t.sportMin) dk hareket · \(t.passes) pas", "Today: \(t.sessions) sessions · \(t.sportMin) min exercise · \(t.passes) skipped")

        render { cv, _ in
            let s = cv.s, cy = cv.cy
            cv.view.addSubview(label(T("SAAT ", "TIME ") + hour, 14 * s, .semibold, C_NIGHT, cv.row(cy + 210 * s, 26 * s), tracking: 3))
            cv.view.addSubview(label(title, 104 * s, .bold, C_WHITE, cv.row(cy + 64 * s, 134 * s)))
            cv.view.addSubview(label(line, 28 * s, .medium, C_NIGHT, cv.row(cy + 8 * s, 42 * s)))
            cv.view.addSubview(label(footer, 19 * s, .regular, C_MUTED, cv.row(cy - 40 * s, 30 * s)))
            let bw = 220 * s, bh = 62 * s
            let ok = ActionButton(T("Tamam", "OK"), icon: "checkmark", primary: true,
                                  frame: NSRect(x: (cv.w - bw) / 2, y: cy - 150 * s, width: bw, height: bh),
                                  fontSize: 22 * s, color: C_NIGHT)
            ok.handler = { [weak self] in self?.quit() }
            cv.view.addSubview(ok)
            cv.view.addSubview(label(T("Enter  tamam", "Enter  OK"), 13 * s, .regular, C_FAINT, cv.row(58, 22), tracking: 1.2))
        }
        NSSound(named: "Purr")?.play()
    }

    // MARK: 1) Soru

    func showPrompt(first: Bool = true) {
        phase = .prompt
        let today = DayStats(journal.today())
        let hour = Journal.timeFmt.string(from: triggeredAt)
        let tally: String
        if today.sessions + today.passes == 0 {
            tally = T("Bugünün ilk seansı.", "First session of the day.")
        } else {
            tally = T("Bugün: \(today.sessions) seans · \(today.sportMin) dk hareket · \(today.passes) pas", "Today: \(today.sessions) sessions · \(today.sportMin) min exercise · \(today.passes) skipped")
        }

        render { cv, _ in
            let s = cv.s, cy = cv.cy
            cv.view.addSubview(label(T("SAAT ", "TIME ") + hour + (isTrial ? T("  ·  DENEME", "  ·  TRIAL") : ""), 14 * s, .semibold, C_FAINT,
                                     cv.row(cy + 210 * s, 26 * s), tracking: 3))
            cv.view.addSubview(label(T("Hareket vakti.", "Time to move."), 112 * s, .bold, C_WHITE,
                                     cv.row(cy + 64 * s, 140 * s)))
            cv.view.addSubview(label(tally, 22 * s, .regular, C_MUTED,
                                     cv.row(cy + 14 * s, 34 * s)))

            let bw = 300 * s, bh = 66 * s, gap = 22 * s
            let x0 = (cv.w - (bw * 2 + gap)) / 2, by = cy - 110 * s
            let go = ActionButton(T("Başlıyorum", "Let's go") + " · \(isTrial ? T("20 sn", "20 s") : "\(SESSION_MIN) \(T("dk", "min"))")", icon: "play.fill", primary: true,
                                  frame: NSRect(x: x0, y: by, width: bw, height: bh), fontSize: 22 * s)
            go.handler = { [weak self] in self?.startWorkout() }
            let pass = ActionButton(T("Pas geçiyorum", "Skip this one"), icon: "forward.end.fill", primary: false,
                                    frame: NSRect(x: x0 + bw + gap, y: by, width: bw, height: bh), fontSize: 22 * s)
            pass.handler = { [weak self] in self?.askToSkip() }
            cv.view.addSubview(go); cv.view.addSubview(pass)

            let sw = 220 * s, sh = 50 * s
            let later = ActionButton(T("\(SNOOZE_MIN) dk ertele", "Snooze \(SNOOZE_MIN) min"), icon: "clock.arrow.circlepath", primary: false,
                                     frame: NSRect(x: (cv.w - sw) / 2, y: by - sh - 24 * s, width: sw, height: sh),
                                     fontSize: 17 * s)
            later.handler = { [weak self] in self?.askToSnooze() }
            cv.view.addSubview(later)

            // Sağ üst köşede, göze batmayan ayar düğmesi
            let aw = 132 * s, ah = 40 * s, m = 28 * s
            let gear = ActionButton(T("Ayarlar", "Settings"), icon: "gearshape.fill", primary: false,
                                    frame: NSRect(x: cv.w - aw - m, y: cv.h - ah - m - 24, width: aw, height: ah),
                                    fontSize: 15 * s)
            gear.handler = { [weak self] in self?.openSettings() }
            cv.view.addSubview(gear)

            cv.view.addSubview(label(T("Enter  başla        E  ertele        A  ayarlar        Esc  pas geç", "Enter  start        E  snooze        A  settings        Esc  skip"), 13 * s, .regular,
                                     C_FAINT, cv.row(58, 22), tracking: 1.2))
        }
        guard first else { return }
        NSSound(named: "Hero")?.play()
        startDeadline()
    }

    /// Bu süre içinde cevap verilmezse seans "cevapsız" sayılır.
    func startDeadline() {
        deadline?.invalidate()
        deadline = Timer.scheduledTimer(withTimeInterval: ANSWER_TIMEOUT, repeats: false) { [weak self] _ in
            guard let self = self, self.phase == .prompt || self.phase == .confirm else { return }
            journal.append(.noAnswer, planned: SESSION_MIN, done: 0, at: self.triggeredAt)
            self.quit()
        }
    }

    // MARK: 1a) Ayarlar — spor ekranından açılır, kapanınca soruya dönülür

    func openSettings() {
        guard phase == .prompt, settingsWindow == nil else { return }
        phase = .settings
        // Ayar penceresindeki açılır menüler tam ekranın arkasında kalmasın diye tam ekranı gizle.
        // Ayarlarla uğraşırken süre işlemez; pencere kapanınca 5 dakika yeniden başlar.
        deadline?.invalidate()
        windows.forEach { $0.orderOut(nil) }
        let sw = SettingsWindow { [weak self] in self?.closeSettings() }
        settingsWindow = sw
        sw.show()
        sw.win.level = .floating
    }

    func closeSettings() {
        guard phase == .settings else { return }
        // Pencere kapanma çağrısının içindeyiz; nesneyi bir sonraki turda bırak
        DispatchQueue.main.async { [weak self] in self?.settingsWindow = nil }
        for (i, win) in windows.enumerated() {
            if i == 0 { win.makeKeyAndOrderFront(nil) } else { win.orderFrontRegardless() }
        }
        NSApp.activate(ignoringOtherApps: true)
        showPrompt(first: false)  // yeni süre düğmeye yansısın
        startDeadline()
    }

    // MARK: 1b) Pas / erteleme onayı — "Emin misin?" sorusuna düğmeyle cevap verilir

    enum ConfirmKind { case skip, snooze }

    func askToSkip() { askConfirm(.skip) }
    func askToSnooze() { askConfirm(.snooze) }

    func askConfirm(_ kind: ConfirmKind) {
        guard phase == .prompt else { return }
        phase = .confirm
        let t = todayStats()
        let n = t.passes + 1
        let missed = t.missedMin + SESSION_MIN
        let title: String, line: String, yes: String
        switch kind {
        case .skip:
            title = T("Bugün \(n). pas olacak.", "Skip #\(n) today.")
            line = T("Bugün toplam \(missed) dakika hareketten mahrum kalacaksın.", "That's \(missed) minutes of movement missed today.")
            yes = T("Evet, pas geç", "Yes, skip")
        case .snooze:
            let next = Journal.timeFmt.string(from: Date().addingTimeInterval(Double(SNOOZE_MIN) * 60))
            title = T("\(SNOOZE_MIN) dk ertelensin mi?", "Snooze \(SNOOZE_MIN) min?")
            line = T("Sonraki uyarı: \(next). Bugünkü diğer uyarılar da \(SNOOZE_MIN) dk kayacak.",
                     "It'll be back at \(next); today's later reminders shift by \(SNOOZE_MIN) min too.")
            yes = T("Evet, ertele", "Yes, snooze")
        }

        render { cv, _ in
            let s = cv.s, cy = cv.cy
            cv.view.addSubview(label(T("EMİN MİSİN?", "ARE YOU SURE?"), 14 * s, .semibold, C_WARN, cv.row(cy + 200 * s, 26 * s), tracking: 3))
            cv.view.addSubview(label(title, 84 * s, .bold, C_WHITE, cv.row(cy + 74 * s, 110 * s)))
            cv.view.addSubview(label(line, 28 * s, .medium, C_WARN, cv.row(cy + 20 * s, 42 * s)))

            // İki net seçenek: hangisine basıldıysa o yapılır
            let bw = 260 * s, bh = 60 * s, gap = 22 * s
            let x0 = (cv.w - (bw * 2 + gap)) / 2, by = cy - 90 * s
            let ok = ActionButton(yes, icon: kind == .skip ? "forward.end.fill" : "clock.arrow.circlepath", primary: true,
                                  frame: NSRect(x: x0, y: by, width: bw, height: bh),
                                  fontSize: 21 * s, color: C_WARN)
            ok.handler = { [weak self] in
                switch kind { case .skip: self?.confirmSkip(); case .snooze: self?.snooze() }
            }
            let go = ActionButton(T("Harekete başla", "Start moving"), icon: "play.fill", primary: true,
                                  frame: NSRect(x: x0 + bw + gap, y: by, width: bw, height: bh), fontSize: 21 * s)
            go.handler = { [weak self] in self?.startWorkout() }
            cv.view.addSubview(ok); cv.view.addSubview(go)

            let bk = 180 * s, bkh = 46 * s
            let back = ActionButton(T("Geri dön", "Go back"), icon: "arrow.uturn.backward", primary: false,
                                    frame: NSRect(x: (cv.w - bk) / 2, y: by - bkh - 24 * s, width: bk, height: bkh),
                                    fontSize: 16 * s)
            back.handler = { [weak self] in self?.showPrompt(first: false) }
            cv.view.addSubview(back)

            cv.view.addSubview(label(T("Esc  geri dön", "Esc  go back"), 13 * s, .regular, C_FAINT, cv.row(58, 22), tracking: 1.2))
        }
    }

    /// Pas sayılmaz; bu uyarı ve bugünkü sonrakiler SNOOZE_MIN dakika kayar.
    func snooze() {
        guard phase == .confirm else { return }
        deadline?.invalidate()
        journal.snooze()
        print("ertelendi: \(SNOOZE_MIN) dk (bugünkü kayma :\(String(format: "%02d", journal.todayShift())))")
        quit()
    }

    func confirmSkip() {
        guard phase == .confirm else { return }
        deadline?.invalidate()
        journal.append(.skipped, planned: SESSION_MIN, done: 0, at: triggeredAt)
        quit()
    }

    // MARK: 2) Seans

    func startWorkout() {
        guard phase == .prompt || phase == .confirm else { return }
        deadline?.invalidate()
        phase = .workout
        let showMoves = settings.moves
        let withMusic = settings.music && !musicFiles().isEmpty
        render { cv, _ in
            let s = cv.s, cy = cv.cy
            let kicker = label(self.kickerText(), 14 * s, .semibold,
                               C_FAINT, cv.row(cy + 190 * s, 26 * s), tracking: 3)
            cv.view.addSubview(kicker)
            self.kickers.append(kicker)
            let clock = label("00:00", 150 * s, .medium, C_ACCENT, cv.row(cy - 10 * s, 180 * s), mono: true)
            cv.view.addSubview(clock)

            let bw = min(620, cv.w * 0.45)
            let track = NSView(frame: NSRect(x: (cv.w - bw) / 2, y: cy - 40 * s, width: bw, height: 6))
            track.wantsLayer = true
            track.layer?.backgroundColor = NSColor(white: 1, alpha: 0.09).cgColor
            track.layer?.cornerRadius = 3
            let fill = NSView(frame: NSRect(x: 0, y: 0, width: 0, height: 6))
            fill.wantsLayer = true
            fill.layer?.backgroundColor = C_ACCENT.cgColor
            fill.layer?.cornerRadius = 3
            track.addSubview(fill)
            cv.view.addSubview(track)

            if showMoves {
                let name = label(" ", 36 * s, .bold, C_WHITE, cv.row(cy - 100 * s, 48 * s))
                let how = label(" ", 20 * s, .regular, C_MUTED, cv.row(cy - 138 * s, 30 * s))
                let next = label(" ", 14 * s, .medium, C_FAINT, cv.row(cy - 168 * s, 22 * s), tracking: 1)
                cv.view.addSubview(name); cv.view.addSubview(how); cv.view.addSubview(next)
                self.moveNames.append(name); self.moveHows.append(how); self.moveNexts.append(next)
            } else {
                cv.view.addSubview(label(T("Bilgisayar seni bekler.", "The computer can wait."), 22 * s, .regular, C_MUTED,
                                         cv.row(cy - 100 * s, 34 * s)))
            }

            // Düğmeler: Duraklat · Küçült · (Sonraki parça · Müziği kapat) · Erken bitir
            let ew = (withMusic ? 196 : 220) * s, eh = 52 * s, gap = 16 * s
            let count = CGFloat(withMusic ? 5 : 3)
            let x0 = (cv.w - (ew * count + gap * (count - 1))) / 2
            let by = cy - (showMoves ? 250 : 190) * s
            var x = x0
            let pauseB = ActionButton(T("Duraklat", "Pause"), icon: "pause.fill", primary: false,
                                      frame: NSRect(x: x, y: by, width: ew, height: eh), fontSize: 17 * s)
            pauseB.handler = { [weak self] in self?.togglePause() }
            cv.view.addSubview(pauseB)
            self.pauseButtons.append(pauseB)
            x += ew + gap
            let shrink = ActionButton(T("Küçült", "Shrink"), icon: "arrow.down.right.and.arrow.up.left", primary: false,
                                      frame: NSRect(x: x, y: by, width: ew, height: eh), fontSize: 17 * s)
            shrink.handler = { [weak self] in self?.minimize() }
            cv.view.addSubview(shrink)
            x += ew + gap
            if withMusic {
                let skip = ActionButton(T("Sonraki parça", "Next track"), icon: "forward.fill", primary: false,
                                        frame: NSRect(x: x, y: by, width: ew, height: eh), fontSize: 17 * s)
                skip.handler = { [weak self] in self?.music.skip() }
                cv.view.addSubview(skip)
                self.skipButtons.append(skip)
                x += ew + gap
                let mute = ActionButton(T("Müziği kapat", "Mute music"), icon: "speaker.slash.fill", primary: false,
                                        frame: NSRect(x: x, y: by, width: ew, height: eh), fontSize: 17 * s)
                mute.handler = { [weak self] in self?.toggleMusic() }
                cv.view.addSubview(mute)
                self.muteButtons.append(mute)
                x += ew + gap
            }
            let early = ActionButton(T("Erken bitir", "End early"), icon: "stop.fill", primary: false,
                                     frame: NSRect(x: x, y: by, width: ew, height: eh), fontSize: 17 * s)
            early.handler = { [weak self] in self?.finishWorkout(early: true) }
            cv.view.addSubview(early)

            cv.view.addSubview(label(T("Boşluk  duraklat        M  küçült", "Space  pause        M  shrink") + (withMusic ? T("        N  sonraki parça        K  müziği kapat/aç", "        N  next track        K  mute/unmute") : "") + T("        Esc  erken bitir", "        Esc  end early"),
                                     13 * s, .regular, C_FAINT, cv.row(58, 22), tracking: 1.2))
            self.clocks.append(clock); self.fills.append(fill); self.barW.append(bw)
        }

        start = Date()
        pausedAt = nil
        if settings.music { music.start() }
        refreshMusicButtons()
        refreshPause()
        tick()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Seansın geçen süresi; duraklatılmışken donar
    func elapsedNow() -> TimeInterval { (pausedAt ?? Date()).timeIntervalSince(start) }

    func kickerText() -> String {
        if pausedAt != nil { return T("DURAKLATILDI  ·  DEVAM İÇİN BOŞLUK", "PAUSED  ·  SPACE TO RESUME") }
        return isTrial ? T("HAREKET  ·  DENEME", "MOVE  ·  TRIAL") : T("HAREKET  ·  \(SESSION_MIN) DAKİKA", "MOVE  ·  \(SESSION_MIN) MINUTES")
    }

    /// Duraklat / devam et: sayaç, hareket sırası ve müzik birlikte durur
    func togglePause() {
        guard phase == .workout else { return }
        if let p = pausedAt {
            start = start.addingTimeInterval(Date().timeIntervalSince(p))
            pausedAt = nil
            music.hold(false)
        } else {
            pausedAt = Date()
            music.hold(true)
        }
        refreshPause()
        refreshMusicButtons()
        tick()
    }

    func refreshPause() {
        let paused = pausedAt != nil
        pauseButtons.forEach { $0.setTitle(paused ? T("Devam et", "Resume") : T("Duraklat", "Pause"), icon: paused ? "play.fill" : "pause.fill") }
        func set(_ f: NSTextField, _ text: String, _ color: NSColor) {
            let attrs = f.attributedStringValue.length > 0 ? f.attributedStringValue.attributes(at: 0, effectiveRange: nil) : [:]
            let m = NSMutableAttributedString(string: text, attributes: attrs)
            m.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: m.length))
            f.attributedStringValue = m
        }
        kickers.forEach { set($0, kickerText(), paused ? C_WARN : C_FAINT) }
        if let k = miniKicker { set(k, paused ? T("DURAKLATILDI", "PAUSED") : T("HAREKET", "MOVING"), paused ? C_WARN : C_FAINT) }
        (clocks + [miniClock].compactMap { $0 }).forEach { $0.alphaValue = paused ? 0.4 : 1 }
    }

    func tick() {
        let elapsed = elapsedNow()
        let remain = SESSION_SEC - elapsed
        if remain <= 0 { finishWorkout(early: false); return }
        let sec = Int(ceil(remain))
        let text = String(format: "%02d:%02d", sec / 60, sec % 60)
        for c in clocks where c.stringValue != text {
            // Biçimi (font, renk, ortalama) koruyarak yalnızca metni değiştir
            let attrs = c.attributedStringValue.attributes(at: 0, effectiveRange: nil)
            c.attributedStringValue = NSAttributedString(string: text, attributes: attrs)
        }
        let ratio = CGFloat(min(1, elapsed / SESSION_SEC))
        for (i, f) in fills.enumerated() { f.frame.size.width = barW[i] * ratio }
        updateMove(elapsed)
        if let c = miniClock, c.stringValue != text {
            let attrs = c.attributedStringValue.attributes(at: 0, effectiveRange: nil)
            c.attributedStringValue = NSAttributedString(string: text, attributes: attrs)
        }
    }

    /// Dakikada bir sıradaki harekete geç
    func updateMove(_ elapsed: TimeInterval) {
        guard !moveNames.isEmpty else { return }
        let i = Int(elapsed / MOVE_SEC)
        guard i != moveIndex else { return }
        if moveIndex >= 0 { NSSound(named: "Tink")?.play() }
        moveIndex = i
        let cur = MOVES[(moveOffset + i) % MOVES.count]
        let nxt = MOVES[(moveOffset + i + 1) % MOVES.count]
        let hasNext = Double(i + 1) * MOVE_SEC < SESSION_SEC
        func set(_ fields: [NSTextField], _ text: String) {
            for f in fields {
                let attrs = f.attributedStringValue.length > 0
                    ? f.attributedStringValue.attributes(at: 0, effectiveRange: nil) : [:]
                f.attributedStringValue = NSAttributedString(string: text, attributes: attrs)
            }
        }
        set(moveNames, cur.name)
        set(moveHows, cur.how)
        set(moveNexts, hasNext ? T("SIRADAKİ:  ", "NEXT:  ") + nxt.name.uppercased(with: Locale(identifier: EN ? "en_US" : "tr_TR"))
                                : T("SON HAREKET", "LAST MOVE"))
    }

    /// Uygulamanın müziğini sustur / yeniden aç (kullanıcı kendi müziğini dinliyorsa)
    func toggleMusic() {
        music.toggleMute()
        refreshMusicButtons()
    }

    func refreshMusicButtons() {
        let m = music.muted
        muteButtons.forEach { $0.setTitle(m ? T("Müziği aç", "Unmute music") : T("Müziği kapat", "Mute music"), icon: m ? "speaker.wave.2.fill" : "speaker.slash.fill") }
        skipButtons.forEach { $0.setActive(!m && pausedAt == nil) }
    }

    // MARK: 2b) Küçültülmüş seans — sayaç sürer, bilgisayar kullanılabilir

    func minimize() {
        guard phase == .workout, mini == nil else { return }
        let withMusic = music.isPlaying
        let bw: CGFloat = 98, bh: CGFloat = 28, gap: CGFloat = 10
        let n: CGFloat = withMusic ? 4 : 3
        let w: CGFloat = bw * n + gap * (n - 1) + 40, h: CGFloat = 112, m: CGFloat = 20
        let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let panel = NSPanel(contentRect: NSRect(x: vf.maxX - w - m, y: vf.maxY - h - m, width: w, height: h),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.sharingType = .none

        let root = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        root.wantsLayer = true
        root.layer?.cornerRadius = 18
        root.layer?.backgroundColor = C_BG2.withAlphaComponent(0.94).cgColor
        root.layer?.borderWidth = 1
        root.layer?.borderColor = NSColor(white: 1, alpha: 0.12).cgColor
        panel.contentView = root

        let kick = label(T("HAREKET", "MOVING"), 10, .semibold, C_FAINT, NSRect(x: 0, y: h - 26, width: w, height: 16), tracking: 2.5)
        root.addSubview(kick)
        let clock = label("00:00", 34, .medium, C_ACCENT, NSRect(x: 0, y: 44, width: w, height: 42), mono: true)
        root.addSubview(clock)
        let x0: CGFloat = 20
        let pauseB = ActionButton(" ", primary: false, frame: NSRect(x: x0, y: 12, width: bw, height: bh), fontSize: 13)
        pauseB.iconOnly = true
        pauseB.handler = { [weak self] in self?.togglePause() }
        root.addSubview(pauseB)
        pauseButtons.append(pauseB)
        let big = ActionButton(T("Büyüt", "Expand"), icon: "arrow.up.left.and.arrow.down.right", primary: false, frame: NSRect(x: x0 + bw + gap, y: 12, width: bw, height: bh), fontSize: 13)
        big.handler = { [weak self] in self?.expand() }
        let end = ActionButton(T("Erken bitir", "End early"), icon: "stop.fill", primary: false,
                               frame: NSRect(x: x0 + 2 * (bw + gap), y: 12, width: bw, height: bh), fontSize: 13)
        end.handler = { [weak self] in self?.finishWorkout(early: true) }
        root.addSubview(big); root.addSubview(end)
        if withMusic {
            end.frame.origin.x = x0 + 3 * (bw + gap)
            let mute = ActionButton(" ", primary: false, frame: NSRect(x: x0 + 2 * (bw + gap), y: 12, width: bw, height: bh), fontSize: 13)
            mute.iconOnly = true
            mute.handler = { [weak self] in self?.toggleMusic() }
            root.addSubview(mute)
            muteButtons.append(mute)
            refreshMusicButtons()
        }

        mini = panel; miniClock = clock; miniKicker = kick
        refreshPause()
        tick()
        windows.forEach { $0.orderOut(nil) }
        panel.orderFrontRegardless()
        NSApp.deactivate()
    }

    /// Tam ekrana geri döner (Büyüt, ya da seans bitince özet için)
    func expand() {
        guard let panel = mini else { return }
        panel.orderOut(nil)
        mini = nil; miniClock = nil; miniKicker = nil
        muteButtons.removeAll { $0.window === panel }
        pauseButtons.removeAll { $0.window === panel }
        for (i, win) in windows.enumerated() {
            if i == 0 { win.makeKeyAndOrderFront(nil) } else { win.orderFrontRegardless() }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func finishWorkout(early: Bool) {
        guard phase == .workout else { return }
        timer?.invalidate()
        music.stop()
        expand()
        // run.sh: seans sırasındaki hareketsizlik "masadan kalktın" sayılmasın
        if !isTrial {
            try? "\(Int(Date().timeIntervalSince1970))\n".write(to: DATA_DIR.appendingPathComponent("son_seans"),
                                                               atomically: true, encoding: .utf8)
        }
        let elapsed = elapsedNow()
        let doneMin = early ? min(SESSION_MIN, Int(elapsed / 60)) : SESSION_MIN

        if !early || doneMin >= SESSION_MIN {
            journal.append(.done, planned: SESSION_MIN, done: SESSION_MIN, at: triggeredAt)
            NSSound(named: "Glass")?.play()
            showDone()
        } else if doneMin == 0 {
            journal.append(.skipped, planned: SESSION_MIN, done: 0, at: triggeredAt)
            showPassSummary()
        } else {
            journal.append(.partial, planned: SESSION_MIN, done: doneMin, at: triggeredAt)
            showPartial(doneMin)
        }
    }

    // MARK: 3) Özet

    func summary(kicker: String, kickerColor: NSColor, title: String,
                 line: String, lineColor: NSColor, footer: String) {
        phase = .summary
        render { cv, _ in
            let s = cv.s, cy = cv.cy
            cv.view.addSubview(label(kicker, 14 * s, .semibold, kickerColor, cv.row(cy + 190 * s, 26 * s), tracking: 3))
            cv.view.addSubview(label(title, 96 * s, .bold, C_WHITE, cv.row(cy + 50 * s, 124 * s)))
            cv.view.addSubview(label(line, 30 * s, .medium, lineColor, cv.row(cy - 10 * s, 44 * s)))
            cv.view.addSubview(label(footer, 20 * s, .regular, C_MUTED, cv.row(cy - 70 * s, 32 * s)))
            cv.view.addSubview(label(T("Kapatmak için bir tuşa bas ya da tıkla", "Press any key or click to close"), 13 * s, .regular, C_FAINT,
                                     cv.row(58, 22), tracking: 1.2))
        }
        Timer.scheduledTimer(withTimeInterval: SUMMARY_SEC, repeats: false) { [weak self] _ in self?.quit() }
    }

    func todayStats() -> DayStats {
        // Deneme modunda kayıt yazılmadığından bugünkü tabloya bu seans eklenmez.
        DayStats(journal.today())
    }

    func showPassSummary() {
        let t = todayStats()
        let n = max(1, t.passes)
        summary(kicker: T("PAS GEÇİLDİ", "SKIPPED"), kickerColor: C_WARN,
                title: T("Bugün \(n). pas.", "Skip #\(n) today."),
                line: T("Bugün toplam \(max(t.missedMin, SESSION_MIN)) dakika hareketten mahrum kaldın.", "\(max(t.missedMin, SESSION_MIN)) minutes of exercise missed today."),
                lineColor: C_WARN,
                footer: T("Bugün yapılan: \(t.sessions) seans · \(t.sportMin) dk hareket", "Done today: \(t.sessions) sessions · \(t.sportMin) min exercise"))
    }

    func showPartial(_ doneMin: Int) {
        let t = todayStats()
        summary(kicker: T("ERKEN BİTTİ", "ENDED EARLY"), kickerColor: C_WARN,
                title: T("\(doneMin) dk hareket.", "\(doneMin) min exercise."),
                line: T("Bugün toplam \(t.missedMin) dakika hareketten mahrum kaldın.", "\(t.missedMin) minutes of exercise missed today."),
                lineColor: C_WARN,
                footer: T("Bugün: \(t.sessions) seans · \(t.sportMin) dk hareket · \(t.passes) pas", "Today: \(t.sessions) sessions · \(t.sportMin) min exercise · \(t.passes) skipped"))
    }

    func showDone() {
        let t = todayStats()
        let n = max(1, t.sessions)
        let missed = t.missedMin > 0 ? T(" · \(t.missedMin) dk kaçırıldı", " · \(t.missedMin) min missed") : ""
        let streak = journal.streak()
        let streakText = streak >= 2 ? T(" · \(streak) gündür her gün hareket", " · \(streak)-day streak") : ""
        summary(kicker: T("TAMAMLANDI", "DONE"), kickerColor: C_ACCENT,
                title: T("Bugün \(n). seans.", "Session #\(n) today."),
                line: T("Bugün toplam \(max(t.sportMin, SESSION_MIN)) dakika hareket ettin.", "\(max(t.sportMin, SESSION_MIN)) minutes of exercise today."),
                lineColor: C_ACCENT,
                footer: T("\(t.passes) pas", "\(t.passes) skipped") + "\(missed)\(streakText)")
    }

    func quit() {
        timer?.invalidate()
        windows.forEach { $0.orderOut(nil) }
        exit(0)
    }
}

// MARK: - Ayar ekranı:  spor-vakti ayarlar

final class SettingsWindow: NSObject, NSWindowDelegate {
    var win: NSWindow!
    /// Pencere kapanınca (Kaydet, Vazgeç ya da kırmızı düğme)
    let onClose: () -> Void
    init(onClose: @escaping () -> Void) { self.onClose = onClose }
    let hours = NSPopUpButton(frame: .zero, pullsDown: false)
    let mins = NSPopUpButton(frame: .zero, pullsDown: false)
    let startH = NSPopUpButton(frame: .zero, pullsDown: false)
    let startM = NSPopUpButton(frame: .zero, pullsDown: false)
    let endH = NSPopUpButton(frame: .zero, pullsDown: false)
    let endM = NSPopUpButton(frame: .zero, pullsDown: false)
    let schedule = NSTextField(labelWithString: "")
    var sleepNote = NSTextField(labelWithString: "")
    let sleepBox = NSButton(checkboxWithTitle: T("Uyku uyarıları", "Bedtime reminders"), target: nil, action: nil)
    let movesBox = NSButton(checkboxWithTitle: T("Hareket önerileri göster", "Show move suggestions"), target: nil, action: nil)
    let lang = NSPopUpButton(frame: .zero, pullsDown: false)
    let placePop = NSPopUpButton(frame: .zero, pullsDown: false)
    let goalPop = NSPopUpButton(frame: .zero, pullsDown: false)
    let awayBox = NSButton(checkboxWithTitle: T("Masadan zaten kalktıysan uyarma", "Skip if I already got up"), target: nil, action: nil)
    let volume = NSSlider(value: 80, minValue: 10, maxValue: 100, target: nil, action: nil)
    let volumeLabel = NSTextField(labelWithString: "")
    let dur = NSPopUpButton(frame: .zero, pullsDown: false)
    let musicBox = NSButton(checkboxWithTitle: T("Hareket boyunca müzik çal", "Play music during exercise"), target: nil, action: nil)
    let musicInfo = NSTextField(labelWithString: "")
    let warn = NSTextField(labelWithString: "")
    let saveBtn = NSButton(title: T("Kaydet", "Save"), target: nil, action: nil)

    func text(_ str: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ frame: NSRect) -> NSTextField {
        let t = NSTextField(labelWithString: str)
        t.font = .systemFont(ofSize: size, weight: weight)
        t.textColor = color
        t.frame = frame
        return t
    }

    func show() {
        let W: CGFloat = 520, H: CGFloat = 800, L: CGFloat = 32, X: CGFloat = 190
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                       styleMask: [.titled, .closable], backing: .buffered, defer: false)
        win.title = T("Spor Vakti · Ayarlar", "Spor Vakti · Settings")
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = C_BG1
        win.isReleasedWhenClosed = false
        win.delegate = self
        let v = win.contentView!

        v.addSubview(text(T("Ayarlar", "Settings"), 24, .bold, C_WHITE, NSRect(x: L, y: H - 62, width: 300, height: 32)))

        // Saatler: başlangıç – bitiş
        v.addSubview(text(T("Hareket saatleri", "Exercise hours"), 14, .semibold, C_WHITE, NSRect(x: L, y: H - 112, width: 150, height: 20)))
        let hh = (0...23).map { String(format: "%02d", $0) }
        let mm = stride(from: 0, through: 55, by: 5).map { String(format: "%02d", $0) }
        for (p, items) in [(startH, hh), (startM, mm), (endH, hh), (endM, mm)] { p.addItems(withTitles: items) }
        startH.frame = NSRect(x: X, y: H - 116, width: 64, height: 26)
        v.addSubview(text(":", 14, .semibold, C_MUTED, NSRect(x: X + 66, y: H - 112, width: 8, height: 20)))
        startM.frame = NSRect(x: X + 74, y: H - 116, width: 64, height: 26)
        v.addSubview(text("–", 14, .semibold, C_MUTED, NSRect(x: X + 146, y: H - 112, width: 14, height: 20)))
        endH.frame = NSRect(x: X + 164, y: H - 116, width: 64, height: 26)
        v.addSubview(text(":", 14, .semibold, C_MUTED, NSRect(x: X + 230, y: H - 112, width: 8, height: 20)))
        endM.frame = NSRect(x: X + 238, y: H - 116, width: 64, height: 26)
        startH.selectItem(at: settings.startMin / 60); startM.selectItem(at: (settings.startMin % 60) / 5)
        endH.selectItem(at: settings.endMin / 60); endM.selectItem(at: (settings.endMin % 60) / 5)
        for p in [startH, startM, endH, endM] { v.addSubview(p) }

        // Aralık: saat + dakika
        v.addSubview(text(T("Hareket aralığı", "Interval"), 14, .semibold, C_WHITE, NSRect(x: L, y: H - 162, width: 150, height: 20)))
        hours.addItems(withTitles: (0...6).map { "\($0) " + T("saat", "h") })
        mins.addItems(withTitles: stride(from: 0, through: 55, by: 5).map { "\($0) " + T("dk", "min") })
        hours.frame = NSRect(x: X, y: H - 166, width: 110, height: 26)
        mins.frame = NSRect(x: X + 118, y: H - 166, width: 110, height: 26)
        let iv = settings.intervalMin
        hours.selectItem(at: min(6, iv / 60))
        mins.selectItem(at: (iv % 60) / 5)
        v.addSubview(hours); v.addSubview(mins)
        schedule.font = .systemFont(ofSize: 12)
        schedule.textColor = C_MUTED
        schedule.lineBreakMode = .byTruncatingTail
        schedule.frame = NSRect(x: L, y: H - 194, width: W - 2 * L, height: 18)
        v.addSubview(schedule)

        // Süre
        v.addSubview(text(T("Hareket süresi", "Session length"), 14, .semibold, C_WHITE, NSRect(x: L, y: H - 240, width: 150, height: 20)))
        dur.addItems(withTitles: (1...60).map { "\($0) " + T("dk", "min") })
        dur.frame = NSRect(x: X, y: H - 244, width: 110, height: 26)
        dur.selectItem(at: min(60, settings.sessionMin) - 1)
        v.addSubview(dur)

        // Uyku uyarıları
        sleepBox.frame = NSRect(x: L - 2, y: H - 296, width: 300, height: 22)
        sleepBox.font = .systemFont(ofSize: 14, weight: .semibold)
        sleepBox.state = settings.sleepNotices ? .on : .off
        v.addSubview(sleepBox)
        sleepNote = text("", 12, .regular, C_MUTED, NSRect(x: L + 20, y: H - 320, width: W - 2 * L - 20, height: 18))
        v.addSubview(sleepNote)

        // Hareket önerileri
        movesBox.frame = NSRect(x: L - 2, y: H - 372, width: 300, height: 22)
        movesBox.font = .systemFont(ofSize: 14, weight: .semibold)
        movesBox.state = settings.moves ? .on : .off
        v.addSubview(movesBox)
        v.addSubview(text(T("Dakikada bir yeni öneri; nerede olduğuna ve amacına göre seçilir.", "A new suggestion every minute, picked for where you are and your goal."), 12, .regular,
                          C_MUTED, NSRect(x: L + 20, y: H - 396, width: W - 2 * L - 20, height: 18)))

        // Nerede, ne amaçla
        placePop.addItems(withTitles: [T("Ofisteyim", "At the office"), T("Evdeyim", "At home")])
        placePop.selectItem(at: settings.place == "ev" ? 1 : 0)
        placePop.frame = NSRect(x: L + 16, y: H - 434, width: 150, height: 26)
        goalPop.addItems(withTitles: [T("Hareketsiz kalmayayım", "Just keep moving"), T("Spor yapayım", "Real exercise")])
        goalPop.selectItem(at: settings.goal == "hareket" ? 0 : 1)
        goalPop.frame = NSRect(x: L + 174, y: H - 434, width: 200, height: 26)
        v.addSubview(placePop); v.addSubview(goalPop)

        // Masadan kalktıysan
        awayBox.frame = NSRect(x: L - 2, y: H - 488, width: 360, height: 22)
        awayBox.font = .systemFont(ofSize: 14, weight: .semibold)
        awayBox.state = settings.skipIfAway ? .on : .off
        v.addSubview(awayBox)
        v.addSubview(text(T("Son aralıkta 10 dakikadan uzun bilgisayardan uzaktaysan o uyarı gelmez.", "No prompt if you were away for 10+ minutes during the last interval."), 12, .regular,
                          C_MUTED, NSRect(x: L + 20, y: H - 512, width: W - 2 * L - 20, height: 18)))

        // Müzik
        musicBox.frame = NSRect(x: L - 2, y: H - 564, width: 300, height: 22)
        musicBox.font = .systemFont(ofSize: 14, weight: .semibold)
        musicBox.state = settings.music ? .on : .off
        v.addSubview(musicBox)
        let n = musicFiles().count
        musicInfo.stringValue = n > 0 ? T("\(n) parça bulundu. Karışık sırayla çalar, süre bitince durur.", "\(n) tracks found. Plays shuffled, stops when time is up.")
                                      : T("Henüz parça yok. Klasöre mp3 ekle.", "No tracks yet. Add mp3 files to the folder.")
        musicInfo.font = .systemFont(ofSize: 12)
        musicInfo.textColor = C_MUTED
        musicInfo.frame = NSRect(x: L + 20, y: H - 588, width: W - 2 * L - 20, height: 18)
        v.addSubview(musicInfo)
        let open = NSButton(title: T("Müzik klasörünü aç", "Open music folder"), target: self, action: #selector(openMusic))
        open.bezelStyle = .rounded
        open.frame = NSRect(x: L + 14, y: H - 664, width: 180, height: 30)
        v.addSubview(open)
        v.addSubview(text(T("Ses", "Volume"), 13, .medium, C_WHITE, NSRect(x: L + 20, y: H - 622, width: 60, height: 18)))
        volume.frame = NSRect(x: L + 84, y: H - 626, width: 216, height: 24)
        volume.integerValue = settings.volume
        volume.target = self; volume.action = #selector(volumeChanged)
        v.addSubview(volume)
        volumeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        volumeLabel.textColor = C_MUTED
        volumeLabel.frame = NSRect(x: L + 308, y: H - 622, width: 50, height: 18)
        v.addSubview(volumeLabel)
        volumeChanged()

        // Dil
        v.addSubview(text(T("Dil", "Language"), 14, .semibold, C_WHITE, NSRect(x: L, y: H - 716, width: 150, height: 20)))
        lang.addItems(withTitles: [T("Sistem dili", "System language"), "Türkçe", "English"])
        lang.selectItem(at: ["auto", "tr", "en"].firstIndex(of: settings.language) ?? 0)
        lang.frame = NSRect(x: X, y: H - 720, width: 180, height: 26)
        v.addSubview(lang)

        warn.font = .systemFont(ofSize: 12, weight: .medium)
        warn.textColor = C_WARN
        warn.frame = NSRect(x: L, y: 70, width: W - 2 * L, height: 18)
        v.addSubview(warn)

        let cancel = NSButton(title: T("Vazgeç", "Cancel"), target: self, action: #selector(close))
        cancel.bezelStyle = .rounded
        cancel.keyEquivalent = "\u{1b}"
        cancel.frame = NSRect(x: W - L - 220, y: 24, width: 104, height: 32)
        saveBtn.target = self
        saveBtn.action = #selector(save)
        saveBtn.bezelStyle = .rounded
        saveBtn.keyEquivalent = "\r"
        saveBtn.frame = NSRect(x: W - L - 108, y: 24, width: 108, height: 32)
        v.addSubview(cancel); v.addSubview(saveBtn)

        for p in [hours, mins, dur, startH, startM, endH, endM] { p.target = self; p.action = #selector(validate) }
        validate()

        win.center()
        win.makeKeyAndOrderFront(nil)
        // Terminal/arka plandan açılınca da diğer pencerelerin önüne gelsin
        win.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    var interval: Int { hours.indexOfSelectedItem * 60 + mins.indexOfSelectedItem * 5 }
    var startTime: Int { startH.indexOfSelectedItem * 60 + startM.indexOfSelectedItem * 5 }
    var endTime: Int { endH.indexOfSelectedItem * 60 + endM.indexOfSelectedItem * 5 }

    static func clock(_ m: Int) -> String { String(format: "%02d:%02d", (m % 1440) / 60, m % 60) }
    /// Bitiş başlangıçtan önce (ya da aynı) seçildiyse ertesi gün sayılır: 09:00–01:00
    var endEff: Int { endTime <= startTime ? endTime + 1440 : endTime }
    var duration: Int { dur.indexOfSelectedItem + 1 }

    @objc func validate() {
        var msg = ""
        // Örnek düzen: ilk birkaç uyarı ve sonuncusu
        let next = endEff >= 1440 ? T(" (ertesi gün)", " (next day)") : ""
        if interval > 0 {
            let times = Array(stride(from: startTime, through: endEff, by: interval))
            let head = times.prefix(3).map(SettingsWindow.clock).joined(separator: ", ")
            let last = times.last!
            let tail = times.count > 3 ? " … \(SettingsWindow.clock(last))" + (last >= 1440 ? next : "") : ""
            schedule.stringValue = T("Uyarılar: \(head)\(tail)  (günde \(times.count) kez)", "Prompts: \(head)\(tail)  (\(times.count) a day)")
        } else {
            schedule.stringValue = ""
        }
        let prep = SettingsWindow.clock(endEff + 30), bed = SettingsWindow.clock(endEff + 60)
        sleepNote.stringValue = T("Uyku hazırlığı \(prep), uyku vakti \(bed) (bitişten 30 dk ve 1 saat sonra).",
                                  "Wind down at \(prep), bedtime at \(bed) (30 min and 1 hour after the end time).")
        if endEff - startTime > 23 * 60 {
            msg = T("Başlangıçla bitiş arasında en az 1 saat boşluk olmalı.", "Leave at least 1 hour between end and start.")
        } else if interval < Settings.minInterval {
            msg = T("Aralık en az \(Settings.minInterval) dakika olmalı.", "Interval must be at least \(Settings.minInterval) minutes.")
        } else if duration >= interval {
            msg = T("Hareket süresi aralıktan kısa olmalı.", "Session length must be shorter than the interval.")
        }
        warn.stringValue = msg
        saveBtn.isEnabled = msg.isEmpty
    }

    @objc func volumeChanged() { volumeLabel.stringValue = EN ? "\(volume.integerValue)%" : "%\(volume.integerValue)" }

    @objc func openMusic() {
        // Hazır parçaların durduğu klasör; buraya eklenenler de çalar ve güncellemede silinmez
        try? FileManager.default.createDirectory(at: APP_MUSIC_DIR, withIntermediateDirectories: true)
        NSWorkspace.shared.open(APP_MUSIC_DIR)
    }

    @objc func save() {
        validate()
        guard saveBtn.isEnabled else { return }
        var s = settings
        s.intervalMin = interval
        s.sessionMin = duration
        s.music = musicBox.state == .on
        s.startMin = startTime
        s.endMin = endTime
        s.sleepNotices = sleepBox.state == .on
        s.moves = movesBox.state == .on
        s.skipIfAway = awayBox.state == .on
        s.language = ["auto", "tr", "en"][max(0, lang.indexOfSelectedItem)]
        s.place = placePop.indexOfSelectedItem == 1 ? "ev" : "ofis"
        s.goal = goalPop.indexOfSelectedItem == 0 ? "hareket" : "spor"
        s.volume = volume.integerValue
        do {
            try s.save()
            applySettings(s)
            print("ayarlar kaydedildi: aralık \(s.intervalMin) dk, süre \(s.sessionMin) dk, müzik \(s.music ? "açık" : "kapalı")")
            close()
        } catch {
            warn.stringValue = T("Kaydedilemedi: ", "Could not save: ") + error.localizedDescription
        }
    }

    @objc func close() { win.close() }
    func windowWillClose(_ notification: Notification) { onClose() }
}

// MARK: - Haftalık rapor penceresi

final class BarChart: NSView {
    struct Day { let label: String; let sport: Int; let missed: Int; let isToday: Bool }
    var days: [Day] = []

    override func draw(_ dirtyRect: NSRect) {
        let top = max(10, days.map { $0.sport + $0.missed }.max() ?? 10)
        let slot = bounds.width / CGFloat(max(1, days.count))
        let barW = min(44, slot * 0.55)
        let base: CGFloat = 26, chartH = bounds.height - base - 24
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        func put(_ str: String, _ color: NSColor, _ cx: CGFloat, _ y: CGFloat, bold: Bool = false) {
            let a: [NSAttributedString.Key: Any] = [.font: bold ? NSFont.systemFont(ofSize: 11, weight: .bold) : font,
                                                    .foregroundColor: color]
            let sz = (str as NSString).size(withAttributes: a)
            (str as NSString).draw(at: NSPoint(x: cx - sz.width / 2, y: y), withAttributes: a)
        }
        for (i, d) in days.enumerated() {
            let cx = slot * (CGFloat(i) + 0.5)
            let hS = chartH * CGFloat(d.sport) / CGFloat(top)
            let hM = chartH * CGFloat(d.missed) / CGFloat(top)
            if d.sport > 0 {
                C_ACCENT.setFill()
                NSBezierPath(roundedRect: NSRect(x: cx - barW / 2, y: base, width: barW, height: hS), xRadius: 4, yRadius: 4).fill()
            }
            if d.missed > 0 {
                C_WARN.withAlphaComponent(0.55).setFill()
                NSBezierPath(roundedRect: NSRect(x: cx - barW / 2, y: base + hS + (d.sport > 0 ? 2 : 0), width: barW, height: hM),
                             xRadius: 4, yRadius: 4).fill()
            }
            if d.sport + d.missed == 0 {
                NSColor(white: 1, alpha: 0.08).setFill()
                NSBezierPath(roundedRect: NSRect(x: cx - barW / 2, y: base, width: barW, height: 3), xRadius: 1.5, yRadius: 1.5).fill()
            }
            if d.sport > 0 { put("\(d.sport)", C_WHITE, cx, base + hS + hM + 6) }
            else if d.missed > 0 { put("\(d.missed)", C_WARN, cx, base + hS + hM + 6) }
            put(d.label, d.isToday ? C_WHITE : C_MUTED, cx, 4, bold: d.isToday)
        }
    }
}

final class ReportWindow: NSObject, NSWindowDelegate {
    var win: NSWindow!
    let onClose: () -> Void
    init(onClose: @escaping () -> Void) { self.onClose = onClose }

    func show() {
        let W: CGFloat = 600, H: CGFloat = 420, L: CGFloat = 32
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                       styleMask: [.titled, .closable], backing: .buffered, defer: false)
        win.title = T("Spor Vakti · Haftalık rapor", "Spor Vakti · Weekly report")
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = C_BG1
        win.isReleasedWhenClosed = false
        win.delegate = self
        let v = win.contentView!

        let all = journal.all()
        let cal = Calendar.current
        let dayName = DateFormatter()
        dayName.locale = Locale(identifier: EN ? "en_US" : "tr_TR")
        dayName.dateFormat = "EEE"
        var days: [BarChart.Day] = []
        var total = DayStats([])
        for back in (0..<7).reversed() {
            let date = cal.date(byAdding: .day, value: -back, to: Date())!
            let key = Journal.dayFmt.string(from: date)
            let st = DayStats(all.filter { $0.day == key })
            total.sessions += st.sessions; total.sportMin += st.sportMin
            total.passes += st.passes; total.missedMin += st.missedMin
            days.append(.init(label: back == 0 ? T("Bugün", "Today") : dayName.string(from: date),
                              sport: st.sportMin, missed: st.missedMin, isToday: back == 0))
        }

        func t(_ str: String, _ size: CGFloat, _ w: NSFont.Weight, _ c: NSColor, _ f: NSRect) {
            let l = NSTextField(labelWithString: str)
            l.font = .systemFont(ofSize: size, weight: w); l.textColor = c; l.frame = f
            v.addSubview(l)
        }
        t(T("Son 7 gün", "Last 7 days"), 24, .bold, C_WHITE, NSRect(x: L, y: H - 62, width: 300, height: 32))
        let streak = journal.streak()
        t(streak > 0 ? T("\(streak) gündür her gün hareket ediyorsun.", "You've exercised every day for \(streak) days.") : T("Bugün bir seansla yeni bir seri başlat.", "Start a new streak with a session today."),
          13, .medium, streak > 0 ? C_ACCENT : C_MUTED, NSRect(x: L, y: H - 88, width: W - 2 * L, height: 18))

        // Toplamlar
        let cols: [(String, String, NSColor)] = [
            ("\(total.sessions)", T("seans", "sessions"), C_WHITE), ("\(total.sportMin) \(T("dk", "min"))", T("hareket", "exercise"), C_ACCENT),
            ("\(total.passes)", T("pas", "skipped"), C_WARN), ("\(total.missedMin) \(T("dk", "min"))", T("kaçırılan", "missed"), C_WARN)]
        let cw = (W - 2 * L) / CGFloat(cols.count)
        for (i, c) in cols.enumerated() {
            t(c.0, 22, .bold, c.2, NSRect(x: L + cw * CGFloat(i), y: H - 136, width: cw, height: 28))
            t(c.1, 12, .regular, C_MUTED, NSRect(x: L + cw * CGFloat(i), y: H - 154, width: cw, height: 16))
        }

        let chart = BarChart(frame: NSRect(x: L, y: 48, width: W - 2 * L, height: H - 220))
        chart.days = days
        v.addSubview(chart)
        let legend = NSTextField(labelWithAttributedString: {
            let m = NSMutableAttributedString()
            let f = NSFont.systemFont(ofSize: 11)
            m.append(NSAttributedString(string: "■ ", attributes: [.foregroundColor: C_ACCENT, .font: f]))
            m.append(NSAttributedString(string: T("hareket dakikası     ", "exercise minutes     "), attributes: [.foregroundColor: C_MUTED, .font: f]))
            m.append(NSAttributedString(string: "■ ", attributes: [.foregroundColor: C_WARN, .font: f]))
            m.append(NSAttributedString(string: T("kaçırılan dakika", "missed minutes"), attributes: [.foregroundColor: C_MUTED, .font: f]))
            return m
        }())
        legend.frame = NSRect(x: L, y: 18, width: W - 2 * L, height: 16)
        v.addSubview(legend)

        win.center()
        win.makeKeyAndOrderFront(nil)
        win.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) { onClose() }
}

// MARK: - Menü çubuğu:  spor-vakti menu

final class MenuBar: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var settingsWin: SettingsWindow?
    var reportWin: ReportWindow?
    let binary = (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])).resolvingSymlinksInPath()

    func start() {
        if let img = NSImage(systemSymbolName: "figure.run", accessibilityDescription: "Spor Vakti") {
            img.isTemplate = true
            item.button?.image = img
            item.button?.imagePosition = .imageLeading
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        refresh()
        let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(t, forMode: .common)
    }

    static let hm = Journal.fmt("HH:mm")

    /// Simgenin yanındaki yazı: sonraki uyarı saati ya da duraklatma
    func refresh() {
        settings = Settings.load()
        let p = pauseState()
        let title: String
        if p.paused { title = " ⏸" } else { title = " " + MenuBar.hm.string(from: nextPrompt()) }
        item.button?.title = title
    }

    func add(_ menu: NSMenu, _ title: String, _ action: Selector? = nil, enabled: Bool = true) {
        let mi = NSMenuItem(title: title, action: action, keyEquivalent: "")
        mi.target = self
        mi.isEnabled = enabled && action != nil
        menu.addItem(mi)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        menu.removeAllItems()
        let p = pauseState()
        if p.paused {
            add(menu, p.until.map { T("Duraklatıldı · \(MenuBar.hm.string(from: $0))'e kadar", "Paused until \(MenuBar.hm.string(from: $0))") } ?? T("Duraklatıldı", "Paused"))
        } else {
            let next = nextPrompt()
            let mins = Int(ceil(next.timeIntervalSinceNow / 60))
            let when = Calendar.current.isDateInToday(next) || mins < 6 * 60
                ? (mins <= 0 ? T("şimdi", "now") : mins < 60 ? T("\(mins) dk sonra", "in \(mins) min") : T("\(mins / 60) sa \(mins % 60) dk sonra", "in \(mins / 60) h \(mins % 60) min"))
                : T("yarın", "tomorrow")
            add(menu, T("Sonraki hareket: ", "Next break: ") + "\(MenuBar.hm.string(from: next)) · \(when)")
        }
        let t = DayStats(journal.today())
        add(menu, T("Bugün: \(t.sessions) seans · \(t.sportMin) dk hareket · \(t.passes) pas", "Today: \(t.sessions) sessions · \(t.sportMin) min exercise · \(t.passes) skipped"))
        let streak = journal.streak()
        if streak >= 1 { add(menu, T("Seri: \(streak) gündür her gün hareket", "Streak: \(streak) days in a row")) }
        menu.addItem(.separator())
        add(menu, T("Şimdi hareket et", "Move now"), #selector(startNow))
        if p.paused {
            add(menu, T("Devam et", "Resume"), #selector(doResume))
        } else {
            add(menu, T("1 saat duraklat", "Pause for 1 hour"), #selector(pauseHour))
            add(menu, T("Bugünlük duraklat", "Pause for today"), #selector(pauseToday))
        }
        menu.addItem(.separator())
        add(menu, T("Ayarlar…", "Settings…"), #selector(openSettings))
        add(menu, T("Haftalık rapor…", "Weekly report…"), #selector(openReport))
        menu.addItem(.separator())
        add(menu, T("Menü çubuğundan kaldır", "Remove from menu bar"), #selector(quitMenu))
    }

    /// Spor/uyku ekranı şu an açık mı (bu menü ve ayar pencereleri hariç)
    func promptOpen() -> Bool {
        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-axo", "args="]
        let pipe = Pipe(); ps.standardOutput = pipe
        try? ps.run(); ps.waitUntilExit()
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return out.split(separator: "\n").contains { line in
            line.hasPrefix(binary.path) && !line.hasSuffix(" menu") && !line.hasSuffix(" ayarlar")
        }
    }

    @objc func startNow() {
        guard !promptOpen() else { return }
        let p = Process()
        p.executableURL = binary
        p.arguments = ["simdi"]
        try? p.run()
    }

    @objc func pauseHour() { pause(until: Date().addingTimeInterval(3600)); refresh() }
    @objc func pauseToday() {
        // Gece yarısını geçen düzende "bugün" uyku vaktine kadar sürer
        pause(until: sessionDayStart().addingTimeInterval(Double(max(settings.sleepMin, 1440) + 1) * 60))
        refresh()
    }
    @objc func doResume() { resume(); refresh() }

    @objc func openSettings() {
        if let w = settingsWin { w.win.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        settings = Settings.load()
        let w = SettingsWindow { [weak self] in
            DispatchQueue.main.async { self?.settingsWin = nil; self?.refresh() }
        }
        settingsWin = w
        w.show()
    }

    @objc func openReport() {
        if let w = reportWin { w.win.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let w = ReportWindow { [weak self] in DispatchQueue.main.async { self?.reportWin = nil } }
        reportWin = w
        w.show()
    }

    @objc func quitMenu() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
if isMenu {
    app.setActivationPolicy(.accessory)
    let bar = MenuBar()
    bar.start()
    app.run()
}
if isSettings {
    app.setActivationPolicy(.regular)
    let standalone = SettingsWindow { exit(0) }
    standalone.show()
    app.run()
}
app.setActivationPolicy(.accessory)
let controller = Controller()
controller.setup()
app.activate(ignoringOtherApps: true)
app.run()
