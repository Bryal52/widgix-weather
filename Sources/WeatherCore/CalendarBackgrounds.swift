import Foundation

/// The user's own pictures behind the calendar. Widgix copies them (downscaled) into the shared
/// container's `Backgrounds` folder; the widget picks one: none, a fixed one, or a random one per day.
public enum CalendarBackgrounds {
    public static let byMonth = "По месяцу"
    public static let none = "Без фона"
    public static let random = "Случайный"

    /// The drawn month pictures (12 months × night/dawn/day/dusk) shipped inside the widget.
    nonisolated(unsafe) public static var monthFolder: URL? = Bundle.main.resourceURL?.appendingPathComponent("MonthBackgrounds")

    /// The month's picture for the time of day (MM-night/dawn/day/dusk.jpg), the day one if that's missing.
    public static func monthPicture(_ month: Int, phase: DayPhase = .day) -> URL? {
        guard (1...12).contains(month), let folder = monthFolder else { return nil }
        for name in [String(format: "%02d-%@.jpg", month, phase.rawValue), String(format: "%02d-day.jpg", month)] {
            let f = folder.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: f.path) { return f }
        }
        return nil
    }

    /// Overridable for checks and previews.
    nonisolated(unsafe) public static var folder: URL? = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id)?
        .appendingPathComponent("Backgrounds", isDirectory: true)

    /// Pictures in the order they were added.
    public static func list() -> [URL] {
        guard let folder, let items = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.creationDateKey], options: [.skipsHiddenFiles]) else { return [] }
        return items.filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
            .sorted {
                let a = (try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                let b = (try? $1.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return a == b ? $0.lastPathComponent < $1.lastPathComponent : a < b
            }
    }

    /// What the widget setting offers: «По месяцу», «Случайный», «Без фона», «Фон 1» … «Фон N».
    public static func options(count: Int) -> [String] {
        [byMonth, random, none] + (0..<count).map { "Фон \($0 + 1)" }
    }

    /// The picture for a setting. «По месяцу» (the default) follows the month shown in the calendar;
    /// random changes once a day among the user's pictures; `salt` lets two widgets differ.
    /// Only «Без фона» means no picture: a random or numbered choice whose pictures were deleted
    /// falls back to the month's picture instead of leaving the calendar bare.
    public static func pick(_ option: String?, from pictures: [URL], month: Int = 0, phase: DayPhase = .day,
                             date: Date = Date(), salt: String = "") -> URL? {
        let o = option ?? byMonth
        if o == none { return nil }
        return ownPick(o, from: pictures, date: date, salt: salt) ?? monthPicture(month, phase: phase)
    }

    private static func ownPick(_ o: String, from pictures: [URL], date: Date, salt: String) -> URL? {
        guard !pictures.isEmpty else { return nil }
        switch o {
        case byMonth: return nil
        case random:
            let day = Int(date.timeIntervalSince1970 / 86_400)
            let s = salt.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
            return pictures[(day + s) % pictures.count]
        case let o:
            guard o.hasPrefix("Фон "), let n = Int(o.dropFirst(4)), n >= 1, n <= pictures.count else { return nil }
            return pictures[n - 1]
        }
    }
}
