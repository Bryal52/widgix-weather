import AppKit
import SwiftUI
import WeatherCore

/// Updates: a look at GitHub a few seconds after launch and every 6 hours (and from the menu). A newer
/// release opens a window with its patch notes; «Обновить» downloads its DMG, swaps the app and starts the
/// new one. After an update the new version shows «Что нового» once.
@MainActor
final class Updater {
    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    private let skipKey = "update.skip", notesKey = "update.notes", notesVersionKey = "update.notesVersion"
    private var window: NSWindow?
    private var timer: Timer?
    private var state = UpdateState()

    func start() {
        showWhatsNewIfUpdated()
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.check(manual: false) }
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check(manual: false) }
        }
    }

    /// From the menu: also says when there is nothing new, or when GitHub can't be reached.
    func check(manual: Bool) {
        Task {
            var req = URLRequest(url: Updates.latestURL, timeoutInterval: 20)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("WidgixWeather/\(Self.current)", forHTTPHeaderField: "User-Agent")
            let data = try? await URLSession.shared.data(for: req).0
            guard let r = data.flatMap(Updates.parse) else {
                if manual { alert("Не удалось проверить обновления", "Нет связи с GitHub. Попробуйте позже.") }
                return
            }
            let skipped = manual ? nil : UserDefaults.standard.string(forKey: skipKey)
            if Updates.shouldOffer(r, current: Self.current, skipped: skipped) { offer(r) }
            else if manual { alert("У вас последняя версия", "Widgix Weather \(Self.current) — новее пока нет.") }
        }
    }

    // MARK: windows

    private func offer(_ r: AppRelease) {
        state = UpdateState()
        present(title: "Обновление Widgix Weather", UpdatePanel(release: r, current: Self.current, state: state,
            update: { [weak self] in self?.install(r) },
            later: { [weak self] in self?.window?.close() },
            skip: { [weak self] in UserDefaults.standard.set(r.version, forKey: self?.skipKey ?? ""); self?.window?.close() }))
    }

    /// Once, on the first launch of a version installed by «Обновить».
    private func showWhatsNewIfUpdated() {
        let d = UserDefaults.standard
        guard d.string(forKey: notesVersionKey) == Self.current, let notes = d.string(forKey: notesKey) else { return }
        d.removeObject(forKey: notesKey); d.removeObject(forKey: notesVersionKey)
        present(title: "Что нового", WhatsNewPanel(version: Self.current, notes: notes, close: { [weak self] in self?.window?.close() }))
    }

    private func present<V: View>(title: String, _ view: V) {
        window?.close()
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 360), styleMask: [.titled, .closable],
                         backing: .buffered, defer: false)
        w.title = title
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: view.focusEffectDisabled())     // no blue focus ring
        w.setContentSize(w.contentView!.fittingSize)
        w.center()
        w.level = .floating
        window = w
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    private func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = title; a.informativeText = text; a.runModal()
    }

    // MARK: install

    /// DMG → mounted → its app copied over this one by a little script that waits for this app to quit,
    /// then starts the new one.
    private func install(_ r: AppRelease) {
        guard let url = r.download else { if let p = r.page { NSWorkspace.shared.open(p) }; return }
        state.phase = .downloading
        Task {
            do {
                let (file, resp) = try await URLSession.shared.download(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("widgix-weather-update-\(r.version)")
                try? FileManager.default.removeItem(at: dir)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let dmg = dir.appendingPathComponent("update.dmg")
                try FileManager.default.moveItem(at: file, to: dmg)
                state.phase = .installing
                let mount = dir.appendingPathComponent("mnt")
                try run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path])
                guard let app = try FileManager.default.contentsOfDirectory(at: mount, includingPropertiesForKeys: nil)
                        .first(where: { $0.pathExtension == "app" }),
                      Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier else {
                    try? run("/usr/bin/hdiutil", ["detach", mount.path, "-quiet"])
                    throw UpdateError.notOurApp
                }
                UserDefaults.standard.set(r.notes, forKey: notesKey)
                UserDefaults.standard.set(r.version, forKey: notesVersionKey)
                let target = Bundle.main.bundlePath
                let script = """
                while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done
                rm -rf "\(target)" && /usr/bin/ditto "\(app.path)" "\(target)"
                /usr/bin/hdiutil detach "\(mount.path)" -quiet
                /usr/bin/open "\(target)"
                rm -rf "\(dir.path)"
                """
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/bin/zsh")
                p.arguments = ["-c", script]
                try p.run()
                NSApp.terminate(nil)
            } catch {
                state.phase = .failed
            }
        }
    }

    @discardableResult
    private func run(_ tool: String, _ args: [String]) throws -> Int32 {
        let p = Process(); p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw UpdateError.tool }
        return p.terminationStatus
    }

    enum UpdateError: Error { case download, notOurApp, tool }
}

@MainActor
final class UpdateState: ObservableObject {
    enum Phase { case idle, downloading, installing, failed }
    @Published var phase: Phase = .idle
}

/// «Доступна новая версия»: the versions, the patch notes, «Обновить» / «Позже» / «Пропустить эту версию».
struct UpdatePanel: View {
    let release: AppRelease
    let current: String
    @ObservedObject var state: UpdateState
    var update: () -> Void = {}
    var later: () -> Void = {}
    var skip: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Доступна новая версия").font(.system(size: 15, weight: .semibold))
                    Text("Widgix Weather \(release.version) · у вас \(current)").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            NotesView(notes: release.notes)
            HStack(spacing: 8) {
                switch state.phase {
                case .downloading: ProgressView().controlSize(.small); Text("Скачиваю…").foregroundStyle(.secondary)
                case .installing: ProgressView().controlSize(.small); Text("Устанавливаю…").foregroundStyle(.secondary)
                case .failed: Text("Не получилось обновить. Скачайте версию со страницы выпуска.").foregroundStyle(.red)
                case .idle: Button("Пропустить эту версию", action: skip)
                }
                Spacer()
                if state.phase == .failed, let page = release.page {
                    Button("Открыть страницу") { NSWorkspace.shared.open(page) }
                } else {
                    Button("Позже", action: later).disabled(state.phase != .idle)
                    Button("Обновить", action: update).keyboardShortcut(.defaultAction).disabled(state.phase != .idle)
                }
            }
            .font(.system(size: 12))
        }
        .padding(20)
        .frame(width: 460)
    }
}

/// «Что нового в 1.1.0»: shown once after an update.
struct WhatsNewPanel: View {
    let version: String
    let notes: String
    var close: () -> Void = {}
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Что нового в \(version)").font(.system(size: 15, weight: .semibold))
                    Text("Widgix Weather обновлён").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            NotesView(notes: notes)
            HStack { Spacer(); Button("Отлично", action: close).keyboardShortcut(.defaultAction) }
        }
        .padding(20)
        .frame(width: 460)
    }
}

/// The release text: Markdown lines (headings, «- » points, **bold**), scrolling when long.
struct NotesView: View {
    let notes: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(notes.components(separatedBy: "\n").enumerated()), id: \.offset) { _, raw in
                    let line = raw.trimmingCharacters(in: .whitespaces)
                    if line.hasPrefix("#") {
                        Text(inline(line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)))
                            .font(.system(size: 13, weight: .semibold)).padding(.top, 4)
                    } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text("•").foregroundStyle(.secondary)
                            Text(inline(String(line.dropFirst(2)))).fixedSize(horizontal: false, vertical: true)
                        }
                    } else if !line.isEmpty {
                        Text(inline(line)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.system(size: 12.5))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .frame(height: 180)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
    }

    private func inline(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}
