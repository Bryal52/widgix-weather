import Foundation

// Updates: the app asks GitHub for the latest release of this repository; a newer one is offered with
// its patch notes (the release text) and installed from its DMG.

public struct AppRelease: Equatable, Sendable {
    /// "1.1.0" (the tag without its "v").
    public var version: String
    /// The release text (Markdown): the patch notes.
    public var notes: String
    /// The DMG to install from.
    public var download: URL?
    /// The release page on GitHub.
    public var page: URL?
    public init(version: String, notes: String, download: URL?, page: URL?) {
        self.version = version; self.notes = notes; self.download = download; self.page = page
    }
}

public enum Updates {
    public static let repo = "Bryal52/widgix-weather"
    public static var latestURL: URL { URL(string: "https://api.github.com/repos/\(repo)/releases/latest")! }

    /// GitHub's `releases/latest` answer → the release (nil for a draft, a pre-release or junk).
    public static func parse(_ data: Data) -> AppRelease? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = o["tag_name"] as? String, !(o["draft"] as? Bool ?? false), !(o["prerelease"] as? Bool ?? false)
        else { return nil }
        let version = tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
        guard !parts(version).isEmpty else { return nil }
        let assets = o["assets"] as? [[String: Any]] ?? []
        let dmg = assets.first { ($0["name"] as? String)?.lowercased().hasSuffix(".dmg") == true }
        return AppRelease(version: version, notes: (o["body"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                          download: (dmg?["browser_download_url"] as? String).flatMap(URL.init(string:)),
                          page: (o["html_url"] as? String).flatMap(URL.init(string:)))
    }

    /// 1.10.0 > 1.9.2 > 1.9 = 1.9.0.
    public static func isNewer(_ a: String, than b: String) -> Bool {
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    static func parts(_ v: String) -> [Int] {
        let n = v.split(separator: ".").map { Int($0.prefix { $0.isNumber }) }
        return n.contains(nil) ? [] : n.compactMap { $0 }
    }

    /// Offer it? Newer than this one and not skipped by «Пропустить эту версию».
    public static func shouldOffer(_ r: AppRelease, current: String, skipped: String?) -> Bool {
        isNewer(r.version, than: current) && r.version != skipped
    }
}
