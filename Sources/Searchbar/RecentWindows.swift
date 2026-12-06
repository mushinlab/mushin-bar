import AppKit

struct WindowInfo {
    let pid: pid_t
    let appName: String
}

enum RecentWindows {
    static func current(limit: Int) -> [WindowInfo] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return [] }
        let ownPid = ProcessInfo.processInfo.processIdentifier
        let windows = list.compactMap { info -> WindowInfo? in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPid,
                  let boundsInfo = info[kCGWindowBounds as String],
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo as! CFDictionary),
                  bounds.width > 80, bounds.height > 80,
                  let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular
            else { return nil }
            return WindowInfo(pid: pid, appName: app.localizedName ?? "")
        }
        var seen: Set<pid_t> = [NSWorkspace.shared.frontmostApplication?.processIdentifier ?? ownPid]
        return Array(windows.filter { seen.insert($0.pid).inserted }.prefix(limit))
    }

    static func activate(_ window: WindowInfo) {
        guard let url = NSRunningApplication(processIdentifier: window.pid)?.bundleURL else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
