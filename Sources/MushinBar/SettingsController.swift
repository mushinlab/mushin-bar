import AppKit
import ServiceManagement

final class SettingsController: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private let hotKey: HotKey
    private var shortcut = Shortcut.load()
    private var monitor: Any?
    private let recordButton = NSButton()
    private let status = NSTextField(labelWithString: "")
    private let loginCheckbox = NSButton(checkboxWithTitle: "Open at login", target: nil, action: nil)
    private let hiddenTable = NSTableView()
    private let removeButton = NSButton()
    private var hidden: [String] = []
    private lazy var window = makeWindow()

    init(hotKey: HotKey) {
        self.hotKey = hotKey
        super.init()
    }

    @objc func show() {
        recordButton.title = shortcut.displayString
        status.stringValue = ""
        loginCheckbox.state = SMAppService.mainApp.status == .enabled ? .on : .off
        reloadHidden()
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 380),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Mushin Bar Settings"
        window.isReleasedWhenClosed = false
        window.delegate = self

        recordButton.bezelStyle = .rounded
        recordButton.target = self
        recordButton.action = #selector(startRecording)
        recordButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true

        status.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize: 11)

        loginCheckbox.target = self
        loginCheckbox.action = #selector(toggleLogin)

        let hint = NSTextField(wrappingLabelWithString: "To use ⌘Space, first turn off Spotlight's shortcut in System Settings → Keyboard → Keyboard Shortcuts → Spotlight.")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)

        let hotkeyRow = NSStackView(views: [NSTextField(labelWithString: "Hotkey:"), recordButton])
        let hiddenTitle = NSTextField(labelWithString: "Hidden")
        hiddenTitle.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        let stack = NSStackView(views: [loginCheckbox, hotkeyRow, status, hint, hiddenTitle, makeHiddenList()])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        hint.widthAnchor.constraint(equalToConstant: 340).isActive = true
        window.contentView = stack
        return window
    }

    private func makeHiddenList() -> NSView {
        hiddenTable.addTableColumn(NSTableColumn(identifier: .init("app")))
        hiddenTable.headerView = nil
        hiddenTable.rowHeight = 24
        hiddenTable.allowsMultipleSelection = true
        hiddenTable.dataSource = self
        hiddenTable.delegate = self

        let scroll = NSScrollView()
        scroll.documentView = hiddenTable
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let addButton = NSButton(image: NSImage(named: NSImage.addTemplateName)!, target: self, action: #selector(addHidden))
        removeButton.image = NSImage(named: NSImage.removeTemplateName)
        removeButton.target = self
        removeButton.action = #selector(removeHidden)
        removeButton.isEnabled = false
        for button in [addButton, removeButton] {
            button.bezelStyle = .smallSquare
            button.widthAnchor.constraint(equalToConstant: 24).isActive = true
        }
        let buttons = NSStackView(views: [addButton, removeButton])
        buttons.spacing = 0

        let list = NSStackView(views: [scroll, buttons])
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 0
        scroll.widthAnchor.constraint(equalToConstant: 340).isActive = true
        scroll.heightAnchor.constraint(equalToConstant: 120).isActive = true
        return list
    }

    private func reloadHidden() {
        hidden = HiddenApps.paths.sorted {
            FileManager.default.displayName(atPath: $0).localizedCaseInsensitiveCompare(FileManager.default.displayName(atPath: $1)) == .orderedAscending
        }
        hiddenTable.reloadData()
        removeButton.isEnabled = false
    }

    @objc private func addHidden() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "Hide"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self else { return }
            HiddenApps.paths += panel.urls.map { $0.resolvingSymlinksInPath().path }
            self.reloadHidden()
        }
    }

    @objc private func removeHidden() {
        let removed = Set(hiddenTable.selectedRowIndexes.map { hidden[$0] })
        HiddenApps.paths.removeAll { removed.contains($0) }
        reloadHidden()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        hidden.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let path = hidden[row]
        let icon = NSImageView(image: NSWorkspace.shared.icon(forFile: path))
        icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 18).isActive = true
        var name = FileManager.default.displayName(atPath: path)
        if name.hasSuffix(".app") { name.removeLast(4) }
        let label = NSTextField(labelWithString: name)
        label.lineBreakMode = .byTruncatingTail
        return NSStackView(views: [icon, label])
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        removeButton.isEnabled = !hiddenTable.selectedRowIndexes.isEmpty
    }

    @objc private func startRecording() {
        guard monitor == nil else { return }
        hotKey.unregister()
        recordButton.title = "Press shortcut…"
        status.stringValue = "Esc to cancel"
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
    }

    private func record(_ event: NSEvent) {
        if event.keyCode == 53 {
            stopRecording(message: "")
            return
        }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !flags.subtracting(.shift).isEmpty else {
            status.stringValue = "Use at least one of ⌘ ⌥ ⌃"
            return
        }
        let candidate = Shortcut(keyCode: event.keyCode, modifiers: flags.rawValue)
        if hotKey.register(candidate) {
            shortcut = candidate
            shortcut.save()
            stopRecording(message: "Saved")
        } else {
            stopRecording(message: "\(candidate.displayString) is taken by another app")
        }
    }

    private func stopRecording(message: String) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        hotKey.register(shortcut)
        recordButton.title = shortcut.displayString
        status.stringValue = message
    }

    @objc private func toggleLogin() {
        do {
            if loginCheckbox.state == .on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            status.stringValue = error.localizedDescription
        }
        loginCheckbox.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    func windowWillClose(_ notification: Notification) {
        if monitor != nil { stopRecording(message: "") }
    }
}
