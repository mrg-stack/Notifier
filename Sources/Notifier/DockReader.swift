import AppKit
import ApplicationServices

struct MonitoredApp: Identifiable {
    let id: String
    let name: String
    let dockTitles: [String]

    static let all: [MonitoredApp] = [
        .init(id: "com.apple.mail", name: "Mail", dockTitles: ["Mail"]),
        .init(id: "com.apple.MobileSMS", name: "Messages", dockTitles: ["Messages"]),
        .init(id: "com.microsoft.Outlook", name: "Outlook", dockTitles: ["Microsoft Outlook", "Outlook"]),
        .init(id: "org.whispersystems.signal-desktop", name: "Signal", dockTitles: ["Signal"])
    ]
}

enum BadgeState: Equatable {
    case badge(String)
    case clear
    case unavailable(String)

    var hasBadge: Bool {
        if case .badge = self { return true }
        return false
    }

    var description: String {
        switch self {
        case .badge(let text): return "Badge: \(text)"
        case .clear: return "No badge"
        case .unavailable(let reason): return reason
        }
    }
}

enum DockReader {
    static func read(apps: [MonitoredApp]) -> [String: BadgeState] {
        guard AXIsProcessTrusted() else {
            return failure(apps, "Permission required")
        }
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return failure(apps, "Dock unavailable")
        }

        let root = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 1)
        var matches: [String: BadgeState] = [:]
        var queue = [root]
        var index = 0
        while index < queue.count && index < 1000 {
            let element = queue[index]
            index += 1
            var titleValue: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &titleValue) == .success,
               let title = titleValue as? String {
                for app in apps where app.dockTitles.contains(title) {
                    var value: CFTypeRef?
                    let result = AXUIElementCopyAttributeValue(element, "AXStatusLabel" as CFString, &value)
                    switch result {
                    case .success:
                        if let text = value as? String {
                            matches[app.id] = text.isEmpty ? .clear : .badge(text)
                        } else {
                            matches[app.id] = .unavailable("Unexpected badge format")
                        }
                    case .noValue:
                        matches[app.id] = .clear
                    case .attributeUnsupported:
                        matches[app.id] = .unavailable("Dock badge not exposed")
                    default:
                        matches[app.id] = .unavailable("Dock read failed (\(result.rawValue))")
                    }
                }
            }
            var childrenValue: CFTypeRef?
            let childrenResult = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue)
            if let children = childrenValue as? [AXUIElement], childrenResult == .success {
                queue.append(contentsOf: children)
            } else if index == 1 && childrenResult != .success {
                return failure(apps, "Cannot read Dock (\(childrenResult.rawValue))")
            }
        }
        for app in apps where matches[app.id] == nil {
            matches[app.id] = .unavailable("Not found in Dock")
        }
        return matches
    }

    private static func failure(_ apps: [MonitoredApp], _ message: String) -> [String: BadgeState] {
        Dictionary(uniqueKeysWithValues: apps.map { ($0.id, .unavailable(message)) })
    }
}
