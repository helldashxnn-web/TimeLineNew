import SwiftUI
import Combine
import PhotosUI
import Vision
import UIKit

@main struct TimeLineApp: App {
    var body: some Scene { WindowGroup { Home().preferredColorScheme(.dark) } }
}

struct Config: Codable, Equatable {
    var grid = "Видимая", zero = true, direction = "Назад", extra = 0
    var animate = true, delay = 3.0, speed = 12.0, trigger = "Касание", alert = false, haptics = true
    var format = "24 часа", leading = true, size = 100.0, position = 0.19, weight = 0.4, opacity = 0.95, glass = true, darkText = false
    var maskX = 0.12, maskY = 0.12, maskW = 0.76, maskH = 0.18
    var exact = false, targetHour = 12, targetMinute = 0, shortcuts = true
    // Optional fields allow 2.1 settings and profiles to migrate without losing data.
    var clockStyle: String? = nil, colorMode: String? = nil, colorHex: String? = nil
    var clockX: Double? = nil, stretch: Double? = nil, faint: Double? = nil, glassPower: Double? = nil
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
    private var folder: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    init() {
        if let d = UserDefaults.standard.data(forKey: "config"), let c = try? JSONDecoder().decode(Config.self, from: d) { config = c }
        if let d = UserDefaults.standard.data(forKey: "profiles"), let p = try? JSONDecoder().decode([Profile].self, from: d) { profiles = p }
        config.grid = config.gridMode; config.trigger = config.triggerMode
        photo = UIImage(contentsOfFile: folder.appendingPathComponent("screen.jpg").path)
        clean = UIImage(contentsOfFile: folder.appendingPathComponent("wallpaper.png").path)
        refreshColors()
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
        let font = UIFont.systemFont(ofSize: 100, weight: .regular).monospacedEquivalent
        let width = (text as NSString).size(withAttributes: [.font: font]).width
        config.size = min(240,max(34,r.width*440/max(1,width)*100))
        config.stretch = min(2.6,max(0.7,r.height*956/max(1,config.size*0.73)))
        config.leading = text.hasPrefix("0") || text.count >= 5
        config.colorMode = "Авто"; refreshColors()
        referenceMessage = "Размер и положение определены. Шрифт и материал уточните в редакторе."
        if let photo, let clean, let match=ClockMatcher.match(reference:photo,clean:clean,region:CGRect(x:config.maskX,y:config.maskY,width:config.maskW,height:config.maskH),text:text) {
            config.clockStyle=match.style; config.weight=match.weight
            referenceMessage = "Размер, положение и приблизительный стиль определены. Проверьте материал и точность в редакторе."
        }
        return true
    }
}
private extension UIFont {
    var monospacedEquivalent: UIFont { UIFont.monospacedDigitSystemFont(ofSize: pointSize, weight: .regular) }
}
