import AppKit
import ServiceManagement

private enum RecordTarget {
    case search
    case convert
}

final class SettingsController: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private let hotKey: HotKey
    private let convertHotKey: HotKey
    private var shortcut = Shortcut.load(Shortcut.searchKey) ?? .standard
    private var convertShortcut = Shortcut.load(Shortcut.convertKey)
    private var monitor: Any?
    private var recording: RecordTarget?
    private let recordButton = NSButton()
    private let status = NSTextField(labelWithString: "")
    private let convertButton = NSButton()
    private let convertStatus = NSTextField(labelWithString: "")
    private let layoutPopups = [NSPopUpButton(), NSPopUpButton()]
    private var layouts: [InputLayout] = []
    private let loginCheckbox = NSButton(checkboxWithTitle: "Open at login", target: nil, action: nil)
    private let hiddenTable = NSTableView()
    private let removeButton = NSButton()
    private var hidden: [String] = []
    private lazy var window = makeWindow()

    init(hotKey: HotKey, convertHotKey: HotKey) {
        self.hotKey = hotKey
        self.convertHotKey = convertHotKey
        super.init()
    }

    @objc func show() {
        recordButton.title = shortcut.displayString
        status.stringValue = ""
        convertButton.title = convertShortcut?.displayString ?? "Not set"
        convertStatus.stringValue = ""
        reloadLayouts()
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

        convertButton.bezelStyle = .rounded
        convertButton.target = self
        convertButton.action = #selector(startConvertRecording)
        convertButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
        let clearButton = NSButton(title: "Clear", target: self, action: #selector(clearConvertShortcut))
        clearButton.bezelStyle = .rounded

        for label in [status, convertStatus] {
            label.textColor = .secondaryLabelColor
            label.font = .systemFont(ofSize: 11)
        }

        for popup in layoutPopups {
            popup.target = self
            popup.action = #selector(layoutChanged)
            popup.widthAnchor.constraint(equalToConstant: 155).isActive = true
        }

        loginCheckbox.target = self
        loginCheckbox.action = #selector(toggleLogin)

        let hint = NSTextField(wrappingLabelWithString: "To use ⌘Space, first turn off Spotlight's shortcut in System Settings → Keyboard → Keyboard Shortcuts → Spotlight.")
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 11)

        let hotkeyRow = NSStackView(views: [NSTextField(labelWithString: "Hotkey:"), recordButton])
        let layoutTitle = NSTextField(labelWithString: "Fix Layout")
        let layoutRow = NSStackView(views: [layoutPopups[0], NSTextField(labelWithString: "⇄"), layoutPopups[1]])
        let convertRow = NSStackView(views: [NSTextField(labelWithString: "Hotkey:"), convertButton, clearButton])
        let hiddenTitle = NSTextField(labelWithString: "Hidden")
        for title in [layoutTitle, hiddenTitle] {
            title.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        }
        let stack = NSStackView(views: [
            loginCheckbox, hotkeyRow, status, hint, layoutTitle, layoutRow, convertRow, convertStatus, hiddenTitle, makeHiddenList(),
        ])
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

    private func reloadLayouts() {
        layouts = LayoutSwitcher.available
        let pair = LayoutSwitcher.pair
        for (index, popup) in layoutPopups.enumerated() {
            popup.removeAllItems()
            popup.addItems(withTitles: layouts.map(\.name))
            if index < pair.count, let selected = layouts.firstIndex(where: { $0.id == pair[index] }) {
                popup.selectItem(at: selected)
            }
        }
    }

    @objc private func layoutChanged() {
        let selected = layoutPopups.map(\.indexOfSelectedItem)
        guard selected.allSatisfy({ $0 >= 0 }) else { return }
        LayoutSwitcher.pair = selected.map { layouts[$0].id }
    }

    @objc private func startRecording() {
        beginRecording(.search)
    }

    @objc private func startConvertRecording() {
        beginRecording(.convert)
    }

    @objc private func clearConvertShortcut() {
        if recording == .convert { stopRecording(message: "") }
        convertShortcut = nil
        UserDefaults.standard.removeObject(forKey: Shortcut.convertKey)
        convertHotKey.unregister()
        convertButton.title = "Not set"
        convertStatus.stringValue = ""
    }

    private func beginRecording(_ target: RecordTarget) {
        guard monitor == nil else { return }
        recording = target
        hotKey(for: target).unregister()
        button(for: target).title = "Press shortcut…"
        statusLabel(for: target).stringValue = "Esc to cancel"
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
    }

    private func hotKey(for target: RecordTarget) -> HotKey {
        target == .search ? hotKey : convertHotKey
    }

    private func button(for target: RecordTarget) -> NSButton {
        target == .search ? recordButton : convertButton
    }

    private func statusLabel(for target: RecordTarget) -> NSTextField {
        target == .search ? status : convertStatus
    }

    private func record(_ event: NSEvent) {
        guard let target = recording else { return }
        if event.keyCode == 53 {
            stopRecording(message: "")
            return
        }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !flags.subtracting(.shift).isEmpty else {
            statusLabel(for: target).stringValue = "Use at least one of ⌘ ⌥ ⌃"
            return
        }
        let candidate = Shortcut(keyCode: event.keyCode, modifiers: flags.rawValue)
        let other = target == .search ? convertShortcut : shortcut
        if candidate != other, hotKey(for: target).register(candidate) {
            switch target {
            case .search:
                shortcut = candidate
                shortcut.save(Shortcut.searchKey)
            case .convert:
                convertShortcut = candidate
                candidate.save(Shortcut.convertKey)
            }
            stopRecording(message: "Saved")
        } else {
            stopRecording(message: "\(candidate.displayString) is already taken")
        }
    }

    private func stopRecording(message: String) {
        guard let target = recording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
        switch target {
        case .search:
            hotKey.register(shortcut)
            recordButton.title = shortcut.displayString
        case .convert:
            if let convertShortcut { convertHotKey.register(convertShortcut) } else { convertHotKey.unregister() }
            convertButton.title = convertShortcut?.displayString ?? "Not set"
        }
        statusLabel(for: target).stringValue = message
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
