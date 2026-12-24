import Foundation
import AppKit
import Combine

/// 比较版本号：只认「1.2.3」（可带 v），别的写法一律不当新版本。
enum ReleaseVersion {
    static func parts(_ text: String) -> [Int]? {
        let raw = text.hasPrefix("v") ? String(text.dropFirst()) : text
        let p = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(p.count) else { return nil }
        let n = p.compactMap { $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) ? Int($0) : nil }
        return n.count == p.count ? n + Array(repeating: 0, count: 3 - n.count) : nil
    }
    static func isNewer(_ remote: String, than local: String) -> Bool {
        guard let r = parts(remote), let l = parts(local) else { return false }
        return l.lexicographicallyPrecedes(r)
    }
}

/// 用安装包装的人不会自己去看 GitHub：每天问一次有没有新版本，有就在菜单栏和设置里提一句。
/// 只读公开的发布信息，不带任何个人数据，不自动下载安装。
@MainActor final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    enum State: Equatable { case idle, checking, latest, newer(String), failed }

    static let endpoint = URL(string: "https://api.github.com/repos/Rurutia-Artemis/Reverie/releases/latest")!
    static let page = URL(string: "https://github.com/Rurutia-Artemis/Reverie/releases/latest")!
    static let interval: TimeInterval = 24 * 3600
    nonisolated static var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    @Published private(set) var state = State.idle
    var newVersion: String? { if case .newer(let v) = state { v } else { nil } }
    private var timer: Timer?
    private var automatic: Task<Void, Never>?
    private let fetch: (URL) async throws -> Data

    init(fetch: @escaping (URL) async throws -> Data = WeatherAPI.get) { self.fetch = fetch }

    /// 自动检查的开关。打开后先等一分钟再查，不和启动抢资源；以后每天一次。
    func setAutomatic(_ on: Bool) {
        timer?.invalidate(); timer = nil
        automatic?.cancel(); automatic = nil
        guard on else { return }
        let t = Timer(fire: Date().addingTimeInterval(60), interval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.automatic = self?.check(quiet: true) }
        }
        t.tolerance = 600
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// 自动检查失败不打扰，保留上次结果；手动点的才显示失败。
    @discardableResult func check(quiet: Bool = false, local: String = UpdateChecker.current) -> Task<Void, Never>? {
        guard state != .checking else { return nil }
        let before = state
        state = .checking
        let fetch = fetch
        return Task { [weak self] in
            if Task.isCancelled { self?.state = before; return }     // 刚触发就被关掉：不发请求
            struct Release: Decodable { let tag_name: String; let draft: Bool?; let prerelease: Bool? }
            let release = try? JSONDecoder().decode(Release.self, from: await fetch(Self.endpoint))
            guard let self else { return }
            if Task.isCancelled { self.state = before; return }
            if let release, release.draft != true, release.prerelease != true, ReleaseVersion.parts(release.tag_name) != nil {
                let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
                self.state = ReleaseVersion.isNewer(version, than: local) ? .newer(version) : .latest
            } else {
                self.state = quiet ? before : .failed
            }
        }
    }

    func openPage() { NSWorkspace.shared.open(Self.page) }
}
