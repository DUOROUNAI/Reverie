import AppKit
import Carbon
import ServiceManagement

/// 单实例：在 Application Support 下的锁文件上加 flock，拿不到就说明已有实例在跑。
/// 进程崩溃时内核自动释放锁，新进程能重新拿到。
enum SingleInstance {
    private static var fd: Int32 = -1
    static func acquire() -> Bool {
        let dir = NSHomeDirectory() + "/Library/Application Support/Reverie"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        fd = open(dir + "/instance.lock", O_CREAT | O_RDWR, 0o644)
        guard fd >= 0 else { return true }      // 锁文件打不开时不阻止启动
        return flock(fd, LOCK_EX | LOCK_NB) == 0
    }
}

/// 全局翻页快捷键修饰键组合：默认 ⌥，也可换双修饰键避免与编辑器移代码行冲突。
enum HotKeyModifier: String, CaseIterable, Identifiable {
    case option, controlOption, commandOption, commandShift
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .option: return "⌥"
        case .controlOption: return "⌃⌥"
        case .commandOption: return "⌘⌥"
        case .commandShift: return "⌘⇧"
        }
    }
    var carbon: UInt32 {
        switch self {
        case .option: return UInt32(optionKey)
        case .controlOption: return UInt32(controlKey | optionKey)
        case .commandOption: return UInt32(cmdKey | optionKey)
        case .commandShift: return UInt32(cmdKey | shiftKey)
        }
    }
}

/// 全局翻页快捷键方向键组：上下或左右。
enum HotKeyKeys: String, CaseIterable, Identifiable {
    case upDown, leftRight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .upDown: return "↑ / ↓"
        case .leftRight: return "← / →"
        }
    }
    var previousSymbol: String { self == .upDown ? "↑" : "←" }
    var nextSymbol: String { self == .upDown ? "↓" : "→" }
    var previousKeyCode: UInt32 { UInt32(self == .upDown ? kVK_UpArrow : kVK_LeftArrow) }
    var nextKeyCode: UInt32 { UInt32(self == .upDown ? kVK_DownArrow : kVK_RightArrow) }
}

/// 全局快捷键（Carbon，不需要辅助功能权限）。
final class HotKey {
    private var ref: EventHotKeyRef?
    private static var handlers: [UInt32: (owner: ObjectIdentifier, action: () -> Void)] = [:]
    private static var installed = false
    private let id: UInt32

    convenience init?(key: UInt32, modifier: HotKeyModifier, id: UInt32, handler: @escaping () -> Void) {
        self.init(keyCode: key, modifiers: modifier.carbon, id: id, handler: handler)
    }

    private init?(keyCode: UInt32, modifiers: UInt32, id: UInt32, handler: @escaping () -> Void) {
        self.id = id
        if !Self.installed {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var hk = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                  MemoryLayout<EventHotKeyID>.size, nil, &hk)
                DispatchQueue.main.async { HotKey.handlers[hk.id]?.action() }
                return noErr
            }, 1, &spec, nil, nil)
            guard status == noErr else { return nil }
            Self.installed = true
        }
        let hkID = EventHotKeyID(signature: OSType(0x5256_5245), id: id)   // 'RVRE'
        guard RegisterEventHotKey(keyCode, modifiers, hkID, GetApplicationEventTarget(), 0, &ref) == noErr else { return nil }
        Self.handlers[id] = (ObjectIdentifier(self), handler)
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if Self.handlers[id]?.owner == ObjectIdentifier(self) { Self.handlers[id] = nil }
    }
}

/// 开机自启，按装法分两种：
/// scripts/install.sh 装的有 LaunchAgent com.local.reverie，关 = disable（当前进程不退出），开 = enable 并在未加载时 bootstrap；
/// 拖安装包装的没有这份清单，用系统的「登录项」（SMAppService），在 系统设置 → 通用 → 登录项 里也能看到和关掉。
enum Autostart {
    static let label = "com.local.reverie"
    static var domain: String { "gui/\(getuid())" }
    static var plist: String { NSHomeDirectory() + "/Library/LaunchAgents/\(label).plist" }

    @discardableResult
    private static func launchctl(_ args: [String]) -> (Int32, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        do { try p.run() } catch { return (-1, "") }
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        return (p.terminationStatus, out)
    }

    static var isLoaded: Bool { launchctl(["print", "\(domain)/\(label)"]).0 == 0 }
    static var isDisabled: Bool {
        let out = launchctl(["print-disabled", domain]).1
        return out.split(separator: "\n").contains { $0.contains("\"\(label)\"") && $0.contains("disabled") && !$0.contains("enabled") }
    }
    private static var usesAgent: Bool { FileManager.default.fileExists(atPath: plist) }
    /// 先拖安装包、后来又用脚本装的，两样可能都登记过：有一样会自启就算开着。
    static var isOn: Bool { SMAppService.mainApp.status == .enabled || (usesAgent && isLoaded && !isDisabled && !isBlocked) }

    /// 在「系统设置 → 登录项」里被关掉：登记还在，但系统登录时不会启动，只有用户自己能重新允许。
    static var isBlocked: Bool {
        if SMAppService.mainApp.status == .requiresApproval { return true }
        return usesAgent && !isDisabled && SMAppService.statusForLegacyPlist(at: URL(fileURLWithPath: plist)) == .requiresApproval
    }
    static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }

    static func set(_ on: Bool) {
        // 有 LaunchAgent 时只留它一份，登录项里的那份顺手撤掉；关的时候两份都关（等批准的也撤）。
        let item = SMAppService.mainApp
        // 登记还在、只是被系统关着：再登记一次也没用，直接带用户去打开。
        if on, !usesAgent, item.status == .requiresApproval { return openSystemSettings() }
        do {
            if on, !usesAgent {
                if item.status != .enabled { try item.register() }
            } else if item.status == .enabled || item.status == .requiresApproval {
                try item.unregister()
            }
        } catch {
            NSLog("登录项设置失败：\(error.localizedDescription)")
            if on { return }     // 旧的那份没撤掉就不再登记新的，免得两份都自启
        }
        defer { if on, isBlocked { openSystemSettings() } }
        guard usesAgent else { return }
        if on {
            launchctl(["enable", "\(domain)/\(label)"])
            // 已经手动在跑时 bootstrap 会再拉起一个实例，它拿不到锁会自己退出。
            if !isLoaded { launchctl(["bootstrap", domain, plist]) }
        } else {
            launchctl(["disable", "\(domain)/\(label)"])
        }
    }
}
