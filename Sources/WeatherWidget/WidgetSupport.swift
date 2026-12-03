import SwiftUI
import WidgetKit
import WeatherCore

/// The widget's own settings (month page, cache, ↻ counter) in the shared container.
enum PageStore {
    /// The preview tool may swap in a throwaway suite.
    nonisolated(unsafe) static var defaults = UserDefaults(suiteName: AppGroup.id)
}

enum Theme {
    static let text = Color.white
    static let text2 = Color.white.opacity(0.68)
    static let text3 = Color.white.opacity(0.45)
    static let hairline = Color.white.opacity(0.14)
}

enum WidgetText {
    /// "14:05"
    static let time: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "ru_RU"); f.dateFormat = "HH:mm"; return f
    }()
}

/// Dark glass behind the widget.
struct WidgetBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(white: 0.20).opacity(0.92), Color(white: 0.12).opacity(0.92)],
                       startPoint: .top, endPoint: .bottom)
    }
}

@main
struct WeatherWidgets: WidgetBundle {
    var body: some Widget { WeatherCalendarWidget() }
}
