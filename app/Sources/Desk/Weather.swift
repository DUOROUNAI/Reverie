import Foundation
import Combine
import CoreLocation

/// 用户选的城市。只存在本机设置里，不进版式，导出版式码不会带出去。坐标只留两位小数（约一公里）。
struct WeatherPlace: Codable, Equatable, Identifiable {
    let name: String
    let region: String
    let latitude: Double
    let longitude: Double
    var id: String { "\(latitude),\(longitude)" }

    init?(name: String, region: String, latitude: Double, longitude: Double) {
        guard !name.isEmpty, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.name = String(name.prefix(40))
        self.region = String(region.prefix(60))
        self.latitude = (latitude * 100).rounded() / 100
        self.longitude = (longitude * 100).rounded() / 100
    }
}

extension WeatherPlace {
    /// 存在本机的也按同样的规矩过一遍，不认范围外的坐标。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let place = WeatherPlace(name: try c.decode(String.self, forKey: .name), region: try c.decode(String.self, forKey: .region),
                                       latitude: try c.decode(Double.self, forKey: .latitude), longitude: try c.decode(Double.self, forKey: .longitude))
        else { throw DecodingError.dataCorruptedError(forKey: .latitude, in: c, debugDescription: "bad place") }
        self = place
    }
}

/// 天气大类：WMO 编号归成看得懂的几种。
enum WeatherSky: String {
    case clear, partly, cloudy, fog, drizzle, rain, snow, storm

    init(code: Int) {
        switch code {
        case 0: self = .clear
        case 1, 2: self = .partly
        case 45, 48: self = .fog
        case 51...57: self = .drizzle
        case 61...67, 80...82: self = .rain
        case 71...77, 85, 86: self = .snow
        case 95...99: self = .storm
        default: self = .cloudy
        }
    }

    var title: String {
        switch self {
        case .clear: L("晴", "Clear")
        case .partly: L("多云", "Partly cloudy")
        case .cloudy: L("阴", "Cloudy")
        case .fog: L("雾", "Fog")
        case .drizzle: L("小雨", "Drizzle")
        case .rain: L("雨", "Rain")
        case .snow: L("雪", "Snow")
        case .storm: L("雷雨", "Storm")
        }
    }

    func symbol(day: Bool = true) -> String {
        switch self {
        case .clear: day ? "sun.max.fill" : "moon.stars.fill"
        case .partly: day ? "cloud.sun.fill" : "cloud.moon.fill"
        case .cloudy: "cloud.fill"
        case .fog: "cloud.fog.fill"
        case .drizzle: "cloud.drizzle.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "cloud.snow.fill"
        case .storm: "cloud.bolt.rain.fill"
        }
    }
}

struct WeatherReport: Codable, Equatable {
    struct Day: Codable, Equatable {
        let date: String        // 当地日期 yyyy-MM-dd
        let code: Int
        let high: Double
        let low: Double
        var sky: WeatherSky { WeatherSky(code: code) }
        /// 「今天」「周四」；按当地日期算星期，和副屏时区无关。
        func label(today: String?) -> String {
            guard date != today else { return L("今天", "Today") }
            let p = date.split(separator: "-").compactMap { Int($0) }
            var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!
            guard p.count == 3, let d = c.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return "" }
            let i = c.component(.weekday, from: d) - 1
            return L(["周日", "周一", "周二", "周三", "周四", "周五", "周六"][i], ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][i])
        }
    }
    let place: WeatherPlace
    let fetchedAt: Date
    let temperature: Double
    let code: Int
    let isDay: Bool
    let days: [Day]
    var sky: WeatherSky { WeatherSky(code: code) }

    static let sane = -100.0...70.0
    var isSane: Bool { Self.sane.contains(temperature) && !days.isEmpty && days.allSatisfy { Self.sane.contains($0.high) && Self.sane.contains($0.low) } }

    /// 那座城市现在是哪一天；不知道时差（示例数据）就当第一格是今天。
    func today(_ now: Date) -> String? {
        guard let utcOffset, let zone = TimeZone(secondsFromGMT: utcOffset) else { return days.first?.date }
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone; f.dateFormat = "yyyy-MM-dd"
        return f.string(from: now)
    }
    /// 过了当地午夜、还没取到新数据时，昨天那格不再留着。
    func upcoming(_ now: Date) -> [Day] {
        guard let today = today(now) else { return days }
        return days.filter { $0.date >= today }
    }
    var utcOffset: Int?
    // 下面三项缺了就不画那一行；旧缓存里没有也读得出来。
    var feels: Double?
    var humidity: Int?          // 0...100
    var rainChance: Int?        // 今天的降水概率 0...100

    static let example = WeatherReport(place: WeatherPlace(name: L("海边", "Seaside"), region: "", latitude: 0, longitude: 0)!,
                                       fetchedAt: Date(timeIntervalSince1970: 1_790_298_000), temperature: 24, code: 1, isDay: true,
                                       days: [("2026-09-25", 1, 27, 20), ("2026-09-26", 0, 28, 20), ("2026-09-27", 61, 24, 19),
                                              ("2026-09-28", 3, 25, 18), ("2026-09-29", 0, 26, 18)].map { Day(date: $0.0, code: $0.1, high: $0.2, low: $0.3) },
                                       feels: 26, humidity: 64, rainChance: 10)
}

/// Open-Meteo 的请求和解析。不要密钥，只发城市坐标（或搜索的城市名）。
enum WeatherAPI {
    static let byteLimit = 256 * 1024
    enum Failure: Error { case badResponse }

    static func forecastURL(_ p: WeatherPlace) -> URL {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [.init(name: "latitude", value: String(p.latitude)), .init(name: "longitude", value: String(p.longitude)),
                        .init(name: "current", value: "temperature_2m,weather_code,is_day,apparent_temperature,relative_humidity_2m"),
                        .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
                        .init(name: "timezone", value: "auto"), .init(name: "forecast_days", value: "6")]
        return c.url!
    }

    static func searchURL(_ text: String, english: Bool) -> URL {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: String(text.prefix(60))), .init(name: "count", value: "20"),
                        .init(name: "language", value: english ? "en" : "zh"), .init(name: "format", value: "json")]
        return c.url!
    }

    static func report(from data: Data, place: WeatherPlace, now: Date) throws -> WeatherReport {
        struct Body: Decodable {
            struct Current: Decodable { let temperature_2m: Double; let weather_code: Int; let is_day: Int
                let apparent_temperature: Double?; let relative_humidity_2m: Double? }
            struct Daily: Decodable { let time: [String]; let weather_code: [Int?]; let temperature_2m_max: [Double?]; let temperature_2m_min: [Double?]
                let precipitation_probability_max: [Double?]? }
            let utc_offset_seconds: Int?
            let current: Current
            let daily: Daily
        }
        let b = try JSONDecoder().decode(Body.self, from: data)
        let d = b.daily
        let days = d.time.indices.compactMap { i -> WeatherReport.Day? in
            guard d.weather_code.indices.contains(i), d.temperature_2m_max.indices.contains(i), d.temperature_2m_min.indices.contains(i),
                  let code = d.weather_code[i], let high = d.temperature_2m_max[i], let low = d.temperature_2m_min[i],
                  WeatherReport.sane.contains(high), WeatherReport.sane.contains(low) else { return nil }
            return .init(date: d.time[i], code: code, high: high, low: low)
        }
        func percent(_ v: Double?) -> Int? { v.flatMap { (0...100).contains($0) ? Int($0.rounded()) : nil } }
        let report = WeatherReport(place: place, fetchedAt: now, temperature: b.current.temperature_2m, code: b.current.weather_code,
                             isDay: b.current.is_day == 1, days: days, utcOffset: b.utc_offset_seconds,
                             feels: b.current.apparent_temperature.flatMap { WeatherReport.sane.contains($0) ? $0 : nil },
                             humidity: percent(b.current.relative_humidity_2m), rainChance: percent(d.precipitation_probability_max?.first ?? nil))
        guard report.isSane else { throw Failure.badResponse }
        return report
    }

    static func places(from data: Data) throws -> [WeatherPlace] {
        struct Body: Decodable {
            struct Hit: Decodable { let name: String; let latitude: Double; let longitude: Double; let admin1: String?; let country: String?
                let population: Int?; let feature_code: String?
                /// 城市排在同名村子前面：先看人口，再看是不是行政驻地。
                var weight: Int { max(population ?? 0, feature_code?.hasPrefix("PPLA") == true || feature_code == "PPLC" ? 1 : 0) }
            }
            let results: [Hit]?
        }
        let hits = try JSONDecoder().decode(Body.self, from: data).results ?? []
        let ranked = hits.enumerated().sorted { ($1.element.weight, $0.offset) < ($0.element.weight, $1.offset) }.map(\.element)
        return ranked.compactMap { hit in
            let region = [hit.admin1, hit.country].compactMap { $0 }.filter { !$0.isEmpty && $0 != hit.name }.joined(separator: " · ")
            return WeatherPlace(name: hit.name, region: region, latitude: hit.latitude, longitude: hit.longitude)
        }
    }

    static func get(_ url: URL) async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpCookieStorage = nil
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= byteLimit else { throw Failure.badResponse }
        return data
    }

    /// 系统地名库认得中文写的外国城市（纽约、大阪），Open-Meteo 的地名库认得小地方，两边一起问再合并。都不需要定位授权。
    static func search(_ text: String) async throws -> [WeatherPlace] {
        let english = Lang.current == .en
        async let system = systemPlace(text, english: english)
        let hits: [WeatherPlace]?
        do { hits = try places(from: await get(searchURL(text, english: english))) } catch { hits = nil }
        let found = await system
        if hits == nil, found == nil { throw Failure.badResponse }
        return merge(system: found, hits: hits ?? [], query: text)
    }

    /// 系统那条和输入对得上就排第一，对不上（搜「昆山」给「昆明」）排最后；挨得很近的算同一个地方。
    static func merge(system: WeatherPlace?, hits: [WeatherPlace], query: String) -> [WeatherPlace] {
        guard let system else { return Array(hits.prefix(5)) }
        func near(_ a: WeatherPlace, _ b: WeatherPlace) -> Bool { abs(a.latitude - b.latitude) < 0.3 && abs(a.longitude - b.longitude) < 0.3 }
        let latin = query.allSatisfy(\.isASCII)
        let fits = latin || query.contains(system.name) || system.name.contains(query)
        let rest = hits.filter { !near($0, system) }
        return Array((fits ? [system] + rest : hits.contains { near($0, system) } ? hits : hits.prefix(4) + [system]).prefix(5))
    }

    private static func systemPlace(_ text: String, english: Bool) async -> WeatherPlace? {
        let locale = Locale(identifier: english ? "en_US" : "zh_CN")
        guard let p = try? await CLGeocoder().geocodeAddressString(text, in: nil, preferredLocale: locale).first,
              let at = p.location?.coordinate, let name = p.locality ?? p.name else { return nil }
        let region = [p.administrativeArea, p.country].compactMap { $0 }.filter { !$0.isEmpty && $0 != name }.joined(separator: " · ")
        return WeatherPlace(name: name, region: region, latitude: at.latitude, longitude: at.longitude)
    }
}

/// 华氏还是摄氏跟系统地区走。
enum WeatherText {
    static func degrees(_ celsius: Double, fahrenheit: Bool = Locale.current.measurementSystem == .us) -> String {
        guard celsius.isFinite, abs(celsius) < 1000 else { return "–" }
        let v = Int((fahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded())
        return "\(v)°"
    }
}

/// 副屏上有天气积木、且选了城市时才联网：半小时取一次，失败五分钟后再试，旧数据先留着。
@MainActor final class WeatherStore: ObservableObject {
    static let shared = WeatherStore()
    static let fresh: TimeInterval = 30 * 60
    static let retry: TimeInterval = 5 * 60
    /// 超过这么久还没更新成功，就在积木上写出来。
    static let stale: TimeInterval = 3 * 3600

    @Published private(set) var place: WeatherPlace?
    @Published private(set) var report: WeatherReport?
    /// 副屏在不在。拔掉时页面只是藏着，不会收到消失回调。
    var onScreen = true { didSet { if onScreen != oldValue { sync() } } }
    private var viewers = 0
    private var timer: Timer?
    var isRunning: Bool { timer != nil }
    private var triedAt = Date.distantPast
    private var task: Task<Void, Never>?
    private let defaults: UserDefaults
    private let fetch: (URL) async throws -> Data
    private static let cacheKey = "weatherReport"

    init(defaults: UserDefaults = .standard, fetch: @escaping (URL) async throws -> Data = WeatherAPI.get) {
        self.defaults = defaults
        self.fetch = fetch
    }

    static func due(report: WeatherReport?, triedAt: Date, now: Date) -> Bool {
        // 系统时间往回调过：记录在未来，重新取。
        if triedAt > now.addingTimeInterval(60) { return true }
        guard now.timeIntervalSince(triedAt) >= retry else { return false }
        guard let report else { return true }
        let age = now.timeIntervalSince(report.fetchedAt)
        return age >= fresh || age < -60
    }

    func use(_ next: WeatherPlace?) {
        guard next != place else { return }
        place = next
        task?.cancel(); task = nil
        triedAt = .distantPast
        let cached = defaults.data(forKey: Self.cacheKey).flatMap { try? JSONDecoder().decode(WeatherReport.self, from: $0) }
        report = cached?.place == next && cached?.isSane == true ? cached : nil
        if next == nil { defaults.removeObject(forKey: Self.cacheKey) }
        check()
    }

    func appear() { viewers += 1; sync() }
    func disappear() { viewers = max(0, viewers - 1); sync() }

    private func sync() {
        guard viewers > 0, onScreen else { timer?.invalidate(); timer = nil; return }
        check()
        guard timer == nil else { return }
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.check() } }
        t.tolerance = 10
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func check(now: Date = Date()) {
        guard viewers > 0, onScreen, task == nil, let place, Self.due(report: report, triedAt: triedAt, now: now) else { return }
        triedAt = now
        let fetch = fetch
        task = Task { [weak self] in
            let next = try? WeatherAPI.report(from: await fetch(WeatherAPI.forecastURL(place)), place: place, now: Date())
            guard let self, !Task.isCancelled, self.place == place else { return }
            self.task = nil
            guard let next else { return }
            self.report = next
            if let data = try? JSONEncoder().encode(next) { self.defaults.set(data, forKey: Self.cacheKey) }
        }
    }
}
