import Foundation

/// The container the app and the widget share (location, weather cache, IQAir key, calendar backgrounds).
public enum AppGroup {
    public static let id = "72Q3J65B6F.com.umid.widgix-weather"
}

public enum WeatherError: Error, Equatable {
    case unreachable          // no network / the service is down
    case http(Int)
    case badData
}
