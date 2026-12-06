import AppKit
import MushinBarCore

final class SearchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class ShadowView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 14, yRadius: 14).fill()
    }
}

private enum Row {
    case window(WindowInfo)
    case app(AppEntry)
}

private final class RowView: NSTableRowView {
    override var isEmphasized: Bool {
        get { true }
        set {}
    }
}

private enum Focus {
    case layout
    case apps
    case clipboard
}

private class Card {
    private let shadow = ShadowView()
    private let background = NSVisualEffectView()
    private let tint = NSView()
    private let content: NSView

    init(in container: NSView, content: NSView) {
        self.content = content
        let shadowStyle = NSShadow()
        shadowStyle.shadowColor = NSColor.black.withAlphaComponent(0.3)
        shadowStyle.shadowBlurRadius = 24
        shadowStyle.shadowOffset = NSSize(width: 0, height: -10)
        shadow.shadow = shadowStyle
        container.addSubview(shadow)

        background.material = .sidebar
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: 14)
        container.addSubview(background)

        tint.wantsLayer = true
        tint.layer?.cornerRadius = 14
        container.addSubview(tint)
        tint.addSubview(content)
    }

    func place(_ frame: NSRect) {
        for view in [shadow, background, tint] {
            view.frame = frame
            view.isHidden = frame.height == 0
        }
        shadow.frame = frame.insetBy(dx: 2, dy: 2)
        content.frame = NSRect(origin: .zero, size: frame.size)
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let size = NSSize(width: radius * 2 + 1, height: radius * 2 + 1)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

private final class TableCard: Card {
    let table = NSTableView()

    init(in container: NSView, rowHeight: CGFloat, owner: NSTableViewDataSource & NSTableViewDelegate, action: Selector) {
        let scroll = NSScrollView()
        super.init(in: container, content: scroll)

        let column = NSTableColumn(identifier: .init("app"))
        table.addTableColumn(column)
        table.headerView = nil
        table.rowHeight = rowHeight
        table.style = .inset
        table.backgroundColor = .clear
        table.dataSource = owner
        table.delegate = owner
        table.target = owner
        table.action = action

        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasVerticalScroller = false
    }

    func height(rows: Int) -> CGFloat {
        rows == 0 ? 0 : table.rect(ofRow: rows - 1).maxY + table.rect(ofRow: 0).minY
    }
}

final class SearchController: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let width: CGFloat = 640
    private let sideWidth: CGFloat = 280
    private let leftWidth: CGFloat = 180
    private let gap: CGFloat = 12
    private let buttonHeight: CGFloat = 50
    private let rowHeight: CGFloat = 40
    private let maxRows = 8
    private let shadowMargin: CGFloat = 100
    private let windowSlots = 8
    private let recentsKey = "recentApps"

    private let panel: SearchPanel
    private let field = NSTextField()
    private var appsCard: TableCard!
    private var clipboardCard: TableCard!
    private var layoutCard: Card!
    private var table: NSTableView { appsCard.table }
    private var clipboardTable: NSTableView { clipboardCard.table }
    private let clipboard: ClipboardHistory
    private let switcher: LayoutSwitcher
    private var focus = Focus.apps
    private let layoutHighlight = NSBox()
    private let layoutSymbol = NSImageView(image: NSImage(systemSymbolName: "keyboard", accessibilityDescription: nil)!)
    private let layoutLabel = NSTextField(labelWithString: "Fix Layout")
    private var appsRow = 0
    private var windows: [WindowInfo] = []
    private var apps: [AppEntry] = []
    private var results: [Row] = []
    private var icons: [URL: NSImage] = [:]

    init(clipboard: ClipboardHistory, switcher: LayoutSwitcher) {
        self.clipboard = clipboard
        self.switcher = switcher
        panel = SearchPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: rowHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()
        configurePanel()
        refreshIndex()
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isKeyWindow, event.keyCode == 49,
                  event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return event }
            self.openSelection()
            return nil
        }
    }

    func toggle() {
        panel.isVisible ? hide() : show()
    }

    @objc func show() {
        refreshIndex()
        field.stringValue = ""
        windows = RecentWindows.current(limit: windowSlots)
        focus = .apps
        highlightLayout(false)
        clipboardTable.reloadData()
        clipboardTable.deselectAll(nil)
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: visible.midX - width / 2 - leftWidth - gap - shadowMargin, y: visible.minY + visible.height * 0.75))
        }
        updateResults()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func configurePanel() {
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.delegate = self

        let content = NSView()
        panel.contentView = content
        appsCard = TableCard(in: content, rowHeight: rowHeight, owner: self, action: #selector(launchClicked))
        clipboardCard = TableCard(in: content, rowHeight: rowHeight, owner: self, action: #selector(clipboardClicked))

        field.delegate = self
        field.alphaValue = 0
        field.frame = NSRect(x: 0, y: 0, width: 1, height: 1)
        content.addSubview(field)

        let layoutRow = NSView()
        layoutHighlight.boxType = .custom
        layoutHighlight.borderWidth = 0
        layoutHighlight.cornerRadius = 6
        layoutHighlight.fillColor = .selectedContentBackgroundColor
        layoutHighlight.isHidden = true
        let symbol = layoutSymbol
        symbol.symbolConfiguration = .init(pointSize: 16, weight: .regular)
        symbol.contentTintColor = .labelColor
        let label = layoutLabel
        label.font = .systemFont(ofSize: 15)
        for view in [layoutHighlight, symbol, label] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            layoutRow.addSubview(view)
        }
        NSLayoutConstraint.activate([
            layoutHighlight.leadingAnchor.constraint(equalTo: layoutRow.leadingAnchor, constant: 9),
            layoutHighlight.trailingAnchor.constraint(equalTo: layoutRow.trailingAnchor, constant: -9),
            layoutHighlight.topAnchor.constraint(equalTo: layoutRow.topAnchor, constant: 5),
            layoutHighlight.bottomAnchor.constraint(equalTo: layoutRow.bottomAnchor, constant: -5),
            symbol.leadingAnchor.constraint(equalTo: layoutRow.leadingAnchor, constant: 16),
            symbol.centerYAnchor.constraint(equalTo: layoutRow.centerYAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 28),
            label.leadingAnchor.constraint(equalTo: symbol.trailingAnchor, constant: 10),
            label.centerYAnchor.constraint(equalTo: layoutRow.centerYAnchor),
        ])
        layoutRow.toolTip = "Retype the selected text in the other keyboard layout"
        layoutRow.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(fixLayoutClicked)))
        layoutCard = Card(in: content, content: layoutRow)
    }

    private func activate(_ window: WindowInfo) {
        hide()
        RecentWindows.activate(window)
    }

    private func layout() {
        let appsHeight = appsCard.height(rows: min(results.count, maxRows))
        let clipboardHeight = clipboardCard.height(rows: clipboard.items.count)
        let height = max(appsHeight, clipboardHeight, buttonHeight)
        let top = panel.frame.maxY
        let m = shadowMargin
        panel.setFrame(
            NSRect(x: panel.frame.minX, y: top - height - m * 2, width: leftWidth + gap + width + gap + sideWidth + m * 2, height: height + m * 2),
            display: true
        )
        let appsX = m + leftWidth + gap
        layoutCard.place(NSRect(x: m, y: m + height - buttonHeight, width: leftWidth, height: buttonHeight))
        appsCard.place(NSRect(x: appsX, y: m + height - appsHeight, width: width, height: appsHeight))
        clipboardCard.place(NSRect(x: appsX + width + gap, y: m + height - clipboardHeight, width: sideWidth, height: clipboardHeight))
    }

    private func refreshIndex() {
        DispatchQueue.global(qos: .userInitiated).async {
            let scanned = AppScanner.scan()
            DispatchQueue.main.async {
                self.apps = scanned
                if !self.field.stringValue.isEmpty { self.updateResults() }
            }
        }
    }

    private var recents: [String] {
        get { UserDefaults.standard.stringArray(forKey: recentsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: recentsKey) }
    }

    private func updateResults() {
        if field.stringValue.isEmpty {
            results = windows.map(Row.window)
        } else {
            let hidden = Set(HiddenApps.paths)
            let visible = apps.filter { !hidden.contains($0.url.resolvingSymlinksInPath().path) }
            results = Ranker.rank(visible, query: field.stringValue, recents: recents, limit: .max).map(Row.app)
        }
        table.reloadData()
        if !results.isEmpty {
            table.selectRowIndexes([0], byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
        layout()
    }

    private func moveSelection(_ delta: Int) {
        guard focus != .layout else { return }
        let focused = focus == .apps ? table : clipboardTable
        guard focused.numberOfRows > 0 else { return }
        let row = max(0, min(focused.numberOfRows - 1, focused.selectedRow + delta))
        focused.selectRowIndexes([row], byExtendingSelection: false)
        focused.scrollRowToVisible(row)
    }

    private func setFocus(_ target: Focus) {
        guard target != focus, target != .clipboard || !clipboard.items.isEmpty else { return }
        switch focus {
        case .apps:
            appsRow = max(0, table.selectedRow)
            table.deselectAll(nil)
        case .clipboard:
            clipboardTable.deselectAll(nil)
        case .layout:
            break
        }
        focus = target
        highlightLayout(target == .layout)
        switch target {
        case .apps:
            if !results.isEmpty { table.selectRowIndexes([min(appsRow, results.count - 1)], byExtendingSelection: false) }
        case .clipboard:
            clipboardTable.selectRowIndexes([0], byExtendingSelection: false)
        case .layout:
            break
        }
    }

    private func openSelection() {
        switch focus {
        case .apps:
            if !results.isEmpty { open(results[max(0, table.selectedRow)]) }
        case .clipboard:
            copy(row: max(0, clipboardTable.selectedRow))
        case .layout:
            fixLayoutClicked()
        }
    }

    private func copy(row: Int) {
        guard row < clipboard.items.count else { return }
        hide()
        clipboard.copy(clipboard.items[row])
    }

    private func launch(_ app: AppEntry) {
        recents = Ranker.recording(app.url.path, in: recents)
        hide()
        NSWorkspace.shared.openApplication(at: app.url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func open(_ row: Row) {
        switch row {
        case .window(let window): activate(window)
        case .app(let app): launch(app)
        }
    }

    @objc private func launchClicked() {
        guard table.clickedRow >= 0 else { return }
        open(results[table.clickedRow])
    }

    @objc private func fixLayoutClicked() {
        hide()
        switcher.convertSelection()
    }

    @objc private func clipboardClicked() {
        guard clipboardTable.clickedRow >= 0 else { return }
        copy(row: clipboardTable.clickedRow)
    }

    func controlTextDidChange(_ obj: Notification) {
        let latin = KeyboardLayout.latin(field.stringValue)
        if latin != field.stringValue, let editor = field.currentEditor() {
            let selection = editor.selectedRange
            field.stringValue = latin
            editor.selectedRange = selection
        }
        setFocus(.apps)
        updateResults()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            moveSelection(1)
        case #selector(NSResponder.moveUp(_:)):
            moveSelection(-1)
        case #selector(NSResponder.moveRight(_:)):
            setFocus(focus == .layout ? .apps : .clipboard)
        case #selector(NSResponder.moveLeft(_:)):
            setFocus(focus == .clipboard ? .apps : .layout)
        case #selector(NSResponder.insertNewline(_:)):
            openSelection()
        case #selector(NSResponder.cancelOperation(_:)):
            hide()
        default:
            return false
        }
        return true
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        tableView === clipboardCard?.table ? clipboard.items.count : results.count
    }

    private func highlightLayout(_ on: Bool) {
        layoutHighlight.isHidden = !on
        layoutLabel.textColor = on ? .alternateSelectedControlTextColor : .labelColor
        layoutSymbol.contentTintColor = on ? .alternateSelectedControlTextColor : .labelColor
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        RowView()
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: .init("cell"), owner: nil) as? NSTableCellView ?? makeCell()
        if tableView === clipboardTable {
            let item = clipboard.items[row]
            cell.textField?.stringValue = item.title
            cell.imageView?.image = item.icon
            return cell
        }
        switch results[row] {
        case .window(let window):
            cell.textField?.stringValue = window.appName
            cell.imageView?.image = NSRunningApplication(processIdentifier: window.pid)?.icon
        case .app(let app):
            cell.textField?.stringValue = app.name
            cell.imageView?.image = icon(for: app.url)
        }
        return cell
    }

    private func makeCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = .init("cell")
        let image = NSImageView()
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 15)
        label.lineBreakMode = .byTruncatingTail
        for view in [image, label] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(view)
        }
        cell.imageView = image
        cell.textField = label
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            image.widthAnchor.constraint(equalToConstant: 28),
            image.heightAnchor.constraint(equalToConstant: 28),
            label.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    private func icon(for url: URL) -> NSImage {
        if let cached = icons[url] { return cached }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        icons[url] = image
        return image
    }
}
