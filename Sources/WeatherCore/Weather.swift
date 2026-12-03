import Foundation

/// What the sky is doing, from the WMO code Open-Meteo returns.
public enum WeatherKind: String, Codable, Sendable, CaseIterable {
    case clear, mainlyClear, partlyCloudy, cloudy, fog, drizzle, rain, heavyRain, snow, thunder

    public init(wmo: Int) {
        switch wmo {
        case 0: self = .clear
        case 1: self = .mainlyClear
        case 2: self = .partlyCloudy
        case 3: self = .cloudy
        case 45, 48: self = .fog
        case 51...57: self = .drizzle
        case 65, 82: self = .heavyRain
        case 61...67, 80, 81: self = .rain
        case 71...77, 85, 86: self = .snow
        case 95...99: self = .thunder
        default: self = .cloudy
        }
    }

    public var title: String {
        switch self {
        case .clear: "Ясно"
        case .mainlyClear: "Преимущественно ясно"
        case .partlyCloudy: "Переменная облачность"
        case .cloudy: "Пасмурно"
        case .fog: "Туман"
        case .drizzle: "Морось"
        case .rain: "Дождь"
        case .heavyRain: "Ливень"
        case .snow: "Снег"
        case .thunder: "Гроза"
        }
    }

    /// Shorter name for when a warning tag sits next to it.
    public var shortTitle: String {
        switch self {
        case .mainlyClear: "Ясно"
        case .partlyCloudy: "Облачно"
        default: title
        }
    }

    /// SF Symbol (multicolor-capable) for day or night.
    public func symbol(isDay: Bool) -> String {
        switch self {
        case .clear: isDay ? "sun.max.fill" : "moon.stars.fill"
        case .mainlyClear: isDay ? "sun.max.fill" : "moon.fill"
        case .partlyCloudy: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case .cloudy: "cloud.fill"
        case .fog: "cloud.fog.fill"
        case .drizzle: "cloud.drizzle.fill"
        case .rain: isDay ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case .heavyRain: "cloud.heavyrain.fill"
        case .snow: "cloud.snow.fill"
        case .thunder: "cloud.bolt.rain.fill"
        }
    }
}

/// Air quality now, US AQI scale (Open-Meteo air-quality API).
public struct AirQuality: Codable, Equatable, Sendable {
    public var aqi: Int
    public var pm25: Double
    /// The IQAir page of the city the reading is for; nil when the air came from Open-Meteo.
    public var page: String?
    /// When IQAir's reading was taken (fetched); nil for Open-Meteo.
    public var time: Date?
    public init(aqi: Int, pm25: Double, page: String? = nil, time: Date? = nil) { self.aqi = aqi; self.pm25 = pm25; self.page = page; self.time = time }

    /// WHO 24-hour guideline for PM2.5, µg/m³ — "the norm".
    public static let normPM25: Double = 15

    /// PM2.5 as a share of the WHO norm: 23.5 → 157 (%).
    public var percentOfNorm: Int { Int((pm25 / Self.normPM25 * 100).rounded()) }

    public enum Level: Int, Sendable { case good, moderate, sensitive, unhealthy, veryUnhealthy, hazardous }

    public var level: Level {
        switch aqi {
        case ..<51: .good
        case ..<101: .moderate
        case ..<151: .sensitive
        case ..<201: .unhealthy
        case ..<301: .veryUnhealthy
        default: .hazardous
        }
    }

    /// Short Russian label for the badge.
    public var title: String {
        switch level {
        case .good: "чистый"
        case .moderate: "умеренный"
        case .sensitive: "вредно чувствительным"
        case .unhealthy: "вредный"
        case .veryUnhealthy: "очень вредный"
        case .hazardous: "опасный"
        }
    }

    /// One word for tight spaces (the widget's air ring).
    public var shortTitle: String {
        switch level {
        case .good: "чистый"
        case .moderate: "умеренный"
        case .sensitive: "повышен"
        case .unhealthy: "вредный"
        case .veryUnhealthy: "очень вредный"
        case .hazardous: "опасный"
        }
    }

    /// The usual AQI colours: green, yellow, orange, red, purple, maroon.
    public var tint: UInt32 {
        switch level {
        case .good: 0x4CC26A
        case .moderate: 0xF2C230
        case .sensitive: 0xFF8A2A
        case .unhealthy: 0xF0473A
        case .veryUnhealthy: 0x9B4DCA
        case .hazardous: 0x8C1C2B
        }
    }
}

/// Rain, snow… for the precipitation chance.
public enum PrecipKind: String, Codable, Sendable {
    case rain, drizzle, snow, sleet, thunder

    public var title: String {
        switch self {
        case .rain: "дождь"
        case .drizzle: "морось"
        case .snow: "снег"
        case .sleet: "мокрый снег"
        case .thunder: "гроза"
        }
    }

    public var symbol: String {
        switch self {
        case .rain: "umbrella.fill"
        case .drizzle: "cloud.drizzle.fill"
        case .snow: "snowflake"
        case .sleet: "cloud.sleet.fill"
        case .thunder: "cloud.bolt.fill"
        }
    }

    /// From the hour's weather if it already says rain/snow, else from the temperature
    /// (a 30 % chance on a cloudy +1° hour means sleet, not rain).
    public init(kind: WeatherKind, temp: Double) {
        switch kind {
        case .snow: self = .snow
        case .thunder: self = .thunder
        case .drizzle: self = temp <= 0.5 ? .snow : .drizzle
        case .rain, .heavyRain: self = temp <= 0 ? .snow : temp <= 2 ? .sleet : .rain
        default: self = temp <= 0 ? .snow : temp <= 2 ? .sleet : .rain
        }
    }
}

/// A warning shown after the weather name — only when there is one.
public enum WeatherWarning: String, CaseIterable, Sendable {
    case thunder, ice, downpour, snowfall, wind, heat, frost, fog

    public var title: String {
        switch self {
        case .thunder: "гроза"
        case .ice: "гололёд"
        case .downpour: "ливень"
        case .snowfall: "снегопад"
        case .wind: "сильный ветер"
        case .heat: "жара"
        case .frost: "мороз"
        case .fog: "туман"
        }
    }

    /// In order of danger; the first that applies is shown.
    static func find(in r: WeatherReport) -> WeatherWarning? {
        let next12 = r.hours.prefix(12), next3 = r.hours.prefix(3)
        let freezingCodes: Set<Int> = [56, 57, 66, 67]
        if r.now.kind == .thunder || next12.contains(where: { $0.kind == .thunder }) { return .thunder }
        // Ice: freezing rain/drizzle, or liquid rain/sleet expected at about 0° and below — not snow.
        let liquidNearZero = next12.contains { h in
            let likely = (h.precip ?? 0) >= 50 || [.rain, .heavyRain, .drizzle].contains(h.kind)
            return likely && h.temp <= 1 && [.rain, .drizzle, .sleet].contains(PrecipKind(kind: h.kind, temp: h.temp))
        }
        if next12.contains(where: { freezingCodes.contains($0.wmo ?? -1) }) || liquidNearZero { return .ice }
        if next12.contains(where: { $0.kind == .heavyRain }) || (r.precipSum ?? 0) >= 20 { return .downpour }
        if (r.snowSum ?? 0) >= 5 { return .snowfall }
        if (r.gustMax ?? 0) >= 54 { return .wind }
        if r.max >= 38 { return .heat }
        if r.min <= -15 { return .frost }
        if r.now.kind == .fog || next3.contains(where: { $0.kind == .fog }) { return .fog }
        return nil
    }
}

public struct WeatherReport: Codable, Equatable, Sendable {
    public struct Now: Codable, Equatable, Sendable {
        public var temp: Double, feels: Double, kind: WeatherKind, isDay: Bool, wind: Double, humidity: Int
        public init(temp: Double, feels: Double, kind: WeatherKind, isDay: Bool, wind: Double, humidity: Int) {
            self.temp = temp; self.feels = feels; self.kind = kind; self.isDay = isDay; self.wind = wind; self.humidity = humidity
        }
    }
    public struct Hour: Codable, Equatable, Sendable {
        public var time: Date, temp: Double, kind: WeatherKind, isDay: Bool
        /// Chance of precipitation in this hour, %; nil in forecasts saved before it was asked for.
        public var precip: Int?
        /// Raw WMO code (freezing rain/drizzle aren't kept apart in `kind`).
        public var wmo: Int?
        public init(time: Date, temp: Double, kind: WeatherKind, isDay: Bool, precip: Int? = nil, wmo: Int? = nil) {
            self.time = time; self.temp = temp; self.kind = kind; self.isDay = isDay; self.precip = precip; self.wmo = wmo
        }
    }
    public var place: String
    public var fetched: Date
    public var now: Now
    public var max: Double, min: Double
    public var sunrise: Date?, sunset: Date?
    public var hours: [Hour]
    /// The place's time zone (Open-Meteo `utc_offset_seconds`), for showing its local hours.
    public var utcOffset: Int
    /// nil when the air-quality request failed (the weather still shows).
    public var air: AirQuality?
    /// Today's strongest gust (km/h), rain/snow totals (mm / cm); nil in older saved forecasts.
    public var gustMax: Double?, precipSum: Double?, snowSum: Double?
    /// Where the forecast is for (for the links on the widget); nil in older saved forecasts.
    public var latitude: Double?, longitude: Double?

    /// The most important warning for the next 12 hours / today, worked out from the forecast
    /// (free weather sources have no official alerts). nil when there's nothing to warn about.
    public var warning: WeatherWarning? { WeatherWarning.find(in: self) }

    /// The warning to put after the weather name: none when it only repeats it ("Гроза ⚠️ гроза").
    public var warningToShow: WeatherWarning? {
        guard let w = warning else { return nil }
        if (w == .thunder && now.kind == .thunder) || (w == .fog && now.kind == .fog) { return nil }
        return w
    }

    /// Highest chance of precipitation in the next three hours, and what it would be.
    public var precipitation: (chance: Int, kind: PrecipKind)? {
        let next = hours.prefix(3).filter { $0.precip != nil }
        guard let top = next.max(by: { ($0.precip ?? 0) < ($1.precip ?? 0) }), let chance = top.precip else { return nil }
        return (chance, PrecipKind(kind: top.kind, temp: top.temp))
    }

    public init(place: String, fetched: Date, now: Now, max: Double, min: Double, sunrise: Date?, sunset: Date?,
                hours: [Hour], utcOffset: Int, air: AirQuality? = nil) {
        self.place = place; self.fetched = fetched; self.now = now; self.max = max; self.min = min
        self.sunrise = sunrise; self.sunset = sunset; self.hours = hours; self.utcOffset = utcOffset; self.air = air
    }
}

public struct Place: Codable, Equatable, Sendable {
    public var name: String, latitude: Double, longitude: Double
    public init(name: String, latitude: Double, longitude: Double) { self.name = name; self.latitude = latitude; self.longitude = longitude }
}

/// Open-Meteo: free, no key. Forecast + city search.
public enum OpenMeteo {
    public static func forecastURL(_ p: Place) -> URL {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(format: "%.4f", p.latitude)),
            .init(name: "longitude", value: String(format: "%.4f", p.longitude)),
            .init(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,relative_humidity_2m"),
            .init(name: "hourly", value: "temperature_2m,weather_code,is_day,precipitation_probability"),
            .init(name: "daily", value: "temperature_2m_max,temperature_2m_min,sunrise,sunset,wind_gusts_10m_max,precipitation_sum,snowfall_sum"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "2"),
        ]
        return c.url!
    }

    public static func airURL(_ p: Place) -> URL {
        var c = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        c.queryItems = [
            .init(name: "latitude", value: String(format: "%.4f", p.latitude)),
            .init(name: "longitude", value: String(format: "%.4f", p.longitude)),
            .init(name: "current", value: "us_aqi,pm2_5"),
        ]
        return c.url!
    }

    public static func parseAir(_ data: Data) -> AirQuality? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cur = o["current"] as? [String: Any],
              let aqi = (cur["us_aqi"] as? NSNumber)?.intValue else { return nil }
        return AirQuality(aqi: aqi, pm25: (cur["pm2_5"] as? NSNumber)?.doubleValue ?? 0)
    }

    public static func searchURL(_ name: String) -> URL {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: name), .init(name: "count", value: "1"), .init(name: "language", value: "ru")]
        return c.url!
    }

    /// `hours`: the next `count` whole hours after `now` (the current hour first).
    public static func parseForecast(_ data: Data, place: String, now: Date = Date(), count: Int = 12) throws -> WeatherReport {
        guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cur = o["current"] as? [String: Any],
              let daily = o["daily"] as? [String: Any],
              let hourly = o["hourly"] as? [String: Any] else { throw WeatherError.badData }
        let offset = o["utc_offset_seconds"] as? Int ?? 0
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: offset)
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        func d(_ a: Any?) -> Double { (a as? NSNumber)?.doubleValue ?? 0 }
        func first(_ k: String) -> Any? { (daily[k] as? [Any])?.first }

        let times = (hourly["time"] as? [String] ?? []).compactMap { f.date(from: $0) }
        let temps = hourly["temperature_2m"] as? [Any] ?? []
        let codes = hourly["weather_code"] as? [Any] ?? []
        let days = hourly["is_day"] as? [Any] ?? []
        let chances = hourly["precipitation_probability"] as? [Any] ?? []
        let hourStart = now.addingTimeInterval(-3600)
        var hours: [WeatherReport.Hour] = []
        for (i, t) in times.enumerated() where t > hourStart && i < temps.count && i < codes.count && hours.count < count {
            hours.append(.init(time: t, temp: d(temps[i]), kind: WeatherKind(wmo: Int(d(codes[i]))),
                               isDay: i < days.count ? d(days[i]) == 1 : true,
                               precip: i < chances.count ? (chances[i] as? NSNumber)?.intValue : nil, wmo: Int(d(codes[i]))))
        }
        func optFirst(_ k: String) -> Double? { ((daily[k] as? [Any])?.first as? NSNumber)?.doubleValue }
        var report = WeatherReport(
            place: place, fetched: now,
            now: .init(temp: d(cur["temperature_2m"]), feels: d(cur["apparent_temperature"]),
                       kind: WeatherKind(wmo: Int(d(cur["weather_code"]))), isDay: d(cur["is_day"]) == 1,
                       wind: d(cur["wind_speed_10m"]), humidity: Int(d(cur["relative_humidity_2m"]))),
            max: d(first("temperature_2m_max")), min: d(first("temperature_2m_min")),
            sunrise: (first("sunrise") as? String).flatMap(f.date), sunset: (first("sunset") as? String).flatMap(f.date),
            hours: hours, utcOffset: offset)
        report.gustMax = optFirst("wind_gusts_10m_max")
        report.precipSum = optFirst("precipitation_sum")
        report.snowSum = optFirst("snowfall_sum")
        return report
    }

    public static func parsePlace(_ data: Data) -> Place? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let r = (o["results"] as? [[String: Any]])?.first,
              let name = r["name"] as? String,
              let lat = (r["latitude"] as? NSNumber)?.doubleValue,
              let lon = (r["longitude"] as? NSNumber)?.doubleValue else { return nil }
        return Place(name: name, latitude: lat, longitude: lon)
    }

    /// A fresh session per call: in the widget a kept-alive connection was reused after it went stale,
    /// the headers came, the body never did, and the request timed out ("нет сети").
    static func freshSession() -> URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 8
        c.timeoutIntervalForResource = 15
        c.waitsForConnectivity = false
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }

    /// GET with one retry on a new connection.
    public static func get(_ url: URL) async throws -> Data {
        var last: Error = WeatherError.unreachable
        for _ in 0..<2 {
            let s = freshSession()
            defer { s.finishTasksAndInvalidate() }
            do {
                let (data, resp) = try await s.data(from: url)
                let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if !(200..<300).contains(status) { throw WeatherError.http(status) }
                return data
            } catch {
                last = error
            }
        }
        throw last
    }

    public static func search(_ name: String) async throws -> Place? {
        parsePlace(try await get(searchURL(name)))
    }

    /// Weather and air quality at the same time; air is optional.
    /// With an IQAir key the air comes from IQAir; Open-Meteo's is the fallback when IQAir doesn't answer.
    public static func forecast(_ p: Place, iqairKey: String? = IQAir.key) async throws -> WeatherReport {
        async let weather = get(forecastURL(p))
        async let air = try? get(airURL(p))
        async let iq: AirQuality? = { if let k = iqairKey { return await IQAir.fetch(p, key: k) } else { return nil } }()
        var r = try parseForecast(try await weather, place: p.name)
        let fromIQAir = await iq, fromOpenMeteo = (await air).flatMap(parseAir)
        r.air = fromIQAir ?? fromOpenMeteo
        r.latitude = p.latitude; r.longitude = p.longitude
        return r
    }
}

/// "+4°" / "−2°" / "0°".
public func tempText(_ t: Double) -> String {
    let r = Int(t.rounded())
    return r > 0 ? "+\(r)°" : r < 0 ? "−\(-r)°" : "0°"
}

/// The month page of the calendar widget: Monday-first weeks, `nil` for the blanks.
public struct MonthGrid: Equatable, Sendable {
    public let year: Int, month: Int
    public let weeks: [[Int?]]
    public let today: Int?       // day number when this is the current month

    public static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "ru_RU")
        return c
    }

    /// The month `offset` months away from `now`'s month.
    public init(offset: Int = 0, now: Date = Date(), calendar cal: Calendar = MonthGrid.calendar) {
        let start = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        let first = cal.date(byAdding: .month, value: offset, to: start)!
        year = cal.component(.year, from: first)
        month = cal.component(.month, from: first)
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) + 5) % 7          // Monday = 0
        var cells: [Int?] = Array(repeating: nil, count: lead) + (1...days).map { Optional($0) }
        while cells.count % 7 != 0 { cells.append(nil) }
        weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
        today = offset == 0 ? cal.component(.day, from: now) : nil
    }

    /// "Декабрь 2026".
    public var title: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "LLLL yyyy"
        let d = MonthGrid.calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        return f.string(from: d).capitalized(with: Locale(identifier: "ru_RU"))
    }

    public static let weekdays = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    /// "Декабрь" — the month name alone (the year has its own arrows).
    public var monthName: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "LLLL"
        let d = MonthGrid.calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        return f.string(from: d).capitalized(with: Locale(identifier: "ru_RU"))
    }

    /// Each month's own colour (month name and today's circle): icy January … pine-green December.
    public static let tints: [UInt32] = [
        0x4FA3E3,   // январь — ледяной голубой
        0x8E7CE6,   // февраль — фиолетовый
        0x3FBF7F,   // март — весенний зелёный
        0xF27BAA,   // апрель — сакура
        0x7BC043,   // май — салатовый
        0x1EB5C9,   // июнь — морская бирюза
        0xF5B400,   // июль — солнечный жёлтый
        0xF08A24,   // август — оранжевый
        0xC9A227,   // сентябрь — золотой
        0xE0552D,   // октябрь — клён
        0x8A9BB0,   // ноябрь — серо-голубой
        0x2E9E73,   // декабрь — хвойный зелёный
    ]
    public static func tint(_ month: Int) -> UInt32 { tints[(max(1, min(12, month)) - 1)] }
}

/// Where the Mac is, as Widgix last saw it; the weather widget uses it when no city is set.
public enum CurrentPlace {
    static let key = "place.current"
    public static func read(_ d: UserDefaults? = UserDefaults(suiteName: AppGroup.id)) -> Place? {
        d?.data(forKey: key).flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }
    public static func write(_ p: Place, _ d: UserDefaults? = UserDefaults(suiteName: AppGroup.id)) {
        if let data = try? JSONEncoder().encode(p) { d?.set(data, forKey: key) }
    }
}

/// Time of day for the weather scene, from the place's real sunrise and sunset.
public enum DayPhase: String, Codable, Sendable, CaseIterable {
    case night, dawn, day, dusk

    /// Dawn and dusk last this long on each side of sunrise / sunset.
    public static let twilight: TimeInterval = 40 * 60

    /// No weather yet (or no sun times): a guess from the clock — dawn 6–8, day 8–17, dusk 17–19.
    public static func guess(_ now: Date, calendar: Calendar = .current) -> DayPhase {
        let h = calendar.component(.hour, from: now)
        switch h {
        case 6..<8: return .dawn
        case 8..<17: return .day
        case 17..<19: return .dusk
        default: return .night
        }
    }

    /// Without sunrise/sunset, falls back to Open-Meteo's is_day.
    public static func at(_ now: Date, sunrise: Date?, sunset: Date?, isDay: Bool) -> DayPhase {
        guard let rise = sunrise, let set = sunset else { return isDay ? .day : .night }
        if abs(now.timeIntervalSince(rise)) <= twilight { return .dawn }
        if abs(now.timeIntervalSince(set)) <= twilight { return .dusk }
        return now > rise && now < set ? .day : .night
    }
}

/// Sites opened by a tap on the weather widget: the weather, the air, the Moon, sunrise / sunset.
/// Without the place's coordinates (an old saved forecast) the sites find the place themselves.
public enum WeatherLinks {
    private static func c(_ v: Double) -> String { String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), v) }

    /// Яндекс Погода for the place.
    public static func weather(_ r: WeatherReport) -> URL {
        guard let la = r.latitude, let lo = r.longitude else { return URL(string: "https://yandex.ru/pogoda/")! }
        return URL(string: "https://yandex.ru/pogoda/?lat=\(c(la))&lon=\(c(lo))")!
    }
    /// The site the air numbers came from: IQAir's page of the city, or (no key, the key expired,
    /// IQAir didn't answer) Open-Meteo's air-quality page for the place.
    public static func air(_ r: WeatherReport) -> URL {
        if let page = r.air?.page.flatMap(URL.init(string:)) { return page }
        guard let la = r.latitude, let lo = r.longitude else { return URL(string: "https://open-meteo.com/en/docs/air-quality-api")! }
        return URL(string: "https://open-meteo.com/en/docs/air-quality-api?latitude=\(c(la))&longitude=\(c(lo))&current=us_aqi,pm2_5&hourly=pm2_5,us_aqi&timezone=auto")!
    }
    /// Лунный календарь (the phase is worked out on the Mac, there is no source site).
    public static let moon = URL(string: "https://www.calend.ru/moon/")!
    /// Sunrise / sunset come from Open-Meteo: its page with the same request for the place.
    public static func sun(_ r: WeatherReport) -> URL {
        guard let la = r.latitude, let lo = r.longitude else { return URL(string: "https://open-meteo.com/en/docs")! }
        return URL(string: "https://open-meteo.com/en/docs?latitude=\(c(la))&longitude=\(c(lo))&daily=sunrise,sunset&timezone=auto")!
    }
}

/// IQAir (AirVisual API, free Community plan: 5 calls a minute, 500 a day). Needs the user's own key,
/// which the app saves in the shared container ("Ключ IQAir…" in the menu).
public enum IQAir {
    public static let keyName = "iqair.key"
    /// When the key was saved: forecasts fetched before it are fetched again (they hold Open-Meteo's air).
    public static let savedName = "iqair.saved"

    public static var key: String? {
        UserDefaults(suiteName: AppGroup.id)?.string(forKey: keyName).flatMap { $0.isEmpty ? nil : $0 }
    }
    public static var savedAt: Date? {
        (UserDefaults(suiteName: AppGroup.id)?.object(forKey: savedName) as? Double).map(Date.init(timeIntervalSince1970:))
    }

    public static func nearestURL(_ p: Place, key: String) -> URL {
        var c = URLComponents(string: "https://api.airvisual.com/v2/nearest_city")!
        c.queryItems = [.init(name: "lat", value: String(format: "%.4f", p.latitude)),
                        .init(name: "lon", value: String(format: "%.4f", p.longitude)),
                        .init(name: "key", value: key)]
        return c.url!
    }

    /// US AQI and the city page; PM2.5 from its concentration when the plan gives it, else worked back
    /// from the AQI (exact when PM2.5 is the main pollutant, an upper bound otherwise).
    public static func parse(_ data: Data) -> AirQuality? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], o["status"] as? String == "success",
              let d = o["data"] as? [String: Any], let pol = (d["current"] as? [String: Any])?["pollution"] as? [String: Any],
              let aqi = (pol["aqius"] as? NSNumber)?.intValue else { return nil }
        let conc = ((pol["p2"] as? [String: Any])?["conc"] as? NSNumber)?.doubleValue
        return AirQuality(aqi: aqi, pm25: conc ?? pm25(aqi: aqi),
                          page: page(country: d["country"] as? String, state: d["state"] as? String, city: d["city"] as? String), time: Date())
    }

    /// iqair.com/uzbekistan/toshkent-shahri/tashkent
    public static func page(country: String?, state: String?, city: String?) -> String? {
        guard let country, let state, let city else { return nil }
        return "https://www.iqair.com/" + [country, state, city].map(slug).joined(separator: "/")
    }
    static func slug(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }

    /// US AQI → PM2.5 µg/m³ (EPA breakpoints, 2024).
    public static func pm25(aqi: Int) -> Double {
        let bp: [(Double, Double, Double, Double)] = [(0, 50, 0, 9), (51, 100, 9.1, 35.4), (101, 150, 35.5, 55.4),
                                                      (151, 200, 55.5, 125.4), (201, 300, 125.5, 225.4), (301, 500, 225.5, 325.4)]
        let a = Double(max(aqi, 0))
        let (il, ih, cl, ch) = bp.first { a <= $0.1 } ?? bp.last!
        return ((cl + (min(a, ih) - il) * (ch - cl) / (ih - il)) * 10).rounded() / 10
    }

    /// What IQAir answered: the air, a problem with the key (expired, wrong, plan ended), or a passing one
    /// (call limit, no station, network).
    public enum Answer: Equatable { case air(AirQuality), keyProblem(String), unavailable(String) }
    static let keyMessages: Set = ["incorrect_api_key", "api_key_not_found", "api_key_expired", "permission_denied",
                                   "payment_required", "forbidden", "feature_not_available"]

    public static func answer(_ data: Data) -> Answer {
        if let a = parse(data) { return .air(a) }
        let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let m = (o?["data"] as? [String: Any])?["message"] as? String ?? "ответ не понятен"
        return keyMessages.contains(m) ? .keyProblem(m) : .unavailable(m)
    }

    /// The key stopped working (IQAir said so): the air comes from Open-Meteo straight away, and the menu says so.
    /// Cleared by IQAir's next good answer or a new key.
    public static let badName = "iqair.bad"
    public static var keyIsBad: Bool { UserDefaults(suiteName: AppGroup.id)?.bool(forKey: badName) ?? false }

    /// The air from IQAir, or nil (then the weather takes Open-Meteo's).
    public static func fetch(_ p: Place, key: String) async -> AirQuality? {
        let s = OpenMeteo.freshSession()
        defer { s.finishTasksAndInvalidate() }
        guard let (data, _) = try? await s.data(from: nearestURL(p, key: key)) else { return nil }
        let d = UserDefaults(suiteName: AppGroup.id)
        switch answer(data) {
        case .air(let a): d?.set(false, forKey: badName); return a
        case .keyProblem(let m): d?.set(true, forKey: badName); NSLog("Widgix: IQAir key problem: %@ — air from Open-Meteo", m); return nil
        case .unavailable(let m): NSLog("Widgix: IQAir unavailable: %@", m); return nil
        }
    }

    /// For the key window: nil when the key works, else why not.
    public static func check(key: String, at p: Place) async -> String? {
        do {
            let (data, _) = try await URLSession.shared.data(from: nearestURL(p, key: key))
            let m: String
            switch answer(data) {
            case .air: return nil
            case .keyProblem(let x), .unavailable(let x): m = x
            }
            switch m {
            case "incorrect_api_key", "api_key_not_found": return "Ключ не подошёл"
            case "call_limit_reached", "too_many_requests": return "Лимит запросов IQAir исчерпан, попробуйте позже"
            case "api_key_expired": return "Срок ключа истёк"
            default: return "IQAir: \(m)"
            }
        } catch {
            return "Нет связи с IQAir"
        }
    }
}
