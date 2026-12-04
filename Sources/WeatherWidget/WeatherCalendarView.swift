import SwiftUI
import ImageIO
import WidgetKit
import WeatherCore

/// Extra large (4×2): weather left, month right. Large (2×2): weather on top, month below.
/// Weather sits on a sky that follows the weather and the time of day; the month is Monday-first,
/// today in a red circle, ◀ ▶ to page.
struct WeatherCalendarView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: WeatherEntry
    /// The preview tool turns buttons into plain views (ImageRenderer can't draw them).
    var interactive = true

    var body: some View {
        GeometryReader { g in
            let compact = g.size.width < 500
            let calendar = CalendarPane(key: entry.config.key, now: entry.date, interactive: interactive,
                                        backgroundOption: entry.config.background, compact: compact,
                                        phase: entry.report == nil ? DayPhase.guess(entry.date) : entry.phase)
            if compact {
                VStack(alignment: .leading, spacing: 0) {
                    let ink = renderingMode == .fullColor ? Ink.forScene(entry) : .light
                    WeatherHeader(entry: entry, ink: ink)
                        .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 10)
                        .background { SceneBackdrop(entry: entry, ink: ink).clipped() }   // the low sun's glow stays in the header
                    Rectangle().fill(Theme.hairline).frame(height: 0.8).padding(.horizontal, 12)
                    calendar.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
                }
            } else {
                HStack(spacing: 0) {
                    WeatherPane(entry: entry)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()            // the sun's glow stays on the weather side
                    calendar.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .environment(\.weatherLinks, interactive)
    }
}

// MARK: - weather

extension EnvironmentValues {
    /// Taps open sites (off in the preview tool: ImageRenderer can't draw links).
    @Entry var weatherLinks = true
}

/// A tap opens `url` in the browser: the weather, the air, the Moon, sunrise / sunset (see WeatherLinks).
struct WebLink<Label: View>: View {
    @Environment(\.weatherLinks) private var on
    let url: URL
    @ViewBuilder let label: () -> Label
    init(_ url: URL, @ViewBuilder label: @escaping () -> Label) { self.url = url; self.label = label }
    var body: some View {
        if on { Link(destination: url) { label().contentShape(Rectangle()) } } else { label() }
    }
}

/// Air quality like the macOS battery widget: a ring filled by PM2.5 against the WHO norm
/// (full ring = twice the norm), the percent inside, the level and the norm beside it.
struct AirBadge: View {
    let air: AirQuality
    var ink: Ink = .light
    var body: some View {
        let colour = Color(hex: air.tint)
        HStack(spacing: 7) {
            VStack(alignment: .trailing, spacing: 1) {
                Text("ВОЗДУХ").font(.system(size: 8.5, weight: .semibold)).tracking(0.5).foregroundStyle(ink.secondary)
                Text(air.shortTitle).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(colour)
                Text("норма \(Int(AirQuality.normPM25)) · AQI \(air.aqi)").font(.system(size: 8.5)).foregroundStyle(ink.secondary)
            }
            .lineLimit(1)
            ZStack {
                Circle().stroke(ink.onLight ? Color.black.opacity(0.14) : Color.white.opacity(0.22), lineWidth: 4)
                Circle().trim(from: 0, to: min(Double(air.percentOfNorm) / 200, 1))
                    .stroke(colour, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(air.percentOfNorm)%").font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink.primary).minimumScaleFactor(0.7)
            }
            .frame(width: 38, height: 38)
        }
        .inked(ink)
    }
}

/// ↻ for the weather: fetches weather, air and background again; a full turn per press.
struct WeatherRefreshButton: View {
    let key: String
    var ink: Ink = .light
    var body: some View {
        Button(intent: WeatherRefreshIntent(key: key)) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(ink.primary)
                .rotationEffect(.degrees(Double(PageStore.defaults?.integer(forKey: "weather.spin." + key) ?? 0) * 360))
                .animation(.easeInOut(duration: 0.7), value: PageStore.defaults?.integer(forKey: "weather.spin." + key) ?? 0)
                .frame(width: 22, height: 22)
                .background(Circle().fill(ink.button))
        }
        .buttonStyle(.plain)
    }
}

/// ⚠️ гололёд — after the weather name, only when the forecast says so.
struct WarningTag: View {
    let warning: WeatherWarning
    var size: CGFloat = 11
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: size - 1))
            Text(warning.title).font(.system(size: size, weight: .semibold))
        }
        // Dark text on a solid amber capsule: readable on any sky, light or dark.
        .foregroundStyle(Color.black.opacity(0.82))
        .lineLimit(1)
        .padding(.horizontal, 7).padding(.vertical, 2.5)
        .background(Capsule().fill(Color(hex: 0xFFB020)))
        .fixedSize()
    }
}

/// ☀︎↑ 07:29   ☀︎↓ 16:54   🌔 63% ↑ — sunrise and sunset in the place's time, and the Moon (icons, no words).
struct SunMoonRow: View {
    let report: WeatherReport
    let date: Date
    var ink: Ink = .light
    var size: CGFloat = 11

    var body: some View {
        let moon = MoonPhase(date)
        HStack(spacing: 10) {
            // Sunrise and sunset open their source (Open-Meteo), the Moon a lunar calendar.
            if report.sunrise != nil || report.sunset != nil {
                WebLink(WeatherLinks.sun(report)) {
                    HStack(spacing: 10) {
                        if let rise = report.sunrise { item("sunrise.fill", Self.time(rise, report.utcOffset)) }
                        if let set = report.sunset { item("sunset.fill", Self.time(set, report.utcOffset)) }
                    }
                }
            }
            // The Moon without words: its phase icon, how lit it is, and ↑ growing / ↓ shrinking.
            WebLink(WeatherLinks.moon) {
                HStack(spacing: 3) {
                    Image(systemName: moon.kind.symbol).font(.system(size: size))
                    Text("\(moon.percent)%")
                    Image(systemName: moon.waxing ? "arrow.up" : "arrow.down").font(.system(size: size - 2, weight: .bold))
                }
            }
            .accessibilityLabel("Луна \(moon.kind.title), \(moon.percent)%")
        }
        .font(.system(size: size, weight: .medium))
        .foregroundStyle(ink.secondary)
        .lineLimit(1)
    }

    private func item(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: size - 0.5)).symbolRenderingMode(.hierarchical)
            Text(text)
        }
    }

    nonisolated(unsafe) private static var formatters: [Int: DateFormatter] = [:]
    static func time(_ d: Date, _ offset: Int) -> String {
        let f = formatters[offset] ?? {
            let f = DateFormatter(); f.locale = Locale(identifier: "ru_RU"); f.timeZone = TimeZone(secondsFromGMT: offset); f.dateFormat = "HH:mm"
            formatters[offset] = f; return f
        }()
        return f.string(from: d)
    }
}

/// The moving weather scene, darkened on the left where the text is. Full colour only: in macOS's
/// one-tint mode a picture turns into a pale patch, so the plain glass stays.
struct SceneBackdrop: View {
    let entry: WeatherEntry
    var ink: Ink = .light
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if renderingMode == .fullColor {
            // Dark ink gets a pale veil behind the text, light ink a dark one.
            let veil: Color = ink.onLight ? .white : .black
            WeatherScene(kind: entry.report?.now.kind ?? .cloudy, phase: entry.phase, frame: entry.frame)
                .overlay(LinearGradient(colors: [veil.opacity(ink.onLight ? 0.45 : 0.38), veil.opacity(0.08), .clear],
                                        startPoint: .leading, endPoint: .trailing))
                // and a soft one bottom-right, under the air ring, so clouds and snow don't swallow its text
                .overlay(alignment: .bottomTrailing) {
                    RadialGradient(colors: [veil.opacity(0.4), .clear], center: .bottomTrailing, startRadius: 10, endRadius: 170)
                }
        }
    }
}

/// Large widget: the weather as a header —
/// small caps place, big temperature, two quiet lines, the picture where its buttons are.
struct WeatherHeader: View {
    let entry: WeatherEntry
    var ink: Ink = .light
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if let r = entry.report {
          VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top) {
              WebLink(WeatherLinks.weather(r)) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if entry.config.cityName.isEmpty { Image(systemName: "location.fill").font(.system(size: 8.5, weight: .bold)) }
                        Text(r.place.uppercased()).tracking(0.6)
                    }
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(ink.primary.opacity(0.85)).lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tempText(r.now.temp)).font(.system(size: 34, weight: .regular, design: .rounded)).foregroundStyle(ink.primary)
                        Text(r.warningToShow == nil ? r.now.kind.title : r.now.kind.shortTitle).font(.system(size: 13)).foregroundStyle(ink.secondary).lineLimit(1)
                        if let w = r.warningToShow { WarningTag(warning: w, size: 11) }
                    }
                    Text("↑\(tempText(r.max))  ↓\(tempText(r.min))  · ощущается \(tempText(r.now.feels))")
                        .font(.system(size: 11)).foregroundStyle(ink.secondary).lineLimit(1)
                    Text(details(r)).font(.system(size: 11)).foregroundStyle(ink.secondary).lineLimit(1)
                }
                .inked(ink, renderingMode == .fullColor)
              }
                Spacer(minLength: 4)
                // ↻ in the top-right corner.
                WeatherRefreshButton(key: entry.config.key, ink: ink)
            }
            .fixedSize(horizontal: false, vertical: true)     // the header keeps the text's height
            SunMoonRow(report: r, date: entry.date, ink: ink, size: 10.5)
                .inked(ink, renderingMode == .fullColor)
          }
          // Air quality in the bottom-right corner, level with the sunrise / Moon row (its right side is free).
          .overlay(alignment: .bottomTrailing) {
              if let air = r.air { WebLink(WeatherLinks.air(r)) { AirBadge(air: air, ink: ink) } }
          }
        } else {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ПОГОДА").font(.system(size: 11, weight: .semibold)).tracking(0.6).foregroundStyle(Theme.text2)
                    Text(problemText).font(.system(size: 12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "location.slash").font(.system(size: 26, weight: .light)).foregroundStyle(Theme.text3)
            }
        }
    }

    /// "8 км/ч · 70% · закат 16:54".
    private func details(_ r: WeatherReport) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.timeZone = TimeZone(secondsFromGMT: r.utcOffset)
        f.dateFormat = "HH:mm"
        var parts = ["💨 \(Int(r.now.wind.rounded())) км/ч", "💧 \(r.now.humidity)%"]
        // Chance of rain / snow in the next 3 hours, right after humidity: icon says which, no words.
        if let p = r.precipitation { parts.append("\(Self.emoji(p.kind)) \(p.chance)%") }

        // With the air ring beside it there is no room for sunrise/sunset.
        if r.air == nil, let rise = r.sunrise, entry.date < rise { parts.append("восход \(f.string(from: rise))") }
        else if r.air == nil, let set = r.sunset, entry.date < set { parts.append("закат \(f.string(from: set))") }
        if entry.problem == .offline { parts = ["нет сети — погода на \(WidgetText.time.string(from: r.fetched))"] }
        return parts.joined(separator: " · ")
    }

    static func emoji(_ k: PrecipKind) -> String {
        switch k {
        case .rain: "☔"
        case .drizzle: "🌦"
        case .snow: "❄️"
        case .sleet: "🌨"
        case .thunder: "⛈"
        }
    }

    private var problemText: String {
        switch entry.problem ?? .noPlace {
        case .noPlace: "Разрешите геопозицию в меню Widgix Weather или укажите город в «Изменить виджет…»"
        case .cityNotFound(let c): "Город «\(c)» не найден"
        case .offline: "Нет сети"
        }
    }
}

struct WeatherPane: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: WeatherEntry
    private var ink: Ink { renderingMode == .fullColor ? Ink.forScene(entry) : .light }
    /// Large widget: a short band on top — smaller type, five hours, no wind/humidity line.
    var compact = false

    var body: some View {
        ZStack {
            SceneBackdrop(entry: entry, ink: ink)
            if let r = entry.report { if compact { compactContent(r) } else { content(r) } } else { problem }
        }
    }

    private func content(_ r: WeatherReport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                  WebLink(WeatherLinks.weather(r)) {
                   VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if entry.config.cityName.isEmpty {
                            Image(systemName: "location.fill").font(.system(size: 10, weight: .semibold))
                        }
                        Text(r.place).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                    }
                    Text(tempText(r.now.temp))
                        .font(.system(size: 58, weight: .light, design: .rounded))
                        .padding(.top, -2)
                    HStack(spacing: 6) {
                        Text(r.warningToShow == nil ? r.now.kind.title : r.now.kind.shortTitle).font(.system(size: 14, weight: .medium)).lineLimit(1)
                        if let w = r.warningToShow { WarningTag(warning: w, size: 12) }
                    }
                    Text("↑\(tempText(r.max))  ↓\(tempText(r.min))  · ощущается \(tempText(r.now.feels))")
                        .font(.system(size: 11.5)).foregroundStyle(ink.secondary).lineLimit(1)
                   }
                  }
                    SunMoonRow(report: r, date: entry.date, ink: ink, size: 11).padding(.top, 3)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 8) {
                    WeatherRefreshButton(key: entry.config.key, ink: ink)
                    if renderingMode != .fullColor { WeatherArt(kind: r.now.kind, isDay: r.now.isDay, size: 54) }
                }
            }
            Spacer(minLength: 6)
            // Air ring on the right, then wind · humidity · rain · sunset across the whole width.
            if let air = r.air { HStack { Spacer(); WebLink(WeatherLinks.air(r)) { AirBadge(air: air, ink: ink) } }.padding(.bottom, 6) }
            details(r).padding(.bottom, 10)
            WebLink(WeatherLinks.weather(r)) { hours(r) }
            if let p = entry.problem { problemNote(p).padding(.top, 4) }
        }
        .foregroundStyle(ink.primary)
        .inked(ink)
        .padding(.horizontal, 18).padding(.vertical, 16)
    }

    private func compactContent(_ r: WeatherReport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        if entry.config.cityName.isEmpty {
                            Image(systemName: "location.fill").font(.system(size: 8.5, weight: .semibold))
                        }
                        Text(r.place).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    }
                    Text(tempText(r.now.temp)).font(.system(size: 36, weight: .light, design: .rounded))
                    Text("\(r.now.kind.title) · ↑\(tempText(r.max)) ↓\(tempText(r.min))")
                        .font(.system(size: 10.5, weight: .medium)).lineLimit(1)
                }
                Spacer(minLength: 4)
                WeatherArt(kind: r.now.kind, isDay: r.now.isDay, size: 46)
            }
            Spacer(minLength: 4)
            hours(r, count: 5, compact: true)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 10)
    }

    /// Ветер 8 км/ч · Влажность 70% · Закат 16:54
    private func details(_ r: WeatherReport) -> some View {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.timeZone = TimeZone(secondsFromGMT: r.utcOffset)
        f.dateFormat = "HH:mm"
        // Before sunrise show sunrise, after it the sunset.
        let sun: (String, String, Date)? = {
            if let rise = r.sunrise, entry.date < rise { return ("sunrise.fill", "Восход", rise) }
            if let set = r.sunset, entry.date < set { return ("sunset.fill", "Закат", set) }
            return nil
        }()
        return HStack(spacing: 14) {
            WebLink(WeatherLinks.weather(r)) {
                HStack(spacing: 14) {
                    stat("wind", "\(Int(r.now.wind.rounded())) км/ч")
                    stat("humidity.fill", "\(r.now.humidity)%")
                    if let p = r.precipitation {
                        stat(p.kind.symbol, "\(p.chance)%").accessibilityLabel("\(p.kind.title) \(p.chance)%")
                    }
                }
            }
            if let sun { WebLink(WeatherLinks.sun(r)) { stat(sun.0, f.string(from: sun.2)) } }   // the icon says sunrise or sunset
            Spacer(minLength: 0)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(ink.secondary)
    }

    private func stat(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10.5)).opacity(0.85)
            Text(text).lineLimit(1)
        }
    }

    /// Next six hours: 17 · icon · +9°
    private func hours(_ r: WeatherReport, count: Int = 6, compact: Bool = false) -> some View {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.timeZone = TimeZone(secondsFromGMT: r.utcOffset)
        f.dateFormat = "HH"
        return HStack(spacing: 0) {
            ForEach(Array(r.hours.prefix(count).enumerated()), id: \.offset) { i, h in
                VStack(spacing: compact ? 2 : 5) {
                    Text(i == 0 ? "Сейчас" : f.string(from: h.time))
                        .font(.system(size: compact ? 9 : 10.5, weight: .medium)).foregroundStyle(ink.secondary)
                    Image(systemName: h.kind.symbol(isDay: h.isDay))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: compact ? 12.5 : 17))
                        .frame(height: compact ? 15 : 20)
                    Text(tempText(h.temp)).font(.system(size: compact ? 10.5 : 12, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, compact ? 5 : 8)
        .background(RoundedRectangle(cornerRadius: compact ? 11 : 14, style: .continuous).fill(ink.onLight ? Color.white.opacity(0.35) : Color.white.opacity(0.12)))
    }

    private var problem: some View {
        VStack(spacing: compact ? 6 : 10) {
            Image(systemName: "location.slash").font(.system(size: compact ? 20 : 30, weight: .light))
            Text(problemText(entry.problem ?? .noPlace))
                .font(.system(size: compact ? 11 : 12.5)).multilineTextAlignment(.center)
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(compact ? 12 : 24)
    }

    private func problemNote(_ p: WeatherEntry.Problem) -> some View {
        Text(problemText(p)).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
    }

    private func problemText(_ p: WeatherEntry.Problem) -> String {
        switch p {
        case .noPlace: "Разрешите Widgix Weather доступ к геопозиции\nили укажите город в «Изменить виджет…»"
        case .cityNotFound(let c): "Город «\(c)» не найден"
        case .offline: "Нет сети — показана последняя погода"
        }
    }
}

/// The sky behind the weather: blue by day, deep blue at night, grey in rain, pale in snow.
struct Sky: View {
    let kind: WeatherKind
    let isDay: Bool

    var body: some View {
        let (top, bottom) = colors
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
            .overlay(alignment: .topTrailing) {
                // A soft light where the sun or the moon is.
                if kind == .clear || kind == .mainlyClear || kind == .partlyCloudy {
                    RadialGradient(colors: [(isDay ? Color(hex: 0xFFE9A8) : Color(hex: 0xC9D6FF)).opacity(isDay ? 0.55 : 0.25), .clear],
                                   center: .center, startRadius: 4, endRadius: 140)
                        .frame(width: 280, height: 280).offset(x: 90, y: -90)
                }
            }
    }

    private var colors: (Color, Color) {
        switch (kind, isDay) {
        case (.clear, true), (.mainlyClear, true): (Color(hex: 0x2F7FE0), Color(hex: 0x86C3F7))
        case (.clear, false), (.mainlyClear, false): (Color(hex: 0x0A1633), Color(hex: 0x2A3A66))
        case (.partlyCloudy, true): (Color(hex: 0x4E86C6), Color(hex: 0xA9C8E6))
        case (.partlyCloudy, false): (Color(hex: 0x141E38), Color(hex: 0x3A4669))
        case (.cloudy, true), (.fog, true): (Color(hex: 0x6A7B8E), Color(hex: 0xA7B4C2))
        case (.cloudy, false), (.fog, false): (Color(hex: 0x262E3A), Color(hex: 0x48515F))
        case (.snow, true): (Color(hex: 0x7F9BBA), Color(hex: 0xD3E0EE))
        case (.snow, false): (Color(hex: 0x2B3A52), Color(hex: 0x56657D))
        case (.thunder, _): (Color(hex: 0x2E2A45), Color(hex: 0x5B5576))
        case (_, true): (Color(hex: 0x495A6C), Color(hex: 0x7F8FA0))       // rain, drizzle
        case (_, false): (Color(hex: 0x1B2330), Color(hex: 0x3A4452))
        }
    }
}

/// The big weather picture: multicolor SF Symbol with a soft glow.
struct WeatherArt: View {
    let kind: WeatherKind
    let isDay: Bool
    let size: CGFloat

    var body: some View {
        Image(systemName: kind.symbol(isDay: isDay))
            .symbolRenderingMode(.multicolor)
            .font(.system(size: size))
            .shadow(color: glow.opacity(0.55), radius: size * 0.22)
            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
    }

    private var glow: Color {
        switch kind {
        case .clear, .mainlyClear, .partlyCloudy: isDay ? Color(hex: 0xFFD45A) : Color(hex: 0xBFD0FF)
        case .thunder: Color(hex: 0xFFE066)
        case .snow: .white
        default: Color(hex: 0x9FB6CC)
        }
    }
}

// MARK: - calendar

struct CalendarPane: View {
    let key: String
    let now: Date
    let interactive: Bool
    /// «По месяцу» / «Случайный» / «Без фона» / «Фон N».
    var backgroundOption: String? = nil
    /// Large widget: the month in the lower half — smaller type and buttons.
    var compact = false
    /// Time of day for «По месяцу»: each month has a night, dawn, day and dusk picture.
    var phase: DayPhase = .day
    /// On the desktop macOS often draws widgets in one tint ("vibrant"): the red circle turns white
    /// and a white number on it vanishes. Then the number is cut out of the circle instead.
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let offset = MonthStore.offset(key)
        let g = MonthGrid(offset: offset, now: now)
        let holidays = Holidays.inMonth(year: g.year, month: g.month)
        let forward = MonthStore.direction(key) >= 0
        // «По месяцу» follows the month on screen: paging to July shows the sunflowers.
        let url = renderingMode == .fullColor
            ? CalendarBackgrounds.pick(backgroundOption, from: CalendarBackgrounds.list(), month: g.month, phase: phase, date: now, salt: key) : nil
        let picture = url.flatMap(PictureCache.image)
        // Light picture → dark digits with a light halo; dark picture → white digits with a shadow.
        let ink = picture == nil ? Ink.light : Ink.on(url.flatMap(PictureCache.brightness))
        VStack(spacing: 0) {
            // ‹ Декабрь ›   [Сегодня]   ‹ 2026 › — month arrows around the month, year arrows (±12) around the year.
            let titleFont = Font.system(size: compact ? 13 : 15, weight: .semibold)
            HStack(spacing: 3) {
                arrow(-1, ink)
                Text(g.monthName).font(titleFont).foregroundStyle(Color(hex: MonthGrid.tint(g.month))).lineLimit(1)
                    .contentTransition(.numericText(countsDown: !forward))
                arrow(1, ink)
                Spacer(minLength: 4)
                if offset != 0 { button(MonthIntent(key: key, delta: 0), ink) { Text("Сегодня").font(.system(size: 10.5, weight: .semibold)).padding(.horizontal, 8) } }
                Spacer(minLength: 4)
                arrow(-12, ink)
                Text(String(g.year)).font(titleFont).foregroundStyle(ink.primary).lineLimit(1)
                    .contentTransition(.numericText(countsDown: !forward))
                arrow(12, ink)
            }
            .padding(.bottom, compact ? 5 : 10)
            HStack(spacing: 0) {
                ForEach(Array(MonthGrid.weekdays.enumerated()), id: \.offset) { i, d in
                    Text(d).font(.system(size: compact ? 9 : 10.5, weight: .semibold))
                        .foregroundStyle(i >= 5 ? ink.tertiary : ink.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, compact ? 2 : 4)
            // A new month slides in like a turned calendar page; WidgetKit animates the swap.
            VStack(spacing: compact ? 0 : 2) {
                ForEach(Array(g.weeks.enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { i in
                            day(week[i], weekend: i >= 5, today: g.today, holiday: week[i].flatMap { holidays[$0] }, ink: ink)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .id(g.year * 100 + g.month)
            .transition(.asymmetric(insertion: .push(from: forward ? .trailing : .leading),
                                    removal: .push(from: forward ? .trailing : .leading)))
            .animation(.smooth(duration: 0.25), value: g.year * 100 + g.month)
        }
        .padding(.horizontal, compact ? 14 : 16).padding(.top, compact ? 10 : 16).padding(.bottom, compact ? 12 : 16)
        .inked(ink, picture != nil)
        .background { backdrop(picture, ink) }
    }

    /// The user's picture, darkened so the numbers stay readable. Full colour only: in macOS's one-tint
    /// desktop mode a picture turns into a bright blank patch and swallows the numbers.
    /// Any picture — drawn or the user's own, any size or shape — is centred and scaled to cover the
    /// whole pane (cropping the edges, never stretching it out of proportion).
    @ViewBuilder private func backdrop(_ picture: NSImage?, _ ink: Ink) -> some View {
        if renderingMode == .fullColor, let picture {
            // A veil that goes with the ink: pale under dark digits, dark under white ones.
            let veil: Color = ink.onLight ? .white : .black
            let (edge, mid) = ink.onLight ? (0.45, 0.3) : (0.62, 0.45)
            Color.clear
                .overlay { Image(nsImage: picture).resizable().scaledToFill() }   // centred by the overlay
                .clipped()
                .overlay(LinearGradient(colors: [veil.opacity(edge), veil.opacity(mid), veil.opacity(edge)],
                                        startPoint: .top, endPoint: .bottom))
        }
    }

    @ViewBuilder private func day(_ n: Int?, weekend: Bool, today: Int?, holiday: Holiday?, ink: Ink) -> some View {
        let isToday = n != nil && n == today
        let side: CGFloat = compact ? 24 : 28
        let label = Text(n.map(String.init) ?? "")
            .font(.system(size: compact ? 12.5 : 13.5, weight: isToday ? .bold : .medium, design: .rounded))
        Group {
            if isToday, let holiday {
                holidayToday(label, holiday, side: side)
            } else if isToday && renderingMode != .fullColor {
                // One-tint mode: a solid circle with the number as a hole, readable whatever the tint.
                ZStack {
                    Circle().fill(Theme.text)
                    label.foregroundStyle(.black).blendMode(.destinationOut)
                }
                .compositingGroup()
            } else {
                label.foregroundStyle(isToday ? (Self.isLight(todayTint) ? Color(hex: 0x2A2200) : .white) : weekend ? ink.tertiary : ink.primary)
                    .background { if isToday { Circle().fill(Color(hex: todayTint)).frame(width: side, height: side) } }
            }
        }
        .frame(width: side, height: side)
        // A world holiday: its small emoji in the corner of the date (today shows its shape instead).
        .overlay(alignment: .topTrailing) {
            if let holiday, !isToday {
                Text(holiday.emoji).font(.system(size: compact ? 9.5 : 11))
                    .offset(x: compact ? 7 : 8, y: compact ? -5 : -6)
                    .accessibilityLabel(holiday.name)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Today is a holiday: the number sits on the holiday's shape (heart, star, leaf…) instead of the
    /// red circle. One-tint mode: the number is cut out of the shape, as with the circle.
    private func holidayToday(_ label: some View, _ h: Holiday, side: CGFloat) -> some View {
        let colour = renderingMode == .fullColor
        let nudge: CGSize = switch h.shape {
        case "tree.fill": CGSize(width: 0, height: side * 0.12)          // the wide part is low
        case "camera.macro": CGSize(width: 0, height: -side * 0.14)      // on the bloom, not the stem
        case "heart.fill": CGSize(width: 0, height: -side * 0.04)
        case "moon.fill": CGSize(width: side * 0.1, height: 0)
        default: .zero
        }
        return ZStack {
            Image(systemName: h.shape).resizable().scaledToFit()
                .foregroundStyle(colour ? Color(hex: h.tint) : Theme.text)
                .frame(width: side * 1.3, height: side * 1.3)
            label.foregroundStyle(colour ? (Self.isLight(h.tint) ? Color(hex: 0x3A2A00) : .white) : .black)
                .shadow(color: colour && !Self.isLight(h.tint) ? .black.opacity(0.35) : .clear, radius: 1, y: 0.5)
                .blendMode(colour ? .normal : .destinationOut)
                .offset(nudge)
        }
        .compositingGroup()
    }

    /// Yellow star, pastel egg: white digits would get lost — dark ones instead.
    static func isLight(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.62
    }

    /// Today's circle takes this month's colour (yellow July gets dark digits).
    private var todayTint: UInt32 { MonthGrid.tint(MonthGrid.calendar.component(.month, from: now)) }

    /// ‹ / › : one month (±1) or one year (±12).
    private func arrow(_ delta: Int, _ ink: Ink) -> some View {
        button(MonthIntent(key: key, delta: delta), ink) {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: compact ? 9 : 10, weight: .bold)).frame(width: compact ? 20 : 24)
        }
    }

    @ViewBuilder private func button<L: View>(_ intent: MonthIntent, _ ink: Ink, @ViewBuilder _ label: () -> L) -> some View {
        let styled = label().foregroundStyle(ink.secondary).frame(height: compact ? 20 : 24)
            .background(Capsule().fill(ink.button))
        if interactive { Button(intent: intent) { styled }.buttonStyle(.plain) } else { styled }
    }
}

/// Decoded pictures kept between drawings (the widget redraws every minute; decoding a JPEG each time
/// is wasted work). Keyed by path + modification date, so a replaced file is read again.
enum PictureCache {
    nonisolated(unsafe) private static let cache: NSCache<NSString, NSImage> = { let c = NSCache<NSString, NSImage>(); c.countLimit = 4; return c }()

    static func image(_ url: URL) -> NSImage? {
        let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? 0
        let key = "\(url.path)#\(mod)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        // Shrunk to what the calendar pane needs at 2× (~700 px): every drawing embeds the picture,
        // and a full 1000-px one made each tap's drawing slower.
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                                                    kCGImageSourceThumbnailMaxPixelSize: 720] as CFDictionary)
        else { return nil }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache.setObject(img, forKey: key)
        return img
    }

    /// Brightness of a picture, measured once (16×16 thumbnail) and remembered.
    nonisolated(unsafe) private static var brightnessCache: [String: Double] = [:]
    private static let lock = NSLock()

    static func brightness(_ url: URL) -> Double? {
        let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? 0
        let key = "\(url.path)#\(mod)"
        lock.lock(); defer { lock.unlock() }
        if let b = brightnessCache[key] { return b }
        let b = Brightness.of(file: url)
        brightnessCache[key] = b
        return b
    }
}

/// Text colours for what's behind them: white with a dark shadow on dark backgrounds, near-black
/// with a light halo on light ones (snowy day, pale pictures) — the label never melts into the picture.
struct Ink: Equatable {
    let primary: Color, secondary: Color, tertiary: Color
    /// Shadow/halo around the letters, and the fill of small buttons.
    let halo: Color, button: Color
    let onLight: Bool

    static let light = Ink(primary: .white, secondary: .white.opacity(0.8), tertiary: .white.opacity(0.5),
                           halo: .black.opacity(0.55), button: .white.opacity(0.16), onLight: false)
    static let dark = Ink(primary: Color(hex: 0x14171D), secondary: Color(hex: 0x14171D).opacity(0.78),
                          tertiary: Color(hex: 0x14171D).opacity(0.5), halo: .white.opacity(0.8),
                          button: .black.opacity(0.1), onLight: true)

    /// Light background → dark ink, else light. Unknown → light (the card itself is dark glass).
    static func on(_ brightness: Double?) -> Ink { brightness.map(Brightness.isLight) == true ? .dark : .light }

    static func forScene(_ e: WeatherEntry) -> Ink {
        guard let r = e.report else { return .light }
        return on(WeatherScene.brightness(kind: r.now.kind, phase: e.phase))
    }
}

extension View {
    /// A soft halo in the ink's shadow colour, so letters stand out from a busy picture.
    func inked(_ ink: Ink, _ on: Bool = true) -> some View {
        shadow(color: on ? ink.halo : .clear, radius: ink.onLight ? 1.5 : 2, y: ink.onLight ? 0 : 1)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
