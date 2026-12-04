import Foundation
import WeatherCore
import ImageIO
import CoreGraphics

// weather-check [MonthBackgrounds dir] : self-test of WeatherCore (no Xcode needed → no XCTest).

var failed = 0, passed = 0
func check(_ ok: Bool, _ name: String, line: Int = #line) {
    if ok { passed += 1 } else { failed += 1; print("FAIL \(name) (line \(line))") }
}

func selftest() {
    // Weather (Open-Meteo)
    check(WeatherKind(wmo: 0) == .clear && WeatherKind(wmo: 2) == .partlyCloudy && WeatherKind(wmo: 45) == .fog
          && WeatherKind(wmo: 63) == .rain && WeatherKind(wmo: 65) == .heavyRain && WeatherKind(wmo: 75) == .snow
          && WeatherKind(wmo: 96) == .thunder && WeatherKind(wmo: 1234) == .cloudy, "WMO codes → kinds")
    check(WeatherKind.clear.symbol(isDay: false) == "moon.stars.fill" && WeatherKind.rain.title == "Дождь", "night symbol, Russian title")
    check(tempText(4.4) == "+4°" && tempText(-2.6) == "−3°" && tempText(0.2) == "0°", "temperature text")
    let forecast = #"""
    {"utc_offset_seconds":18000,
     "current":{"temperature_2m":9.0,"apparent_temperature":6.6,"weather_code":3,"is_day":0,"wind_speed_10m":7.7,"relative_humidity_2m":76},
     "hourly":{"time":["2026-12-02T16:00","2026-12-02T17:00","2026-12-02T18:00","2026-12-02T19:00","2026-12-02T20:00","2026-12-02T21:00","2026-12-02T22:00","2026-12-02T23:00"],
               "temperature_2m":[10,9.5,9,8,7.4,7,6,5],"weather_code":[2,3,3,61,61,3,0,0],"is_day":[1,0,0,0,0,0,0,0],
               "precipitation_probability":[0,10,20,70,60,30,0,0]},
     "daily":{"temperature_2m_max":[10.8,6.6],"temperature_2m_min":[6.6,2.2],"sunrise":["2026-12-02T07:29","2026-12-03T07:30"],"sunset":["2026-12-02T16:54","2026-12-03T16:53"]}}
    """#
    let fNow = ISO8601DateFormatter().date(from: "2026-12-02T17:30:00+05:00")!
    let rep = try! OpenMeteo.parseForecast(Data(forecast.utf8), place: "Ташкент", now: fNow)
    check(rep.now.temp == 9 && rep.now.kind == .cloudy && !rep.now.isDay && rep.now.humidity == 76, "current weather")
    check(rep.max == 10.8 && rep.min == 6.6 && rep.utcOffset == 18000, "today's max/min, time zone")
    check(rep.hours.count == 7 && rep.hours.first?.time == ISO8601DateFormatter().date(from: "2026-12-02T17:00:00+05:00")
          && rep.hours[2].kind == .rain, "hours from the current one (up to 12; the fixture has 7), local time")
    check(rep.sunset == ISO8601DateFormatter().date(from: "2026-12-02T16:54:00+05:00"), "sunset in the place's time zone")
    check(rep.hours.map { $0.precip ?? -1 } == [10, 20, 70, 60, 30, 0, 0], "hourly precipitation chance")
    check(rep.precipitation?.chance == 70 && rep.precipitation?.kind == .rain, "next 3 hours: 70 % rain")
    check(PrecipKind(kind: .cloudy, temp: -1) == .snow && PrecipKind(kind: .cloudy, temp: 1.5) == .sleet && PrecipKind(kind: .rain, temp: 8) == .rain
          && PrecipKind(kind: .thunder, temp: 20) == .thunder && PrecipKind(kind: .snow, temp: 1) == .snow, "precipitation type from weather and temperature")
    var lr = rep
    check(WeatherLinks.weather(lr).absoluteString == "https://yandex.ru/pogoda/" && WeatherLinks.sun(lr).absoluteString == "https://open-meteo.com/en/docs",
          "links without coordinates: the sites find the place")
    lr.latitude = 41.3111; lr.longitude = 69.2797
    check(WeatherLinks.weather(lr).absoluteString == "https://yandex.ru/pogoda/?lat=41.3111&lon=69.2797", "weather link: Яндекс Погода for the place")
    check(WeatherLinks.air(lr).absoluteString == "https://open-meteo.com/en/docs/air-quality-api?latitude=41.3111&longitude=69.2797&current=us_aqi,pm2_5&hourly=pm2_5,us_aqi&timezone=auto",
          "air link without IQAir data (no key, key expired): Open-Meteo, where the numbers came from")
    let iq = Data(#"{"status":"success","data":{"city":"Tashkent","state":"Toshkent Shahri","country":"Uzbekistan","current":{"pollution":{"ts":"2026-12-03T07:00:00.000Z","aqius":111,"mainus":"p2","aqicn":56,"maincn":"p2"}}}}"#.utf8)
    let iqa = IQAir.parse(iq)
    check(iqa?.aqi == 111 && iqa?.page == "https://www.iqair.com/uzbekistan/toshkent-shahri/tashkent", "IQAir: AQI and the city page")
    check(iqa?.pm25 == 39.6, "IQAir: PM2.5 worked back from AQI 111 → \(iqa?.pm25 ?? -1)")
    lr.air = iqa
    check(WeatherLinks.air(lr).absoluteString == "https://www.iqair.com/uzbekistan/toshkent-shahri/tashkent", "air link: the IQAir city page")
    check(IQAir.pm25(aqi: 50) == 9 && IQAir.pm25(aqi: 100) == 35.4 && IQAir.pm25(aqi: 0) == 0, "AQI → PM2.5 at the breakpoints")
    let iqc = Data(#"{"status":"success","data":{"city":"São Paulo","state":"Sao Paulo","country":"Brazil","current":{"pollution":{"aqius":50,"p2":{"conc":12.3}}}}}"#.utf8)
    check(IQAir.parse(iqc)?.pm25 == 12.3 && IQAir.parse(iqc)?.page == "https://www.iqair.com/brazil/sao-paulo/sao-paulo", "IQAir: concentration when given, accents in the page dropped")
    check(IQAir.parse(Data(#"{"status":"fail","data":{"message":"incorrect_api_key"}}"#.utf8)) == nil, "IQAir: a failed answer gives no air")
    check(IQAir.answer(Data(#"{"status":"fail","data":{"message":"api_key_expired"}}"#.utf8)) == .keyProblem("api_key_expired")
          && IQAir.answer(Data(#"{"status":"fail","data":{"message":"incorrect_api_key"}}"#.utf8)) == .keyProblem("incorrect_api_key"),
          "IQAir: an expired or wrong key is a key problem (→ Open-Meteo at once)")
    check(IQAir.answer(Data(#"{"status":"fail","data":{"message":"call_limit_reached"}}"#.utf8)) == .unavailable("call_limit_reached"),
          "IQAir: the call limit is passing (→ keep the last IQAir reading up to an hour)")
    check(IQAir.answer(iq) == .air(IQAir.parse(iq)!) || { if case .air = IQAir.answer(iq) { return true }; return false }(), "IQAir: a good answer is the air")
    check(IQAir.nearestURL(Place(name: "x", latitude: 41.31, longitude: 69.28), key: "K").absoluteString == "https://api.airvisual.com/v2/nearest_city?lat=41.3100&lon=69.2800&key=K", "IQAir request")
    check(WeatherLinks.sun(lr).absoluteString == "https://open-meteo.com/en/docs?latitude=41.3111&longitude=69.2797&daily=sunrise,sunset&timezone=auto",
          "sun link: the source, Open-Meteo, for the place")
    check(WeatherLinks.moon.host == "www.calend.ru", "moon link: лунный календарь")
    // Warnings (only when there is one)
    func warn(_ edit: (inout WeatherReport) -> Void) -> WeatherWarning? { var r = rep; r.hours = r.hours.map { var h = $0; h.kind = .cloudy; h.precip = 0; h.wmo = 3; return h }
        r.now.kind = .cloudy; r.max = 10; r.min = 5; r.gustMax = 20; r.precipSum = 0; r.snowSum = 0; edit(&r); return r.warning }
    check(warn { _ in } == nil, "calm day → no warning")
    check(warn { $0.hours[4].kind = .thunder } == .thunder, "storm later today → гроза")
    check(warn { $0.hours[2].wmo = 66 } == .ice && warn { $0.min = -1; $0.hours[1].precip = 60; $0.hours[1].temp = 0.5 } == .ice && warn { $0.min = -1; $0.hours[1].precip = 60 } == nil, "freezing rain / wet at ~0° → гололёд; rain at +9° with a frosty night → nothing")
    check(warn { $0.precipSum = 25 } == .downpour && warn { $0.snowSum = 7 } == .snowfall, "ливень, снегопад")
    check(warn { $0.gustMax = 60 } == .wind && warn { $0.max = 40 } == .heat && warn { $0.min = -18; $0.max = -10 } == .frost, "ветер, жара, мороз")
    check(warn { $0.hours[1].kind = .fog } == .fog, "fog soon → туман")
    check(warn { $0.gustMax = 60; $0.hours[3].kind = .thunder } == .thunder, "most important first")
    check(warn { $0.min = -8; $0.max = -1; $0.snowSum = 6; $0.hours = $0.hours.map { var h = $0; h.kind = .snow; h.precip = 70; h.temp = -4; return h } } == .snowfall,
          "snow at −4° → снегопад, not гололёд")
    var stormNow = rep; stormNow.now.kind = .thunder; stormNow.hours[0].kind = .thunder
    check(stormNow.warning == .thunder && stormNow.warningToShow == nil, "«Гроза» isn't followed by ⚠️ гроза")
    check((try? OpenMeteo.parseForecast(Data("{}".utf8), place: "x")) == nil, "broken forecast → error")
    let found = OpenMeteo.parsePlace(Data(#"{"results":[{"name":"Ташкент","latitude":41.26,"longitude":69.21}]}"#.utf8))
    check(found == Place(name: "Ташкент", latitude: 41.26, longitude: 69.21), "city search")
    check(OpenMeteo.parsePlace(Data(#"{"generationtime_ms":0.1}"#.utf8)) == nil, "unknown city → nil")
    check(OpenMeteo.searchURL("Москва").absoluteString.contains("language=ru"), "search in Russian")

    // World holidays
    func ymd(_ d: Date?) -> String {
        guard let d else { return "-" }
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        let x = c.dateComponents([.year, .month, .day], from: d); return "\(x.year!)-\(x.month!)-\(x.day!)"
    }
    check(ymd(Holidays.easter(2026)) == "2026-4-5" && ymd(Holidays.easter(2027)) == "2027-3-28" && ymd(Holidays.easter(2028)) == "2028-4-16", "Easter dates")
    check(Holidays.inMonth(year: 2026, month: 12).mapValues(\.emoji) == [25: "🎅", 31: "🥂"], "December: Christmas, New Year's Eve")
    check(Holidays.inMonth(year: 2027, month: 2)[14]?.shape == "heart.fill" && Holidays.inMonth(year: 2027, month: 3)[21]?.shape == "leaf.fill"
          && Holidays.inMonth(year: 2026, month: 12)[25]?.shape == "star.fill", "holiday shapes: heart, leaf, star")
    let allShapes = Set((1...12).flatMap { Holidays.inMonth(year: 2027, month: $0).values.map(\.shape) })
    check(!allShapes.contains("circle.fill"), "every holiday has its own shape")
    check(Holidays.inMonth(year: 2027, month: 2)[6]?.emoji == "🏮" && Holidays.inMonth(year: 2027, month: 2)[14]?.emoji == "❤️", "Chinese New Year 2027 = Feb 6, Valentine's")
    check(Holidays.inMonth(year: 2027, month: 3).keys.sorted() == [8, 9, 21, 28] || Holidays.inMonth(year: 2027, month: 3).keys.sorted() == [8, 10, 21, 28],
          "March 2027: Women's Day, Eid al-Fitr, Navruz, Easter — \(Holidays.inMonth(year: 2027, month: 3).keys.sorted())")
    check(Holidays.inMonth(year: 2027, month: 5).values.contains { $0.name == "Курбан-байрам" }, "Eid al-Adha in May 2027")
    check(Holidays.inMonth(year: 2026, month: 2).values.allSatisfy { $0.name != "День сурка" }, "no Groundhog Day")

    // Day phase for the weather scene
    let rise = ISO8601DateFormatter().date(from: "2026-12-02T07:29:00+05:00")!, set = ISO8601DateFormatter().date(from: "2026-12-02T16:54:00+05:00")!
    func at(_ hhmm: String) -> Date { ISO8601DateFormatter().date(from: "2026-12-02T\(hhmm):00+05:00")! }
    check(DayPhase.at(at("03:00"), sunrise: rise, sunset: set, isDay: false) == .night, "night before dawn")
    check(DayPhase.at(at("07:00"), sunrise: rise, sunset: set, isDay: false) == .dawn && DayPhase.at(at("08:05"), sunrise: rise, sunset: set, isDay: true) == .dawn, "dawn ±40 min of sunrise")
    check(DayPhase.at(at("12:00"), sunrise: rise, sunset: set, isDay: true) == .day, "day")
    check(DayPhase.at(at("16:20"), sunrise: rise, sunset: set, isDay: true) == .dusk && DayPhase.at(at("17:30"), sunrise: rise, sunset: set, isDay: false) == .dusk, "dusk ±40 min of sunset")
    check(DayPhase.at(at("18:00"), sunrise: rise, sunset: set, isDay: false) == .night, "night after dusk")
    check(DayPhase.at(at("12:00"), sunrise: nil, sunset: nil, isDay: false) == .night, "no sun times → is_day")

    // Air quality
    let air = OpenMeteo.parseAir(Data(#"{"current":{"time":"2026-12-02T22:00","us_aqi":111,"pm2_5":23.5}}"#.utf8))
    check(air == AirQuality(aqi: 111, pm25: 23.5) && air?.level == .sensitive && air?.title == "вредно чувствительным", "AQI 111 → вредно чувствительным")
    check(AirQuality(aqi: 40, pm25: 5).level == .good && AirQuality(aqi: 100, pm25: 0).level == .moderate
          && AirQuality(aqi: 180, pm25: 0).level == .unhealthy && AirQuality(aqi: 250, pm25: 0).level == .veryUnhealthy
          && AirQuality(aqi: 420, pm25: 0).level == .hazardous, "AQI bands")
    check(OpenMeteo.parseAir(Data("{}".utf8)) == nil, "no air data → nil")
    check(air?.percentOfNorm == 157 && AirQuality(aqi: 20, pm25: 7.5).percentOfNorm == 50 && AirQuality.normPM25 == 15, "PM2.5 as % of the WHO norm (15)")
    check(OpenMeteo.airURL(Place(name: "x", latitude: 41.3, longitude: 69.28)).absoluteString.contains("us_aqi"), "air request")
    let oldCache = try? JSONDecoder().decode(WeatherReport.self, from: JSONEncoder().encode(rep))
    check(oldCache?.air == nil && oldCache?.now == rep.now, "report without air still decodes")

    // Background brightness → dark or light text
    func solid(_ rgb: (CGFloat, CGFloat, CGFloat), top: (CGFloat, CGFloat, CGFloat)? = nil) -> CGImage {
        let ctx = CGContext(data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        if let t = top { ctx.setFillColor(red: t.0, green: t.1, blue: t.2, alpha: 1); ctx.fill(CGRect(x: 0, y: 20, width: 40, height: 20)) }  // CG y-up: top half
        return ctx.makeImage()!
    }
    check(Brightness.of(solid((1, 1, 1))) > 0.95 && Brightness.of(solid((0, 0, 0))) < 0.05, "white / black")
    check(Brightness.isLight(Brightness.of(solid((0.95, 0.9, 0.8)))) && !Brightness.isLight(Brightness.of(solid((0.1, 0.15, 0.3)))), "cream → light, navy → dark")
    let half = solid((0, 0, 0), top: (1, 1, 1))
    check(Brightness.of(half, region: CGRect(x: 0, y: 0, width: 1, height: 0.5)) > 0.9 && Brightness.of(half, region: CGRect(x: 0, y: 0.5, width: 1, height: 0.5)) < 0.1,
          "region: top half white, bottom half black")
    check(Brightness.isLight(Brightness.of(colors: [0xA9D6F7, 0xD3E0EE])) && !Brightness.isLight(Brightness.of(colors: [0x0A1330, 0x1C2A5A])), "pale sky light, night sky dark")
    let mdir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/MonthBackgrounds")
    let months12 = Brightness.of(file: mdir.appendingPathComponent("02-day.jpg")), months08 = Brightness.of(file: mdir.appendingPathComponent("08-night.jpg"))
    check(months12.map(Brightness.isLight) == true && months08.map(Brightness.isLight) == false, "February snow is light, August night is dark")

    // Moon phase
    let iso = ISO8601DateFormatter()
    let newMoon = MoonPhase(iso.date(from: "2024-01-11T11:57:00Z")!), fullMoon = MoonPhase(iso.date(from: "2024-01-25T17:54:00Z")!)
    check(newMoon.kind == .new && newMoon.percent <= 2, "new moon 11 Jan 2024 → новолуние, \(newMoon.percent)%")
    check(fullMoon.kind == .full && fullMoon.percent >= 98, "full moon 25 Jan 2024 → полнолуние, \(fullMoon.percent)%")
    check(MoonPhase(iso.date(from: "2025-03-29T10:58:00Z")!).kind == .new, "new moon 29 Mar 2025")
    let quarter = MoonPhase(iso.date(from: "2024-01-18T03:53:00Z")!)
    // The mean cycle is up to ~½ day off the real Moon, so the lit share can be a few points off at quarters.
    check(quarter.kind == .firstQuarter && (40...60).contains(quarter.percent), "first quarter 18 Jan 2024, about half lit (\(quarter.percent)%)")
    check(MoonPhase(iso.date(from: "2024-01-21T00:00:00Z")!).kind == .waxingGibbous && MoonPhase(iso.date(from: "2024-01-29T00:00:00Z")!).kind == .waningGibbous, "waxing then waning")
    check(MoonPhase(iso.date(from: "2024-01-21T00:00:00Z")!).waxing && !MoonPhase(iso.date(from: "2024-01-29T00:00:00Z")!).waxing, "waxing before full, waning after")
    check(MoonPhase.Kind.full.symbol == "moonphase.full.moon" && MoonPhase.Kind.waxingCrescent.title == "растущий серп", "symbol and name")

    // Month grid (Monday first)
    let dec = MonthGrid(offset: 0, now: ISO8601DateFormatter().date(from: "2026-12-02T12:00:00+05:00")!)
    check(dec.title == "Декабрь 2026" && dec.today == 2, "December 2026, today = 2")
    check(dec.weeks.first == [nil, 1, 2, 3, 4, 5, 6] && dec.weeks.count == 5, "Dec 1 2026 is a Tuesday; 5 weeks")
    let feb = MonthGrid(offset: 2, now: ISO8601DateFormatter().date(from: "2026-12-02T12:00:00+05:00")!)
    check(feb.title == "Февраль 2027" && feb.today == nil && feb.weeks.first == [1, 2, 3, 4, 5, 6, 7] && feb.weeks.count == 4,
          "Feb 2027 starts on Monday, 4 weeks; not today's month")
    check(dec.monthName == "Декабрь" && feb.monthName == "Февраль", "month names")
    check(Set(MonthGrid.tints).count == 12 && MonthGrid.tint(12) == 0x2E9E73 && MonthGrid.tint(1) == 0x4FA3E3, "12 different month colours")
    check(MonthGrid(offset: -12, now: ISO8601DateFormatter().date(from: "2026-12-02T12:00:00+05:00")!).title == "Декабрь 2025", "a year back")

    // Calendar backgrounds
    let bgDir = FileManager.default.temporaryDirectory.appendingPathComponent("widgix-bg-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: bgDir, withIntermediateDirectories: true)
    CalendarBackgrounds.folder = bgDir
    let monthsDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/MonthBackgrounds")
    CalendarBackgrounds.monthFolder = monthsDir
    check(CalendarBackgrounds.list().isEmpty && CalendarBackgrounds.pick("Случайный", from: [], month: 12)?.lastPathComponent == "12-day.jpg",
          "own pictures all deleted → «Случайный» shows the month's picture, not nothing")
    check(CalendarBackgrounds.pick("Фон 2", from: [], month: 5)?.lastPathComponent == "05-day.jpg", "deleted «Фон 2» → month picture")
    check(CalendarBackgrounds.pick("Без фона", from: [], month: 5) == nil, "only «Без фона» is bare")
    check(CalendarBackgrounds.pick(nil, from: [], month: 3)?.lastPathComponent == "03-day.jpg", "default «По месяцу»: March by day")
    check(CalendarBackgrounds.pick(nil, from: [], month: 8, phase: .night)?.lastPathComponent == "08-night.jpg", "August night → Perseids")
    check((1...12).allSatisfy { m in DayPhase.allCases.allSatisfy { CalendarBackgrounds.monthPicture(m, phase: $0)?.lastPathComponent == String(format: "%02d-%@.jpg", m, $0.rawValue) } }
          && CalendarBackgrounds.monthPicture(13) == nil, "all 48 month × time-of-day pictures exist")
    var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
    func atHour(_ h: Int) -> Date { utc.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: h))! }
    check([3, 7, 12, 18, 22].map { DayPhase.guess(atHour($0), calendar: utc) } == [.night, .dawn, .day, .dusk, .night], "time-of-day guess without weather")
    for n in ["b.jpg", "a.png", "notes.txt"] { try? Data("x".utf8).write(to: bgDir.appendingPathComponent(n)) }
    let pics = CalendarBackgrounds.list()
    check(pics.count == 2 && !pics.contains { $0.lastPathComponent == "notes.txt" }, "only pictures are listed")
    check(CalendarBackgrounds.options(count: 2) == ["По месяцу", "Случайный", "Без фона", "Фон 1", "Фон 2"], "setting options")
    check(CalendarBackgrounds.pick("Без фона", from: pics) == nil, "Без фона")
    check(CalendarBackgrounds.pick("Фон 2", from: pics) == pics[1] && CalendarBackgrounds.pick("Фон 3", from: pics, month: 1)?.lastPathComponent == "01-day.jpg",
          "fixed picture; gone → month picture")
    let day1 = Date(timeIntervalSince1970: 86_400 * 100), day2 = day1.addingTimeInterval(86_400)
    check(CalendarBackgrounds.pick("Случайный", from: pics, date: day1) == CalendarBackgrounds.pick("Случайный", from: pics, date: day1.addingTimeInterval(3600)),
          "random keeps one picture all day")
    check(CalendarBackgrounds.pick("Случайный", from: pics, date: day1) != CalendarBackgrounds.pick("Случайный", from: pics, date: day2),
          "random changes the next day")
    try? FileManager.default.removeItem(at: bgDir)

    // Updates (GitHub releases)
    let release = #"""
    {"tag_name":"v1.2.0","draft":false,"prerelease":false,"html_url":"https://github.com/Bryal52/widgix-weather/releases/tag/v1.2.0",
     "body":"## Что нового\n- Города\n","assets":[{"name":"notes.txt","browser_download_url":"https://x/notes.txt"},
     {"name":"WidgixWeather-1.2.0.dmg","browser_download_url":"https://github.com/Bryal52/widgix-weather/releases/download/v1.2.0/WidgixWeather-1.2.0.dmg"}]}
    """#
    let r = Updates.parse(Data(release.utf8))
    check(r?.version == "1.2.0" && r?.notes == "## Что нового\n- Города" && r?.download?.lastPathComponent == "WidgixWeather-1.2.0.dmg"
          && r?.page != nil, "release: version without v, notes, the DMG")
    check(Updates.parse(Data(#"{"tag_name":"v2.0.0","draft":true}"#.utf8)) == nil
          && Updates.parse(Data(#"{"tag_name":"v2.0.0","prerelease":true}"#.utf8)) == nil
          && Updates.parse(Data(#"{"message":"Not Found"}"#.utf8)) == nil
          && Updates.parse(Data(#"{"tag_name":"latest"}"#.utf8)) == nil, "drafts, pre-releases, errors, odd tags are no update")
    check(Updates.isNewer("1.1.0", than: "1.0.0") && Updates.isNewer("1.10.0", than: "1.9.2") && Updates.isNewer("2", than: "1.9.9")
          && !Updates.isNewer("1.0", than: "1.0.0") && !Updates.isNewer("1.0.0", than: "1.0.1"), "version order")
    check(Updates.shouldOffer(r!, current: "1.0.0", skipped: nil) && !Updates.shouldOffer(r!, current: "1.2.0", skipped: nil)
          && !Updates.shouldOffer(r!, current: "1.0.0", skipped: "1.2.0") && Updates.shouldOffer(r!, current: "1.0.0", skipped: "1.1.0"),
          "offered once newer, not when skipped")

    print("selftest: \(passed) passed, \(failed) failed")
    exit(failed == 0 ? 0 : 1)
}

selftest()
