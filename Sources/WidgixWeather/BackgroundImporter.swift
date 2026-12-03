import AppKit
import ImageIO
import UniformTypeIdentifiers
import WidgetKit
import WeatherCore

/// «Фоны календаря»: the user picks pictures; Widgix shrinks them (a widget may use only a few MB of
/// memory) and copies them into the shared folder the weather widget reads.
@MainActor
enum BackgroundImporter {
    /// Enough for the widget at 2× (its biggest calendar pane is ~350 pt); bigger only costs decoding time.
    static let maxPixels = 1000

    static func addPictures() {
        guard let folder = CalendarBackgrounds.folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "Фоны для календаря"
        panel.prompt = "Добавить"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK else { return }
        var added = 0
        for url in panel.urls {
            guard let data = shrunkJPEG(url) else { continue }
            let name = url.deletingPathExtension().lastPathComponent.prefix(40)
            let dest = folder.appendingPathComponent("\(name)-\(UUID().uuidString.prefix(6)).jpg")
            if (try? data.write(to: dest)) != nil { added += 1 }
        }
        WidgetCenter.shared.reloadTimelines(ofKind: LocationShare.weatherKind)
        let a = NSAlert()
        a.messageText = added > 0 ? "Добавлено фонов: \(added)" : "Не удалось добавить картинки"
        a.informativeText = added > 0 ? "Выберите фон в «Изменить виджет…» → «Фон календаря». «Случайный» меняется раз в день." : ""
        a.runModal()
    }

    /// Opens the folder in Finder: delete a file there to remove a background.
    static func reveal() {
        guard let folder = CalendarBackgrounds.folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    /// Longest side ≤ 1000 px, JPEG 85%, rotation applied.
    static func shrunkJPEG(_ url: URL) -> Data? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixels]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, img, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(dst) ? out as Data : nil
    }
}
