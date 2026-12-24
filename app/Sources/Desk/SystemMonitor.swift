import Foundation
import Combine
import IOKit.ps

/// 「电脑状态」积木能显示的条目；没有数据的（台式机没电池）自动不显示。
enum SystemItem: String, Codable, CaseIterable, Identifiable {
    case cpu, memory, network, disk, battery
    var id: String { rawValue }
    static let standard: [Self] = [.cpu, .memory, .network, .disk]
}

/// 这台电脑本身：芯片、核数、内存大小，写在铭牌和图例里。
struct SystemInfo: Equatable {
    var chip: String?
    var cores: Int
    var memoryGB: Int

    static let example = SystemInfo(chip: "M5 Pro", cores: 14, memoryGB: 48)
    static let current = SystemInfo(chip: chipName(), cores: ProcessInfo.processInfo.processorCount,
                                    memoryGB: Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824).rounded()))

    /// 「Apple M4 Max」写成「M4 Max」；「Intel(R) Core(TM) i7-9750H CPU…」写成「Intel i7」。
    static func shortChip(_ brand: String) -> String? {
        if brand.hasPrefix("Apple ") { return String(brand.dropFirst(6)) }
        guard brand.contains("Intel") else { return nil }
        if let r = brand.range(of: #"\bi[3579]\b"#, options: .regularExpression) { return "Intel " + brand[r] }
        return brand.contains("Xeon") ? "Xeon" : "Intel"
    }
    private static func chipName() -> String? {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var raw = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &raw, &size, nil, 0) == 0 else { return nil }
        return shortChip(String(cString: raw))
    }
}

struct SystemSample: Equatable {
    var cpu: Double?            // 0...1
    var memory: Double?         // 0...1，和「活动监视器」的已使用内存同口径
    var down: Double?           // 字节/秒
    var up: Double?
    var diskUsed: Double?       // 0...1
    var diskFree: Int64?
    var battery: Double?        // 0...1
    var charging = false

    func has(_ item: SystemItem) -> Bool {
        switch item {
        case .cpu: cpu != nil
        case .memory: memory != nil
        case .network: down != nil
        case .disk: diskFree != nil
        case .battery: battery != nil
        }
    }

    /// 工作台、积木盒和固定图用的示例。
    static let example = SystemSample(cpu: 0.23, memory: 0.61, down: 1_240_000, up: 86_000,
                                      diskUsed: 0.58, diskFree: 418_000_000_000, battery: 0.82, charging: true)
}

/// 纯计算：计数器相减、网速写法。单独放出来好测。
enum SystemMath {
    /// 32 位滴答计数会绕回，用溢出减。总数没动时返回 nil。
    static func load(busy: UInt32, idle: UInt32, lastBusy: UInt32, lastIdle: UInt32) -> Double? {
        let b = Double(busy &- lastBusy), i = Double(idle &- lastIdle)
        return b + i > 0 ? b / (b + i) : nil
    }

    /// 网卡重连后计数会归零：那一次算不出速度，等下一次。
    static func rate(_ now: UInt64, last: UInt64, seconds: Double) -> Double? {
        now >= last && seconds > 0.2 ? Double(now - last) / seconds : nil
    }

    /// 「1.2 MB」「86 KB」：副屏上一眼看清，最多一位小数。
    static func bytes(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else { return "0\u{00A0}KB" }
        let units = ["KB", "MB", "GB", "TB"]
        var v = value / 1000, i = 0
        while v >= 999.5, i < units.count - 1 { v /= 1000; i += 1 }
        return (i > 0 && v < 9.95 ? String(format: "%.1f", v) : String(Int(v.rounded()))) + "\u{00A0}" + units[i]
    }
}

/// 读一次系统数字。只用公开的系统调用，不要任何授权；只在自己的队列上用。
private final class SystemProbe: @unchecked Sendable {
    private let host = mach_host_self()
    private var ticks: (busy: UInt32, idle: UInt32)?
    private var traffic: (down: UInt64, up: UInt64, at: TimeInterval)?
    private var disk: (used: Double, free: Int64, at: TimeInterval)?

    func read() -> SystemSample {
        var s = SystemSample()
        s.cpu = cpu()
        s.memory = memory()
        if let rate = network() { s.down = rate.down; s.up = rate.up }
        if let d = storage() { s.diskUsed = d.used; s.diskFree = d.free }
        if let b = power() { s.battery = b.level; s.charging = b.charging }
        return s
    }

    private func cpu() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard ok == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks       // user, system, idle, nice
        let now = (busy: t.0 &+ t.1 &+ t.3, idle: t.2)
        defer { ticks = now }
        guard let last = ticks else { return nil }
        return SystemMath.load(busy: now.busy, idle: now.idle, lastBusy: last.busy, lastIdle: last.idle)
    }

    private func memory() -> Double? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
        }
        var page: vm_size_t = 0
        guard ok == KERN_SUCCESS, host_page_size(host, &page) == KERN_SUCCESS else { return nil }
        let app = UInt64(info.internal_page_count) - min(UInt64(info.internal_page_count), UInt64(info.purgeable_count))
        let used = (app + UInt64(info.wire_count) + UInt64(info.compressor_page_count)) * UInt64(page)
        return min(1, Double(used) / Double(ProcessInfo.processInfo.physicalMemory))
    }

    /// 只加实体网卡（en 开头：无线、有线、雷雳）；代理和虚拟网卡的流量最后也走它们，不重复算。
    private func network() -> (down: Double, up: Double)? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, 6, nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, 6, &buffer, &length, nil, 0) == 0 else { return nil }
        var down: UInt64 = 0, up: UInt64 = 0
        buffer.withUnsafeBytes { raw in
            var at = 0
            while at + MemoryLayout<if_msghdr>.size <= length {
                let size = Int(raw.loadUnaligned(fromByteOffset: at, as: UInt16.self))
                guard size > 0 else { break }
                defer { at += size }
                guard raw.loadUnaligned(fromByteOffset: at + 3, as: UInt8.self) == UInt8(RTM_IFINFO2),
                      at + MemoryLayout<if_msghdr2>.size <= length else { continue }
                let m = raw.loadUnaligned(fromByteOffset: at, as: if_msghdr2.self)
                var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                guard if_indextoname(UInt32(m.ifm_index), &name) != nil, String(cString: name).hasPrefix("en") else { continue }
                down += m.ifm_data.ifi_ibytes
                up += m.ifm_data.ifi_obytes
            }
        }
        let now = ProcessInfo.processInfo.systemUptime
        defer { traffic = (down, up, now) }
        guard let last = traffic,
              let d = SystemMath.rate(down, last: last.down, seconds: now - last.at),
              let u = SystemMath.rate(up, last: last.up, seconds: now - last.at) else { return nil }
        return (d, u)
    }

    /// 磁盘变得慢，问一次也贵，一分钟问一次。
    private func storage() -> (used: Double, free: Int64)? {
        let now = ProcessInfo.processInfo.systemUptime
        if let disk, now - disk.at < 60 { return (disk.used, disk.free) }
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: keys),
              let total = v.volumeTotalCapacity, total > 0, let free = v.volumeAvailableCapacityForImportantUsage else { return nil }
        let used = min(1, max(0, 1 - Double(free) / Double(total)))
        disk = (used, free, now)
        return (used, free)
    }

    private func power() -> (level: Double, charging: Bool)? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let now = d[kIOPSCurrentCapacityKey] as? Int, let full = d[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return (min(1, Double(now) / Double(full)), d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}

/// 副屏上有「电脑状态」积木时每 3 秒读一次；没有就停，不占资源。
@MainActor final class SystemMonitor: ObservableObject {
    static let shared = SystemMonitor()
    static let interval: TimeInterval = 3

    @Published private(set) var sample = SystemSample()
    /// 副屏在不在。拔掉时页面只是藏着，不会收到消失回调。
    var onScreen = true { didSet { if onScreen != oldValue { sync() } } }
    private var viewers = 0
    private var timer: Timer?
    var isRunning: Bool { timer != nil }
    private let queue = DispatchQueue(label: "reverie.system-monitor", qos: .utility)
    private let probe = SystemProbe()

    func appear() { viewers += 1; sync() }
    func disappear() { viewers = max(0, viewers - 1); sync() }

    private func sync() {
        guard viewers > 0, onScreen else { timer?.invalidate(); timer = nil; return }
        guard timer == nil else { return }
        read()
        // 处理器和网速要前后两次相减：第一次很快补一拍，不用空等 3 秒。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in if self?.timer != nil { self?.read() } }
        let t = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.read() } }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func read() {
        let probe = probe
        queue.async { [weak self] in
            let next = probe.read()
            DispatchQueue.main.async { if self?.sample != next { self?.sample = next } }
        }
    }
}
