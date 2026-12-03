import Foundation

/// Big holidays celebrated around the world (plus Navruz, a UN international day and the main one
/// where the user lives). No "Groundhog Day"-style trivia. Moving dates come from macOS's own calendars.
public struct Holiday: Equatable, Sendable {
    public let name: String
    public let emoji: String
    /// SF Symbol drawn behind today's number on this holiday (instead of the red circle), and its colour.
    public let shape: String
    public let tint: UInt32
    public init(name: String, emoji: String, shape: String = "circle.fill", tint: UInt32 = 0xFF5F57) {
        self.name = name; self.emoji = emoji; self.shape = shape; self.tint = tint
    }
}

public enum Holidays {
    static let fixed: [(month: Int, day: Int, Holiday)] = [
        (1, 1, Holiday(name: "Новый год", emoji: "🎄", shape: "tree.fill", tint: 0x2FA35A)),
        (2, 14, Holiday(name: "День влюблённых", emoji: "❤️", shape: "heart.fill", tint: 0xFF3B5C)),
        (3, 8, Holiday(name: "Международный женский день", emoji: "🌷", shape: "camera.macro", tint: 0xF06CA8)),
        (3, 21, Holiday(name: "Навруз", emoji: "🌱", shape: "leaf.fill", tint: 0x3FBF5F)),
        (5, 1, Holiday(name: "День труда", emoji: "🛠️", shape: "gearshape.fill", tint: 0x5C8FD6)),
        (10, 31, Holiday(name: "Хэллоуин", emoji: "🎃", shape: "flame.fill", tint: 0xFF8A1F)),
        (12, 25, Holiday(name: "Рождество", emoji: "🎅", shape: "star.fill", tint: 0xF2B91D)),
        (12, 31, Holiday(name: "Канун Нового года", emoji: "🥂", shape: "star.fill", tint: 0xD9A520)),
    ]

    /// Moving holidays per year: finding them walks the whole year in other calendars (~2 ms),
    /// and the widget asks every minute — so each year is worked out once.
    nonisolated(unsafe) private static var movingCache: [Int: [(Date, Holiday)]] = [:]
    private static let lock = NSLock()

    static func cachedMoving(_ year: Int) -> [(Date, Holiday)] {
        lock.lock(); defer { lock.unlock() }
        if let m = movingCache[year] { return m }
        let m = moving(year: year)
        movingCache[year] = m
        return m
    }

    /// Day of month → holiday, for one month of the Gregorian calendar.
    public static func inMonth(year: Int, month: Int) -> [Int: Holiday] {
        var out: [Int: Holiday] = [:]
        for f in fixed where f.month == month { out[f.day] = f.2 }
        for (date, h) in cachedMoving(year) {
            let c = gregorian.dateComponents([.month, .day], from: date)
            if c.month == month, let d = c.day, out[d] == nil { out[d] = h }
        }
        return out
    }

    static var gregorian: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    static func moving(year: Int) -> [(Date, Holiday)] {
        var r: [(Date, Holiday)] = []
        if let e = easter(year) { r.append((e, Holiday(name: "Пасха", emoji: "🐣", shape: "oval.portrait.fill", tint: 0xE8B34A))) }
        if let cny = firstDay(of: .chinese, month: 1, day: 1, inGregorianYear: year) { r.append((cny, Holiday(name: "Китайский Новый год", emoji: "🏮", shape: "seal.fill", tint: 0xE23B2E))) }
        for d in islamic(month: 10, day: 1, year) { r.append((d, Holiday(name: "Ураза-байрам", emoji: "🌙", shape: "moon.fill", tint: 0x22A6A0))) }
        for d in islamic(month: 12, day: 10, year) { r.append((d, Holiday(name: "Курбан-байрам", emoji: "🌙", shape: "moon.fill", tint: 0x22A6A0))) }
        return r
    }

    /// Western Easter (anonymous Gregorian computus).
    public static func easter(_ y: Int) -> Date? {
        let a = y % 19, b = y / 100, c = y % 100, d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30, i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31, day = ((h + l - 7 * m + 114) % 31) + 1
        return gregorian.date(from: DateComponents(year: y, month: month, day: day))
    }

    /// First occurrence of (month, day) of another calendar within a Gregorian year.
    static func firstDay(of id: Calendar.Identifier, month: Int, day: Int, inGregorianYear y: Int) -> Date? {
        dates(of: id, month: month, day: day, inGregorianYear: y).first
    }

    /// Islamic dates fall twice in some Gregorian years (the Hijri year is 11 days shorter).
    static func islamic(month: Int, day: Int, _ y: Int) -> [Date] {
        dates(of: .islamicUmmAlQura, month: month, day: day, inGregorianYear: y)
    }

    static func dates(of id: Calendar.Identifier, month: Int, day: Int, inGregorianYear y: Int) -> [Date] {
        var other = Calendar(identifier: id); other.timeZone = TimeZone(identifier: "UTC")!
        guard let start = gregorian.date(from: DateComponents(year: y, month: 1, day: 1)),
              let end = gregorian.date(from: DateComponents(year: y + 1, month: 1, day: 1)) else { return [] }
        var out: [Date] = []
        var d = start
        while d < end {
            let c = other.dateComponents([.month, .day], from: d)
            if c.month == month && c.day == day { out.append(d) }
            d = gregorian.date(byAdding: .day, value: 1, to: d)!
        }
        return out
    }
}
