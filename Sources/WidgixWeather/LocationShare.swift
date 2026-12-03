import AppKit
import CoreLocation
import WidgetKit
import WeatherCore

/// Finds where the Mac is (macOS asks once for permission), names the city, and hands it to the
/// weather widget through the shared container. Updates when the Mac moves noticeably.
@MainActor
final class LocationShare: NSObject, CLLocationManagerDelegate {
    static let weatherKind = "weather-calendar"
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    func start() {
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = 3000
        NSLog("Widgix location: services=%d status=%d", CLLocationManager.locationServicesEnabled() ? 1 : 0,
              manager.authorizationStatus.rawValue)
        // No automatic request here: a menu-bar app with no window counts as "not in use", and macOS
        // denies such a request silently. The menu's «Разрешить геопозицию…» asks while Widgix is active.
        if isAllowed { follow() }
    }

    /// Only noticeable moves (another district or city, from Wi-Fi/cell), not a running GPS:
    /// the weather doesn't change every few hundred metres, and continuous updates cost energy.
    private func follow() {
        manager.requestLocation()                              // one fix now
        manager.startMonitoringSignificantLocationChanges()     // then only real moves
    }

    var isAllowed: Bool {
        manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorized
    }

    /// From the menu: ask macOS (Widgix is active while its menu is used), or, if it was denied
    /// before, open the Location Services settings, where Widgix can be switched on.
    func askPermission() {
        switch manager.authorizationStatus {
        case .notDetermined:
            NSApp.activate(ignoringOtherApps: true)
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
        default:
            follow()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        NSLog("Widgix location: status changed to %d", m.authorizationStatus.rawValue)
        let ok = m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorized
        Task { @MainActor in if ok { self.follow() } }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in self.share(loc) }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        NSLog("Widgix: location failed: \(error.localizedDescription)")
    }

    /// Shown only until the city name is known; never kept for good.
    static let placeholder = "Здесь"
    private var retry: Timer?
    private var tries = 0

    private func share(_ loc: CLLocation) {
        let c = loc.coordinate
        let old = CurrentPlace.read()
        let near = old.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude).distance(from: loc) } ?? .infinity
        // Same place with a real name → nothing to do. A placeholder name is always asked again.
        if near < 3000, let old, old.name != Self.placeholder { return }
        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(loc, preferredLocale: Locale(identifier: "ru_RU")) { marks, error in
            let found = marks?.first.flatMap { $0.locality ?? $0.subAdministrativeArea ?? $0.administrativeArea }
            Task { @MainActor in
                if let found {
                    self.retry?.invalidate(); self.retry = nil; self.tries = 0
                    if old?.name == found, near < 3000 { return }
                    CurrentPlace.write(Place(name: found, latitude: c.latitude, longitude: c.longitude))
                } else {
                    // Lookup failed (network hiccup): keep the last real name if it's still close,
                    // and ask again a bit later — 1, 2, 4… up to 30 minutes.
                    NSLog("Widgix: city name lookup failed: \(error?.localizedDescription ?? "no result")")
                    let keep = (old?.name).flatMap { $0 != Self.placeholder && near < 30_000 ? $0 : nil }
                    CurrentPlace.write(Place(name: keep ?? Self.placeholder, latitude: c.latitude, longitude: c.longitude))
                    self.tries += 1
                    let wait = min(60.0 * pow(2, Double(self.tries - 1)), 1800)
                    self.retry?.invalidate()
                    self.retry = Timer.scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in
                        Task { @MainActor in self?.share(loc) }
                    }
                    if keep != nil, old?.latitude == c.latitude { return }
                }
                WidgetCenter.shared.reloadTimelines(ofKind: Self.weatherKind)
            }
        }
    }
}
