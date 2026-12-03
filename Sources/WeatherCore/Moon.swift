import Foundation

/// Phase of the Moon from its mean synodic cycle — no network, good to within ~a day.
public struct MoonPhase: Equatable, Sendable {
    public enum Kind: Int, CaseIterable, Sendable {
        case new, waxingCrescent, firstQuarter, waxingGibbous, full, waningGibbous, lastQuarter, waningCrescent

        public var title: String {
            switch self {
            case .new: "новолуние"
            case .waxingCrescent: "растущий серп"
            case .firstQuarter: "первая четверть"
            case .waxingGibbous: "растущая"
            case .full: "полнолуние"
            case .waningGibbous: "убывающая"
            case .lastQuarter: "последняя четверть"
            case .waningCrescent: "убывающий серп"
            }
        }

        public var symbol: String {
            switch self {
            case .new: "moonphase.new.moon"
            case .waxingCrescent: "moonphase.waxing.crescent"
            case .firstQuarter: "moonphase.first.quarter"
            case .waxingGibbous: "moonphase.waxing.gibbous"
            case .full: "moonphase.full.moon"
            case .waningGibbous: "moonphase.waning.gibbous"
            case .lastQuarter: "moonphase.last.quarter"
            case .waningCrescent: "moonphase.waning.crescent"
            }
        }
    }

    public static let synodicMonth = 29.530588853
    /// A known new moon: 2000-01-06 18:14 UTC.
    static let reference = Date(timeIntervalSince1970: 947_182_440)

    /// Days since the last new moon, 0 ..< 29.53.
    public let age: Double
    public let kind: Kind
    /// Lit part of the disc, 0 … 1.
    public let illumination: Double

    public init(_ date: Date) {
        let days = date.timeIntervalSince(Self.reference) / 86_400
        var a = days.truncatingRemainder(dividingBy: Self.synodicMonth)
        if a < 0 { a += Self.synodicMonth }
        age = a
        illumination = (1 - cos(2 * .pi * a / Self.synodicMonth)) / 2
        // Eight equal slices, centred on new / quarters / full.
        let slice = Int(((a / Self.synodicMonth) * 8).rounded()) % 8
        kind = Kind(rawValue: slice)!
    }

    public var percent: Int { Int((illumination * 100).rounded()) }

    /// Growing (new → full) or shrinking (full → new).
    public var waxing: Bool { age < Self.synodicMonth / 2 }
}
