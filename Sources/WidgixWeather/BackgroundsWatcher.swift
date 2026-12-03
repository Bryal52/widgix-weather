import Foundation
import WidgetKit
import WeatherCore

/// Watches the calendar backgrounds folder: when pictures are added or deleted (also by hand in
/// Finder), the weather widget is redrawn at once instead of at its next half-hourly reload.
@MainActor
final class BackgroundsWatcher {
    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?
    private(set) var reloads = 0                    // for the hit-check
    var onChange: () -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: LocationShare.weatherKind) }

    func start(folder: URL? = CalendarBackgrounds.folder) {
        guard let folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        source?.cancel()
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let s = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .delete, .rename], queue: .main)
        s.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                // The folder itself was deleted or moved: make it again and watch the new one.
                if s.data.contains(.delete) || s.data.contains(.rename) { self.start(folder: folder) }
                self.changed()
            }
        }
        s.setCancelHandler { close(fd) }
        s.resume()
        source = s
    }

    /// Several files go in one move to the Trash: one redraw for all of them.
    private func changed() {
        pending?.cancel()
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.reloads += 1
                self?.onChange()
            }
        }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
    }
}
