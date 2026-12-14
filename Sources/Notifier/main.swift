import AppKit
import SwiftUI
import ApplicationServices
import ServiceManagement

enum IconLocation: String, CaseIterable, Identifiable {
    case dock = "Dock only"
    case dockAndMenuBar = "Dock and menu bar"
    case menuBar = "Menu bar only"
    case hidden = "Invisible"

    var id: String { rawValue }
    var showsDock: Bool { self == .dock || self == .dockAndMenuBar }
    var showsMenuBar: Bool { self == .menuBar || self == .dockAndMenuBar }
}

final class AppModel: ObservableObject {
    @Published var states: [String: BadgeState] = [:]
    @Published var trusted = AXIsProcessTrusted()
    @Published var message = ""
    @Published var enabled: Set<String> {
        didSet {
            UserDefaults.standard.set(Array(enabled), forKey: "enabledApps")
            refreshItems()
        }
    }
    @Published var color: String {
        didSet {
            UserDefaults.standard.set(color, forKey: "badgeColor")
            refreshItems()
        }
    }
    @Published var style: String {
        didSet {
            UserDefaults.standard.set(style, forKey: "badgeStyle")
            refreshItems()
        }
    }
    @Published var loginStatus = SMAppService.mainApp.status
    @Published private(set) var iconLocation: IconLocation

    var onHealthChanged: ((Bool) -> Void)?
    var onLocationChanged: ((IconLocation) -> Bool)?
    private var items: [String: NSStatusItem] = [:]
    private var timer: Timer?
    private var reading = false

    init() {
        let defaults = UserDefaults.standard
        enabled = Set(defaults.stringArray(forKey: "enabledApps") ?? MonitoredApp.all.map(\.id))
        color = defaults.string(forKey: "badgeColor") ?? "Red"
        style = defaults.string(forKey: "badgeStyle") ?? "Number"
        iconLocation = defaults.string(forKey: "iconLocation").flatMap(IconLocation.init(rawValue:)) ?? .dock
        refreshItems()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.poll()
        }
        poll()
    }

    func setEnabled(_ id: String, _ value: Bool) {
        if value { enabled.insert(id) } else { enabled.remove(id) }
        poll()
    }

    func setIconLocation(_ location: IconLocation) {
        guard onLocationChanged?(location) == true else {
            message = "Could not change where Notifier appears."
            return
        }
        iconLocation = location
        UserDefaults.standard.set(location.rawValue, forKey: "iconLocation")
    }

    func requestPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        message = "Allow Notifier in System Settings, then return here. macOS may require restarting Notifier."
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginStatus = SMAppService.mainApp.status
            message = loginStatus == .requiresApproval ? "Approve Notifier in Login Items in System Settings." : ""
        } catch {
            loginStatus = SMAppService.mainApp.status
            message = "Could not change launch at login: \(error.localizedDescription)"
        }
    }

    private func poll() {
        trusted = AXIsProcessTrusted()
        loginStatus = SMAppService.mainApp.status
        guard !reading else { return }
        reading = true
        let apps = MonitoredApp.all.filter { enabled.contains($0.id) }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = DockReader.read(apps: apps)
            DispatchQueue.main.async {
                guard let self else { return }
                self.states = result
                self.reading = false
                self.refreshItems()
            }
        }
    }

    private func refreshItems() {
        for app in MonitoredApp.all {
            if !enabled.contains(app.id) {
                if let item = items.removeValue(forKey: app.id) {
                    NSStatusBar.system.removeStatusItem(item)
                }
                continue
            }
            let item: NSStatusItem
            if let existing = items[app.id] {
                item = existing
            } else {
                item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                item.button?.target = self
                item.button?.action = #selector(openApp(_:))
                item.button?.identifier = NSUserInterfaceItemIdentifier(app.id)
                items[app.id] = item
            }
            item.button?.image = image(for: app, state: states[app.id])
            item.button?.toolTip = "\(app.name): \(states[app.id]?.description ?? "Checking…")"
            item.button?.setAccessibilityLabel(item.button?.toolTip)
            item.isVisible = states[app.id]?.hasBadge == true
        }
        let hasIssue = MonitoredApp.all.contains { app in
            guard enabled.contains(app.id), let state = states[app.id] else { return false }
            if case .unavailable = state { return true }
            return false
        }
        onHealthChanged?(hasIssue)
    }

    @objc private func openApp(_ sender: NSStatusBarButton) {
        guard let id = sender.identifier?.rawValue,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
            message = "The selected application could not be found."
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            if let error {
                DispatchQueue.main.async { self?.message = "Could not open application: \(error.localizedDescription)" }
            }
        }
    }

    private func image(for app: MonitoredApp, state: BadgeState?) -> NSImage {
        let image = NSImage(size: NSSize(width: 24, height: 22), flipped: false) { rect in
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                NSWorkspace.shared.icon(forFile: url.path).draw(in: NSRect(x: 0, y: 1, width: 18, height: 18))
            } else {
                NSImage(systemSymbolName: "app.dashed", accessibilityDescription: app.name)?
                    .draw(in: NSRect(x: 0, y: 1, width: 18, height: 18))
            }
            if case .badge(let text) = state {
                let badgeColor: NSColor = self.color == "Blue" ? .systemBlue : self.color == "Orange" ? .systemOrange : .systemRed
                badgeColor.setFill()
                let shown = self.style == "Dot" ? "" : text
                let font = NSFont.boldSystemFont(ofSize: 9)
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
                let textSize = (shown as NSString).size(withAttributes: attributes)
                let width = min(max(textSize.width + 6, 10), 20)
                let badge = NSRect(x: rect.maxX - width, y: 9, width: width, height: 13)
                NSBezierPath(roundedRect: badge, xRadius: 6.5, yRadius: 6.5).fill()
                if !shown.isEmpty {
                    let shortened = textSize.width > 14 ? "…" : shown
                    let size = (shortened as NSString).size(withAttributes: attributes)
                    (shortened as NSString).draw(at: NSPoint(x: badge.midX - size.width / 2, y: badge.midY - size.height / 2), withAttributes: attributes)
                }
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Notifier").font(.title)
            Text("App icons appear only when their Dock badge is present.").foregroundColor(.secondary)
            if !model.trusted {
                Text("Access to the Dock is required. Grant permission only if you trust this app.")
                Button("Grant Accessibility Access") { model.requestPermission() }
            }
            ForEach(MonitoredApp.all) { app in
                HStack {
                    Toggle(app.name, isOn: Binding(
                        get: { model.enabled.contains(app.id) },
                        set: { model.setEnabled(app.id, $0) }
                    ))
                    Spacer()
                    Text(model.states[app.id]?.description ?? (model.enabled.contains(app.id) ? "Checking…" : "Disabled"))
                        .foregroundColor(.secondary)
                }
            }
            Divider()
            Picker("Show Notifier in", selection: Binding(
                get: { model.iconLocation },
                set: { model.setIconLocation($0) }
            )) {
                ForEach(IconLocation.allCases) { location in
                    Text(location.rawValue).tag(location)
                }
            }
            if model.iconLocation == .hidden {
                Text("To reopen settings or quit, open Notifier again from Finder.")
                    .font(.caption).foregroundColor(.secondary)
            }
            HStack {
                Picker("Badge color", selection: $model.color) {
                    ForEach(["Red", "Blue", "Orange"], id: \.self) { Text($0) }
                }
                Picker("Style", selection: $model.style) {
                    ForEach(["Number", "Dot"], id: \.self) { Text($0) }
                }
            }
            Toggle("Launch at login", isOn: Binding(
                get: { model.loginStatus == .enabled || model.loginStatus == .requiresApproval },
                set: { model.setLogin($0) }
            ))
            if !model.message.isEmpty {
                Text(model.message).font(.caption).foregroundColor(.secondary)
            }
            Text("Badge errors are shown above. Apps must appear in the Dock.")
                .font(.caption).foregroundColor(.secondary)
            HStack {
                Spacer()
                Button("Quit Notifier") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var statusItem: NSStatusItem!
    private var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        model = AppModel()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "bell.badge", accessibilityDescription: "Notifier settings")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(showSettings)
        model.onHealthChanged = { [weak self] hasIssue in
            let symbol = hasIssue ? "exclamationmark.triangle" : "bell"
            self?.statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Notifier settings")
            self?.statusItem.button?.toolTip = hasIssue ? "Notifier: some badges are unavailable" : "Notifier settings"
        }
        let controller = NSHostingController(rootView: SettingsView(model: model))
        window = NSWindow(contentViewController: controller)
        window.title = "Notifier Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        configureMenu()
        model.onLocationChanged = { [weak self] location in
            self?.applyLocation(location) ?? false
        }
        if !applyLocation(model.iconLocation) {
            model.setIconLocation(.menuBar)
            model.message = "Could not show Notifier in the Dock; using the menu bar instead."
        }
        showSettings()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    private func applyLocation(_ location: IconLocation) -> Bool {
        let policy: NSApplication.ActivationPolicy = location.showsDock ? .regular : .accessory
        guard NSApp.activationPolicy() == policy || NSApp.setActivationPolicy(policy) else {
            return false
        }
        statusItem.isVisible = location.showsMenuBar
        return true
    }

    private func configureMenu() {
        let mainMenu = NSMenu()
        let applicationItem = NSMenuItem()
        mainMenu.addItem(applicationItem)
        let applicationMenu = NSMenu()
        applicationMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        applicationMenu.addItem(.separator())
        applicationMenu.addItem(withTitle: "Quit Notifier", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        applicationItem.submenu = applicationMenu
        NSApp.mainMenu = mainMenu
    }

    @objc private func showSettings() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
