import Foundation
import AppKit
import Combine

/// 一块计时积木的状态。只存「到几点结束」和「还剩多少」，任何时刻都能算出剩余，不靠每秒减一。
struct FocusClock: Equatable {
    enum Phase: Equatable { case ready, running, paused, done }

    private(set) var total: TimeInterval
    private(set) var left: TimeInterval
    private(set) var endsAt: Date?

    init(minutes: Int) {
        total = TimeInterval(Self.clamp(minutes) * 60)
        left = total
    }

    static func clamp(_ minutes: Int) -> Int { min(180, max(1, minutes)) }

    func remaining(_ now: Date) -> TimeInterval { endsAt.map { max(0, $0.timeIntervalSince(now)) } ?? left }
    func fraction(_ now: Date) -> Double { total > 0 ? min(1, remaining(now) / total) : 0 }
    func phase(_ now: Date) -> Phase {
        if let endsAt { return endsAt <= now ? .done : .running }
        return left < total ? .paused : .ready
    }

    /// 主按钮：准备 → 开始，走着 → 暂停，暂停 → 继续，到点 → 重新来一轮。
    mutating func press(_ now: Date) {
        switch phase(now) {
        case .running: left = remaining(now); endsAt = nil
        case .ready, .paused: endsAt = now.addingTimeInterval(left)
        case .done: reset(); endsAt = now.addingTimeInterval(left)
        }
    }
    mutating func reset() { left = total; endsAt = nil }

    /// 在工作台改了时长：没开始或已到点的立刻换，走着、暂停着的这一轮不动。
    mutating func use(minutes: Int, now: Date) {
        let next = TimeInterval(Self.clamp(minutes) * 60)
        guard next != total, [.ready, .done].contains(phase(now)) else { return }
        total = next
        reset()
    }

    /// 「24:59」；一小时以上「1:05:00」。向上取整，刚开始显示满数，走到 0 才是 0:00。
    static func text(_ seconds: TimeInterval) -> String {
        let s = Int(max(0, seconds).rounded(.up))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// 每块计时积木各走各的，翻页不影响；到点响一声系统提示音。
@MainActor final class FocusTimers: ObservableObject {
    static let shared = FocusTimers()
    @Published private var states: [String: FocusClock] = [:]
    private var alarms: [String: Timer] = [:]
    private var picked: [String: (base: Int, minutes: Int)] = [:]

    func state(_ id: String, minutes: Int, now: Date = Date()) -> FocusClock {
        // 副屏上点选的时长先用；工作台里改了时长就以工作台为准。
        // 改过一次，副屏那次点选就作废，工作台再改回原来的数也不会冒出来。
        if let old = picked[id], old.base != minutes { picked[id] = nil }
        let wanted = picked[id]?.minutes ?? minutes
        var s = states[id] ?? FocusClock(minutes: wanted)
        s.use(minutes: wanted, now: now)
        return s
    }

    /// 在副屏上换这一轮的时长；走着、暂停着的不动。
    func pick(_ id: String, _ choice: Int, minutes: Int) {
        guard [.ready, .done].contains(state(id, minutes: minutes).phase(Date())) else { return }
        picked[id] = (minutes, choice)
        states[id] = state(id, minutes: minutes)
        arm(id, sound: false)
    }

    func press(_ id: String, minutes: Int, sound: Bool) {
        let now = Date()
        var s = state(id, minutes: minutes, now: now)
        s.press(now)
        states[id] = s
        arm(id, sound: sound)
    }

    func reset(_ id: String, minutes: Int) {
        var s = state(id, minutes: minutes)
        s.reset()
        states[id] = s
        arm(id, sound: false)
    }

    private func arm(_ id: String, sound: Bool) {
        alarms.removeValue(forKey: id)?.invalidate()
        guard let end = states[id]?.endsAt else { return }
        let t = Timer(fire: end, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.alarms[id] = nil
                self?.objectWillChange.send()       // 到点那一刻立刻换成「时间到」
                if sound { NSSound(named: "Glass")?.play() }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        alarms[id] = t
    }
}
