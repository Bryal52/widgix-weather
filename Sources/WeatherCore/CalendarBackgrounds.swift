import Foundation

/// The user's own pictures behind the calendar. Widgix copies them (downscaled) into the shared
/// container's `Backgrounds` folder; the widget picks one: none, a fixed one, or a random one per day.
public enum CalendarBackgrounds {
    public static let none = "Без фона"
    public static let random = "Случайный"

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

    /// What the widget setting offers: «Без фона», «Случайный», «Фон 1» … «Фон N».
    public static func options(count: Int) -> [String] {
        [none, random] + (0..<count).map { "Фон \($0 + 1)" }
    }

    /// The picture for a setting. «Без фона» is the default; random changes once a day among the
    /// user's pictures; `salt` lets two widgets differ. A choice whose pictures were deleted (or an old
    /// setting that no longer exists) draws no picture.
    public static func pick(_ option: String?, from pictures: [URL], date: Date = Date(), salt: String = "") -> URL? {
        let o = option ?? none
        if o == none { return nil }
        return ownPick(o, from: pictures, date: date, salt: salt)
    }

    private static func ownPick(_ o: String, from pictures: [URL], date: Date, salt: String) -> URL? {
        guard !pictures.isEmpty else { return nil }
        switch o {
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
