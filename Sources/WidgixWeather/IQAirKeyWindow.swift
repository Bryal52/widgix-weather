import AppKit
import SwiftUI
import WidgetKit
import WeatherCore

/// «Ключ IQAir…»: the free AirVisual API key the weather widget takes the air from. It is checked with
/// one request, then saved in the shared container (the widget reads it there) and the weather refetched.
final class IQAirKeyWindow {
    private var window: NSWindow?

    func show() {
        window?.close()
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 210),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "Ключ IQAir"
        w.isReleasedWhenClosed = false
        render(w, busy: false)
        w.center()
        window = w
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    private func render(_ w: NSWindow, busy: Bool) {
        w.contentView = NSHostingView(rootView: TokenForm(
            heading: "Ключ API IQAir — качество воздуха в виджете погоды",
            hint: "iqair.com → Air Quality API → бесплатный план Community → создайте ключ. Без ключа воздух берётся из Open-Meteo (бесплатно).",
            placeholder: "Вставьте ключ",
            saved: "Ключ уже сохранён — вставьте новый, чтобы заменить",
            busy: busy,
            hasToken: IQAir.key != nil,
            onSave: { [weak self, weak w] key in
                guard let self, let w else { return }
                self.render(w, busy: true)
                Task { @MainActor in
                    let place = CurrentPlace.read() ?? Place(name: "Ташкент", latitude: 41.31, longitude: 69.28)
                    if let problem = await IQAir.check(key: key, at: place) {
                        self.render(w, busy: false)
                        let a = NSAlert(); a.messageText = problem; a.runModal()
                        return
                    }
                    let d = UserDefaults(suiteName: AppGroup.id)
                    d?.set(key, forKey: IQAir.keyName)
                    d?.set(Date().timeIntervalSince1970, forKey: IQAir.savedName)
                    d?.set(false, forKey: IQAir.badName)
                    WidgetCenter.shared.reloadTimelines(ofKind: LocationShare.weatherKind)
                    w.close()
                }
            },
            onCancel: { [weak w] in w?.close() }))
    }
}

/// The key field: paste, «Сохранить».
private struct TokenForm: View {
    var heading = ""
    var hint = ""
    var placeholder = "Вставьте токен"
    var saved = "Токен уже сохранён — вставьте новый, чтобы заменить"
    var busy = false
    let hasToken: Bool
    let onSave: (String) -> Void
    let onCancel: () -> Void
    @State private var token = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(heading)
                .font(.system(size: 13, weight: .semibold))
            Text(hint)
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SecureField(hasToken ? saved : placeholder, text: $token)
                .textFieldStyle(.roundedBorder)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("Отмена", action: onCancel).keyboardShortcut(.cancelAction)
                if busy { ProgressView().controlSize(.small) }
                Button("Сохранить", action: save).keyboardShortcut(.defaultAction)
                    .disabled(busy || token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private func save() {
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { onSave(t) }
    }
}

