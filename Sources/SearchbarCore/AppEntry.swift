import Foundation

public struct AppEntry: Hashable {
    public let name: String
    public let url: URL

    public init(name: String, url: URL) {
        self.name = name
        self.url = url
    }

    var fileName: String { url.deletingPathExtension().lastPathComponent }
}

public enum AppScanner {
    public static let defaultDirectories: [URL] = [
        URL(fileURLWithPath: "/Applications"),
        URL(fileURLWithPath: "/Applications/Utilities"),
        URL(fileURLWithPath: "/System/Applications"),
        URL(fileURLWithPath: "/System/Applications/Utilities"),
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
    ]

    public static func scan(_ directories: [URL] = defaultDirectories) -> [AppEntry] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppEntry] = []
        for dir in directories {
            guard let walker = fm.enumerator(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsPackageDescendants, .skipsHiddenFiles]
            ) else { continue }
            for case let url as URL in walker {
                if url.pathExtension == "app" {
                    guard seen.insert(url.resolvingSymlinksInPath().path).inserted else { continue }
                    var name = fm.displayName(atPath: url.path)
                    if name.hasSuffix(".app") { name.removeLast(4) }
                    result.append(AppEntry(name: name, url: url))
                } else if walker.level >= 3 {
                    walker.skipDescendants()
                }
            }
        }
        return result
    }
}
