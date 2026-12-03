import AppKit

// Widgix Weather: a menu bar app that shares where the Mac is with the «Погода и календарь» widget,
// adds calendar backgrounds and keeps the IQAir key. The widget fetches the weather itself.

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
