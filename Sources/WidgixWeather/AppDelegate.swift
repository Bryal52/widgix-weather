import AppKit
import ServiceManagement
import WidgetKit
import WeatherCore

/// Menu bar app: location for the widget, calendar backgrounds, the IQAir key, start at login.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let location = LocationShare()
    private let backgrounds = BackgroundsWatcher()
    private let iqairWindow = IQAirKeyWindow()
    private let updater = Updater()

    func applicationDidFinishLaunching(_ note: Notification) {
        installEditMenu()
        location.start()
        backgrounds.start()
        updater.start()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "cloud.sun", accessibilityDescription: "Widgix Weather")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item("Обновить погоду", #selector(refresh), key: "r"))
        menu.addItem(.separator())
        if !location.isAllowed { menu.addItem(item("Разрешить геопозицию…", #selector(askLocation))) }
        menu.addItem(item("Добавить фоны календаря…", #selector(addBackgrounds)))
        menu.addItem(item("Папка фонов календаря", #selector(showBackgrounds)))
        // An expired key: the air already comes from Open-Meteo; the menu says why.
        menu.addItem(item(IQAir.key != nil && IQAir.keyIsBad ? "Ключ IQAir не работает — воздух из Open-Meteo…" : "Ключ IQAir… (качество воздуха)",
                          #selector(editIQAirKey)))
        menu.addItem(.separator())
        menu.addItem(item("Проверить обновления…", #selector(checkUpdates)))
        let login = item("Запускать при входе", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(item("Выйти из Widgix Weather", #selector(quit), key: "q"))
    }

    @objc private func checkUpdates() { updater.check(manual: true) }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    /// A menu-bar-only app has no Edit menu, so ⌘V/⌘C/⌘A do nothing in text fields without this.
    private func installEditMenu() {
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Правка")
        edit.addItem(withTitle: "Вырезать", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Скопировать", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Вставить", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Выбрать все", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Закрыть окно", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    @objc private func refresh() { WidgetCenter.shared.reloadTimelines(ofKind: LocationShare.weatherKind) }
    @objc private func editIQAirKey() { iqairWindow.show() }
    @objc private func askLocation() { location.askPermission() }
    @objc private func addBackgrounds() { BackgroundImporter.addPictures() }
    @objc private func showBackgrounds() { BackgroundImporter.reveal() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
