import AppIntents
import SwiftUI
import WidgetKit
import WeatherCore

// «Погода и календарь»: today's weather where you are (or in the city set in «Изменить виджет…»)
// and a month calendar that pages with ◀ ▶. The widget fetches the weather itself (Open-Meteo, no key):
// every placed widget can have its own city. Widgix only shares where the Mac is.

struct WeatherConfig: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Погода и календарь"
    static let description = IntentDescription("Погода на сегодня и календарь на месяц.")

    @Parameter(title: "Город (пусто — моё местоположение)", default: "") var city: String
    @Parameter(title: "Фон календаря", optionsProvider: BackgroundOptions()) var background: String?

    init() {}

    var cityName: String { city.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Month page and cached weather are kept per city.
    var key: String { cityName.isEmpty ? "here" : cityName.lowercased() }
}

/// «Случайный», «Без фона», «Фон 1»… — the pictures added through Widgix's menu.
struct BackgroundOptions: DynamicOptionsProvider {
    func results() async throws -> [String] { CalendarBackgrounds.options(count: CalendarBackgrounds.list().count) }
    func defaultResult() async -> String? { CalendarBackgrounds.byMonth }
}

/// ↻ in the weather: WidgetKit reloads the widget right after this runs, which fetches the weather,
/// the air and picks the background again. The counter only turns the icon.
struct WeatherRefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Обновить погоду"
    static let isDiscoverable = false
    @Parameter(title: "Ключ") var key: String
    init() {}
    init(key: String) { self.key = key }
    func perform() async throws -> some IntentResult {
        PageStore.defaults?.set(true, forKey: "weather.force." + key)    // the next load goes to the network
        let k = "weather.spin." + key
        PageStore.defaults?.set((PageStore.defaults?.integer(forKey: k) ?? 0) + 1, forKey: k)
        return .result()
    }
}

/// ◀ ▶ and «Сегодня» (delta 0) in the calendar.
struct MonthIntent: AppIntent {
    static let title: LocalizedStringResource = "Месяц"
    static let isDiscoverable = false
    @Parameter(title: "Ключ") var key: String
    @Parameter(title: "Шаг") var delta: Int

    init() {}
    init(key: String, delta: Int) { self.key = key; self.delta = delta }

    func perform() async throws -> some IntentResult {
        let old = MonthStore.offset(key)
        let new = delta == 0 ? 0 : old + delta
        MonthStore.set(key, new)
        // Which way the page turns: forward slides in from the right, back from the left.
        PageStore.defaults?.set(new >= old ? 1 : -1, forKey: "month.dir." + key)
        PageStore.defaults?.set(Date.now.timeIntervalSince1970, forKey: "perf.tap")
        return .result()
    }
}

enum MonthStore {
    static func offset(_ key: String) -> Int { PageStore.defaults?.integer(forKey: "month." + key) ?? 0 }
    static func set(_ key: String, _ v: Int) { PageStore.defaults?.set(v, forKey: "month." + key) }
    static func direction(_ key: String) -> Int { PageStore.defaults?.integer(forKey: "month.dir." + key) ?? 1 }
}

/// Last good forecast per city, shown when the network is down.
enum WeatherCache {
    static func read(_ key: String) -> WeatherReport? {
        PageStore.defaults?.data(forKey: "weather." + key).flatMap { try? JSONDecoder().decode(WeatherReport.self, from: $0) }
    }
    static func write(_ key: String, _ r: WeatherReport) {
        if let d = try? JSONEncoder().encode(r) { PageStore.defaults?.set(d, forKey: "weather." + key) }
    }
    static func place(_ city: String) -> Place? {
        PageStore.defaults?.data(forKey: "geo." + city.lowercased()).flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }
    static func setPlace(_ city: String, _ p: Place) {
        if let d = try? JSONEncoder().encode(p) { PageStore.defaults?.set(d, forKey: "geo." + city.lowercased()) }
    }
}

struct WeatherEntry: TimelineEntry {
    enum Problem: Equatable { case noPlace, cityNotFound(String), offline }
    let date: Date
    let report: WeatherReport?
    let problem: Problem?
    let config: WeatherConfig
    /// Which drawing of the moving scene (one a minute).
    var frame: Int = 0

    func at(_ d: Date, frame f: Int) -> WeatherEntry {
        var e = WeatherEntry(date: d, report: report, problem: problem, config: config); e.frame = f; return e
    }

    var phase: DayPhase {
        guard let r = report else { return .day }
        return DayPhase.at(date, sunrise: r.sunrise, sunset: r.sunset, isDay: r.now.isDay)
    }
}

struct WeatherProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WeatherEntry {
        WeatherEntry(date: .now, report: WeatherReport.sample(.partlyCloudy, day: true), problem: nil, config: WeatherConfig())
    }

    func snapshot(for configuration: WeatherConfig, in context: Context) async -> WeatherEntry {
        if context.isPreview { return placeholder(in: context) }
        return await load(configuration)
    }

    /// Weather every 30 min; one more drawing right after midnight so the calendar moves to the new day.
    func timeline(for configuration: WeatherConfig, in context: Context) async -> Timeline<WeatherEntry> {
        let started = Date.now
        let tap = PageStore.defaults?.double(forKey: "perf.tap") ?? 0
        let e = await load(configuration)
        let cal = MonthGrid.calendar
        let midnight = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: .now)!).addingTimeInterval(5)
        // No network: try again soon instead of showing old weather for half an hour.
        // The weather source itself updates every 15 min; more often would only waste energy.
        let wait: TimeInterval = e.problem == .offline ? 5 * 60 : 15 * 60
        let next = min(Date.now.addingTimeInterval(wait), midnight)
        // A short timeline: each drawing in it has to be rendered before the widget shows the first one,
        // so a tap waited for 15 drawings (~165 ms of rendering). Three drawings a minute apart keep the
        // scene moving; the reload after them reads the cache (no network) and adds the next three.
        // Right after a tap (◀ ▶, «Сегодня») only one drawing, so the new month shows at once;
        // the next reload a minute later (cache, no network) brings the moving frames back.
        let justTapped = tap > 0 && started.timeIntervalSince1970 - tap < 3
        let frames = justTapped ? 1 : 3
        let reload = min(next, Date.now.addingTimeInterval(Double(max(frames, 1)) * 60))
        let base = Int(Date.now.timeIntervalSince1970 / 60)          // the scene keeps moving across reloads
        let entries = (0..<frames).map { e.at(Date.now.addingTimeInterval(Double($0) * 60), frame: base + $0) }
        let since = tap > 0 ? String(format: "%.0f", (started.timeIntervalSince1970 - tap) * 1000) : "-"
        NSLog("Widgix perf: tap→timeline %@ ms, timeline %.0f ms", since, Date.now.timeIntervalSince(started) * 1000)
        return Timeline(entries: entries, policy: .after(reload))
    }

    /// Fresh enough to draw without the network: arrows and the minute redraws use this,
    /// so paging takes a few milliseconds instead of a 0.5–8 s round trip.
    static let cacheFor: TimeInterval = 14 * 60

    private func load(_ c: WeatherConfig) async -> WeatherEntry {
        let forced = PageStore.defaults?.bool(forKey: "weather.force." + c.key) ?? false
        PageStore.defaults?.removeObject(forKey: "weather.force." + c.key)
        if !forced, let cached = WeatherCache.read(c.key), Date.now.timeIntervalSince(cached.fetched) < Self.cacheFor,
           c.cityName.isEmpty ? cached.place == CurrentPlace.read()?.name : true,
           cached.fetched > IQAir.savedAt ?? .distantPast {         // a new IQAir key: fetch the air from IQAir now
            return WeatherEntry(date: .now, report: located(cached, c), problem: nil, config: c)
        }
        return await fetch(c)
    }

    /// A forecast saved before the tap links has no coordinates (the sites would guess the place by IP):
    /// take them from the place it is for.
    private func located(_ r: WeatherReport?, _ c: WeatherConfig) -> WeatherReport? {
        guard var r, r.latitude == nil,
              let p = c.cityName.isEmpty ? CurrentPlace.read() : WeatherCache.place(c.cityName) else { return r }
        r.latitude = p.latitude; r.longitude = p.longitude
        return r
    }

    private func fetch(_ c: WeatherConfig) async -> WeatherEntry {
        var place: Place?
        if c.cityName.isEmpty {
            place = CurrentPlace.read()
        } else if let cached = WeatherCache.place(c.cityName) {
            place = cached
        } else {
            do {
                guard let found = try await OpenMeteo.search(c.cityName) else {
                    return WeatherEntry(date: .now, report: nil, problem: .cityNotFound(c.cityName), config: c)
                }
                WeatherCache.setPlace(c.cityName, found)
                place = found
            } catch {
                return WeatherEntry(date: .now, report: located(WeatherCache.read(c.key), c), problem: .offline, config: c)
            }
        }
        guard let place else {
            return WeatherEntry(date: .now, report: nil, problem: .noPlace, config: c)
        }
        if var r = try? await OpenMeteo.forecast(place) {
            // IQAir didn't answer (its limit is 5 calls a minute): keep its last reading for up to an hour
            // rather than switch to Open-Meteo's numbers.
            // A key that stopped working (expired, wrong) switches to Open-Meteo at once.
            if r.air?.page == nil, IQAir.key != nil, !IQAir.keyIsBad, let a = WeatherCache.read(c.key)?.air, a.page != nil, let t = a.time,
               Date.now.timeIntervalSince(t) < 3600, t > IQAir.savedAt ?? .distantPast {
                r.air = a
            }
            WeatherCache.write(c.key, r)
            return WeatherEntry(date: .now, report: r, problem: nil, config: c)
        }
        return WeatherEntry(date: .now, report: located(WeatherCache.read(c.key), c), problem: .offline, config: c)
    }
}

struct WeatherCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "weather-calendar", intent: WeatherConfig.self, provider: WeatherProvider()) { entry in
            WeatherCalendarView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Погода и календарь")
        .description("Погода на сегодня там, где вы (или в выбранном городе), и календарь на месяц.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

extension WeatherReport {
    /// For the gallery and the preview tool.
    static func sample(_ kind: WeatherKind, day: Bool, place: String = "Ташкент", temp: Double = 9) -> WeatherReport {
        let now = Date.now
        let hourStart = MonthGrid.calendar.dateInterval(of: .hour, for: now)!.start
        let hours = (0..<6).map { i in
            WeatherReport.Hour(time: hourStart.addingTimeInterval(Double(i) * 3600), temp: temp + Double([0, 1, 1, 0, -1, -2][i]),
                               kind: i < 3 ? kind : (kind == .clear ? .mainlyClear : .partlyCloudy), isDay: day,
                               precip: [.rain, .heavyRain, .snow, .thunder, .drizzle].contains(kind) ? [70, 60, 40, 20, 10, 5][i] : [0, 5, 10, 10, 5, 0][i])
        }
        let hours12 = hours + (6..<12).map { i in WeatherReport.Hour(time: hourStart.addingTimeInterval(Double(i) * 3600), temp: temp - 3,
                                                                    kind: kind == .thunder ? .thunder : .cloudy, isDay: day, precip: 10) }
        var r = WeatherReport(place: place, fetched: now,
                             now: .init(temp: temp, feels: temp - 3, kind: kind, isDay: day, wind: 8, humidity: 70),
                             max: temp + 3, min: temp - 4,
                             sunrise: MonthGrid.calendar.startOfDay(for: now).addingTimeInterval(7.5 * 3600),
                             sunset: MonthGrid.calendar.startOfDay(for: now).addingTimeInterval(23.9 * 3600), hours: hours,
                             utcOffset: TimeZone.current.secondsFromGMT(), air: AirQuality(aqi: 111, pm25: 23.5))
        r.hours = hours12
        r.gustMax = 25; r.precipSum = kind == .heavyRain ? 25 : 2; r.snowSum = kind == .snow ? 6 : 0
        return r
    }
}
