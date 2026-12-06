import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let search = SearchController()
    private var hotKey: HotKey!
    private var settings: SettingsController!
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        hotKey = HotKey { [weak self] in self?.search.toggle() }
        hotKey.register(Shortcut.load())
        settings = SettingsController(hotKey: hotKey)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let icon = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: "Mushin Bar")?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        icon?.isTemplate = true
        statusItem.button?.image = icon
        statusItem.button?.imageScaling = .scaleNone

        let menu = NSMenu()
        menu.addItem(withTitle: "Show Mushin Bar", action: #selector(SearchController.show), keyEquivalent: "").target = search
        menu.addItem(withTitle: "Settings…", action: #selector(SettingsController.show), keyEquivalent: ",").target = settings
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Mushin Bar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        search.show()
        return true
    }
}
