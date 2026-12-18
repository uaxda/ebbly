// Ebbly: a menu bar app that lists running apps and quits them one by one, by automatic
// group, or all at once. Memory is summed over each app and its helper processes.

import AppKit
import Darwin
import SwiftUI

// MARK: - Model

struct RunningApp: Identifiable {
    var id: pid_t { pid }
    let pid: pid_t
    let name: String
    let bundleID: String
    let icon: NSImage
    let memoryBytes: UInt64
    let category: AutoCategory
    let hasWindows: Bool
    let app: NSRunningApplication
}

/// Automatic group: known bundle IDs first, then the app's own LSApplicationCategoryType.
/// (Known IDs win because e.g. Safari and Teams declare themselves "productivity".)
enum AutoCategory: String, CaseIterable, Identifiable {
    case development, browser, communication, office, media, utilities, other
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .development: "hammer.fill"
        case .browser: "globe"
        case .communication: "bubble.left.and.bubble.right.fill"
        case .office: "doc.text.fill"
        case .media: "play.rectangle.fill"
        case .utilities: "wrench.and.screwdriver.fill"
        case .other: "square.grid.2x2.fill"
        }
    }

    var color: Color {
        switch self {
        case .development: .indigo
        case .browser: .blue
        case .communication: .green
        case .office: .orange
        case .media: .pink
        case .utilities: .gray
        case .other: .teal
        }
    }

    private static let known: [String: AutoCategory] = [
        "com.apple.Safari": .browser, "com.google.Chrome": .browser, "org.mozilla.firefox": .browser,
        "company.thebrowser.Browser": .browser, "com.microsoft.edgemac": .browser,
        "com.brave.Browser": .browser, "com.operasoftware.Opera": .browser,
        "com.microsoft.teams2": .communication, "com.microsoft.Outlook": .communication, "com.apple.mail": .communication,
        "com.tinyspeck.slackmacgap": .communication, "us.zoom.xos": .communication, "com.hnc.Discord": .communication,
        "ru.keepcoder.Telegram": .communication, "net.whatsapp.WhatsApp": .communication,
        "com.apple.Terminal": .development, "com.googlecode.iterm2": .development,
        "com.microsoft.VSCode": .development, "com.apple.dt.Xcode": .development,
        "com.apple.Console": .development, "com.apple.ActivityMonitor": .development,
        "com.apple.ScriptEditor2": .development,
    ]

    static func of(bundleID: String, url: URL?) -> AutoCategory {
        if let hit = known[bundleID] { return hit }
        if bundleID.hasPrefix("com.google.Chrome") { return .browser }
        if bundleID.hasPrefix("com.jetbrains.") { return .development }
        let raw = url.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String } ?? ""
        let kind = raw.replacingOccurrences(of: "public.app-category.", with: "")
        switch kind {
        case "developer-tools": return .development
        case "social-networking": return .communication
        case "productivity", "business", "education", "reference", "finance": return .office
        case "music", "video", "photography", "entertainment", "games": return .media
        case let k where k.hasSuffix("-games"): return .media
        case "utilities": return .utilities
        default: return .other
        }
    }
}

func formatBytes(_ bytes: UInt64) -> String {
    let mb = Double(bytes) / 1_048_576
    if mb >= 1024 { return String(format: "%.1f GB", mb / 1024) }
    return String(format: "%.0f MB", mb)
}

func totalMemory(_ apps: [RunningApp]) -> UInt64 {
    apps.reduce(0) { $0 + $1.memoryBytes }
}

// MARK: - State

final class Store: ObservableObject {
    @Published var apps: [RunningApp] = []
    @Published var selected: Set<String> = []
    @Published var protected: Set<String> {
        didSet { UserDefaults.standard.set(Array(protected), forKey: "protected") }
    }
    @Published var memUsed: UInt64 = 0
    @Published var memTotal: UInt64 = ProcessInfo.processInfo.physicalMemory
    @Published var quitting: Set<pid_t> = []

    private var timer: Timer?
    private let selfID = Bundle.main.bundleIdentifier ?? "io.github.uaxda.ebbly"
    /// System apps that cannot be quit or relaunch immediately.
    private let neverQuit: Set<String> = ["com.apple.finder"]

    init() {
        protected = Set(UserDefaults.standard.stringArray(forKey: "protected")
            ?? ["com.anthropic.claudefordesktop", "com.apple.Terminal"])
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        }
        refresh()
    }

    func startLive() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func stopLive() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        let table = SystemInfo.processTable()
        var children: [pid_t: [pid_t]] = [:]
        for (pid, entry) in table { children[entry.ppid, default: []].append(pid) }
        let windowed = SystemInfo.pidsWithWindows()

        apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .compactMap { app -> RunningApp? in
                guard let id = app.bundleIdentifier, id != selfID, !neverQuit.contains(id) else { return nil }
                return RunningApp(
                    pid: app.processIdentifier,
                    name: (app.localizedName ?? id).trimmingCharacters(in: .whitespaces.union(.init(charactersIn: "\u{200E}\u{200F}"))),
                    bundleID: id,
                    icon: app.icon ?? NSImage(),
                    memoryBytes: SystemInfo.treeMemory(root: app.processIdentifier, table: table, children: children),
                    category: AutoCategory.of(bundleID: id, url: app.bundleURL),
                    hasWindows: windowed.contains(app.processIdentifier),
                    app: app)
            }
            .sorted { $0.memoryBytes > $1.memoryBytes }

        selected.formIntersection(Set(apps.map(\.bundleID)))
        quitting.formIntersection(Set(apps.map(\.pid)))
        (memUsed, memTotal) = SystemInfo.memory()
    }

    func quit(_ targets: [RunningApp], force: Bool = false) {
        for target in targets {
            quitting.insert(target.pid)
            _ = force ? target.app.forceTerminate() : target.app.terminate()
        }
        selected.subtract(targets.map(\.bundleID))
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.refresh() }
    }

    func quitSelected() {
        quit(apps.filter { selected.contains($0.bundleID) })
    }

    func toggleProtected(_ id: String) {
        if protected.contains(id) { protected.remove(id) } else { protected.insert(id) }
    }

    func toggleSelected(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    var quitAllTargets: [RunningApp] { apps.filter { !protected.contains($0.bundleID) } }

    /// Automatic groups never include locked apps.
    func autoTargets(_ category: AutoCategory) -> [RunningApp] {
        quitAllTargets.filter { $0.category == category }
    }

    var windowlessTargets: [RunningApp] { quitAllTargets.filter { !$0.hasWindows } }

    /// Categories with running apps, largest total memory first.
    var presentCategories: [AutoCategory] {
        let totals = Dictionary(grouping: apps, by: \.category).mapValues(totalMemory)
        return totals.keys.sorted { totals[$0]! > totals[$1]! }
    }
}

// MARK: - System metrics

enum SystemInfo {
    /// pid -> (parent pid, physical memory footprint)
    static func processTable() -> [pid_t: (ppid: pid_t, bytes: UInt64)] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [:] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var table: [pid_t: (pid_t, UInt64)] = [:]
        for pid in pids.prefix(Int(max(filled, 0))) where pid > 0 {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout<proc_bsdinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { continue }
            var usage = rusage_info_v4()
            let ok = withUnsafeMutablePointer(to: &usage) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            table[pid] = (pid_t(info.pbi_ppid), ok == 0 ? usage.ri_phys_footprint : 0)
        }
        return table
    }

    /// Total memory of a process and all its descendants (e.g. Chrome/Electron helpers).
    static func treeMemory(root: pid_t, table: [pid_t: (ppid: pid_t, bytes: UInt64)],
                           children: [pid_t: [pid_t]]) -> UInt64 {
        var total: UInt64 = 0
        var stack = [root]
        var seen = Set<pid_t>()
        while let pid = stack.popLast() {
            guard seen.insert(pid).inserted else { continue }
            total += table[pid]?.bytes ?? 0
            stack.append(contentsOf: children[pid] ?? [])
        }
        return total
    }

    /// Processes with a normal (layer 0) window, including minimized ones and other Spaces.
    /// Window titles are not read, so no Screen Recording permission is needed.
    static func pidsWithWindows() -> Set<pid_t> {
        guard let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return [] }
        var result = Set<pid_t>()
        for window in list {
            guard (window[kCGWindowLayer as String] as? Int) == 0,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
                  (bounds["Height"] ?? 0) >= 50, (bounds["Width"] ?? 0) >= 50
            else { continue }
            result.insert(pid)
        }
        return result
    }

    /// (used, total) bytes: active + wired + compressed pages.
    static func memory() -> (used: UInt64, total: UInt64) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, total) }
        let page = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count) + UInt64(stats.wire_count)
            + UInt64(stats.compressor_page_count)) * page
        return (min(used, total), total)
    }
}


