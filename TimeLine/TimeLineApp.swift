import SwiftUI
import Combine
import PhotosUI
import Vision
import UIKit
import Network

@main struct TimeLineApp: App {
    var body: some Scene { WindowGroup { Home().preferredColorScheme(.dark) } }
}

struct Config: Codable, Equatable {
    var grid = "Видимая", zero = true, direction = "Назад", extra = 0
    var animate = true, delay = 3.0, speed = 12.0, trigger = "Касание", alert = false, haptics = true
    var format = "24 часа", leading = true, size = 100.0, position = 0.19, weight = 0.4, opacity = 1.0, glass = true, darkText = false
    var maskX = 0.12, maskY = 0.12, maskW = 0.76, maskH = 0.18
    var exact = false, targetHour = 12, targetMinute = 0, shortcuts = true
    // Optional fields allow 2.1 settings and profiles to migrate without losing data.
    var clockRendererRevision: Int? = nil
    var clockStyle: String? = nil, colorMode: String? = nil, colorHex: String? = nil
    var clockX: Double? = nil, stretch: Double? = nil, faint: Double? = nil, glassPower: Double? = nil
    // Optional: old 2.3 configurations and profiles decode without resetting.
    var carrierText: String? = nil, silentIcon: Bool? = nil, signalBars: Int? = nil
    var carrier: String { carrierText ?? "beeline" }
    var showSilent: Bool { silentIcon ?? true }
    var bars: Int { min(4, max(0, signalBars ?? 4)) }
    var style: String { clockStyle ?? "Классика" }
    var mode: String { colorMode ?? "Авто" }
    var x: Double { clockX ?? 0.5 }
    var ratio: Double { stretch ?? 1 }
    var gridMode: String { grid == "Скрытая" ? "Полускрытая" : grid == "Выключена" ? "Невидимая" : grid }
    var triggerMode: String { ["Касание", "Касание с вибрацией", "Кнопки громкости"].contains(trigger) ? trigger : "Касание" }
}
struct Profile: Codable, Identifiable { var id = UUID(); var name: String; var config: Config }
@MainActor final class Store: ObservableObject {
    @Published var config = Config() { didSet { save() } }
    @Published var profiles: [Profile] = [] { didSet { save() } }
    @Published var photo: UIImage?
    @Published var clean: UIImage?
    @Published var topDark = true
    @Published var clockDark = true
    @Published var bottomDark = true
    @Published var referenceMessage = ""
    @Published private(set) var wifiActive = false
    private let networkMonitor = NWPathMonitor()
    private var folder: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    init() {
        if let d = UserDefaults.standard.data(forKey: "config"), let c = try? JSONDecoder().decode(Config.self, from: d) { config = c }
        if let d = UserDefaults.standard.data(forKey: "profiles"), let p = try? JSONDecoder().decode([Profile].self, from: d) { profiles = p }
        config.grid = config.gridMode; config.trigger = config.triggerMode
        if config.clockRendererRevision == nil {
            // Old "Прозрачность" slider was labeled backwards. Repair very dim legacy values once.
            if config.opacity <= 0.30 { config.opacity = 1 }
            config.clockRendererRevision = 1
        }
        profiles = profiles.map { profile in
            var p=profile
            if p.config.clockRendererRevision == nil {
                if p.config.opacity <= 0.30 { p.config.opacity = 1 }
                p.config.clockRendererRevision=1
            }
            return p
        }
        photo = UIImage(contentsOfFile: folder.appendingPathComponent("screen.jpg").path)
        clean = UIImage(contentsOfFile: folder.appendingPathComponent("wallpaper.png").path)
        refreshColors()
        UIDevice.current.isBatteryMonitoringEnabled = true
        networkMonitor.pathUpdateHandler = { [weak self] path in
            let wifi = path.status == .satisfied && path.usesInterfaceType(.wifi)
            DispatchQueue.main.async { self?.wifiActive = wifi }
        }
        networkMonitor.start(queue: DispatchQueue(label: "timeline.network"))
    }
    // OCR reads the chosen reference, not the current SIM or silent switch.
    func detectCarrier() -> Bool {
        guard let cg = photo?.cgImage else { return false }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.regionOfInterest = CGRect(x: 0.055, y: 0.942, width: 0.27, height: 0.042)
        do { try VNImageRequestHandler(cgImage: cg).perform([request]) } catch { return false }
        let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 24,
              text.rangeOfCharacter(from: .letters) != nil,
              text.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) == nil else { return false }
        config.carrierText = text
        return true
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(config), forKey: "config"); UserDefaults.standard.set(try? JSONEncoder().encode(profiles), forKey: "profiles") }
    func setPhoto(_ image: UIImage, clean isClean: Bool) {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let normalized = UIGraphicsImageRenderer(size: pixelSize, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: pixelSize)) }
        if isClean { clean = normalized; try? normalized.pngData()?.write(to: folder.appendingPathComponent("wallpaper.png")); refreshColors() }
        else { photo = normalized; try? normalized.jpegData(compressionQuality: 0.98)?.write(to: folder.appendingPathComponent("screen.jpg")) }
    }
    func refreshColors() {
        guard let clean else { topDark = true; clockDark = true; bottomDark = true; return }
        topDark = luma(clean, region: CGRect(x: 0, y: 0, width: 1, height: 0.09)) < 0.52
        clockDark = luma(clean, region: CGRect(x: 0.1, y: max(0, config.position-0.09), width: 0.8, height: 0.18)) < 0.52
        bottomDark = luma(clean, region: CGRect(x: 0, y: 0.86, width: 1, height: 0.14)) < 0.52
    }
    func luma(_ image: UIImage, region: CGRect) -> Double {
        guard let cg = image.cgImage else { return 0 }
        let bounds = CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
        let rect = CGRect(x: region.minX*bounds.width, y: region.minY*bounds.height, width: region.width*bounds.width, height: region.height*bounds.height).integral.intersection(bounds)
        guard !rect.isEmpty, let cut = cg.cropping(to: rect) else { return 0 }
        var pixels = [UInt8](repeating: 0, count: 4)
        pixels.withUnsafeMutableBytes { raw in
            if let ctx = CGContext(data: raw.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) { ctx.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
        }
        return (0.2126*Double(pixels[0])+0.7152*Double(pixels[1])+0.0722*Double(pixels[2]))/255
    }
    func detect() async -> Bool {
        guard let cg = photo?.cgImage else { return false }
        let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate
        do { try VNImageRequestHandler(cgImage: cg).perform([request]) } catch { return false }
        let candidates = (request.results ?? []).filter { o in
            o.boundingBox.midY > 0.35 && o.topCandidates(1).first?.string.range(of: #"\d{1,2}[:.]\d{2}"#, options: .regularExpression) != nil
        }
        guard let best = candidates.max(by: { $0.boundingBox.height < $1.boundingBox.height }) else { return false }
        let r = best.boundingBox
        config.maskX = max(0, r.minX-0.02); config.maskY = max(0, 1-r.maxY-0.02); config.maskW = min(1-config.maskX,r.width+0.04); config.maskH = min(1-config.maskY,r.height+0.04)
        config.position = 1-r.midY; config.clockX = r.midX
        let text = best.topCandidates(1).first?.string ?? "09:41"
        config.leading = text.hasPrefix("0") || text.count >= 5
        config.colorMode = "Авто"; refreshColors()
        referenceMessage = "Размер и положение определены по одному образцу. Теперь можно открыть редактор и при желании только слегка подправить стиль."
        if let photo, let clean, let match=ClockMatcher.match(reference:photo,clean:clean,region:CGRect(x:config.maskX,y:config.maskY,width:config.maskW,height:config.maskH),text:text) {
            config.clockStyle=match.style; config.weight=match.weight
            referenceMessage = "Размер, положение и максимально близкий стиль определены автоматически по одному образцу. Дополнительное сканирование цифр не требуется."
        } else {
            config.clockStyle = "Трафарет"
            config.weight = max(config.weight, 0.34)
            referenceMessage = "Часы найдены. Для наибольшего сходства автоматически включён трафаретный системный стиль; при желании подправьте его в редакторе."
        }
        // Fit using the very same visible glyph outlines as the final clock.
        let geo=clockGeometry(text,config)
        config.size = min(240,max(34,r.width*440/max(0.01,geo.size.width/geo.size.height*0.75)))
        config.stretch = min(2.6,max(0.7,r.height*956/max(1,config.size*0.75)))
        return true
    }
}
private extension UIFont {
    var monospacedEquivalent: UIFont { UIFont.monospacedDigitSystemFont(ofSize: pointSize, weight: .regular) }
}
