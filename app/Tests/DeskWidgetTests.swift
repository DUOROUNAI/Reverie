import Foundation

// 电脑状态、重置倒计时、天气、月历、专注计时五块积木，以及检查更新、贴边封面的取舍。不联网、不读真实系统数字。

func runDeskWidgetTests() {
    testSystemMath()
    testFocusClock()
    testWeatherParsing()
    testPlaceMerge()
    testMonthGrid()
    testResetRows()
    testReleaseVersion()
    testCoverFit()
    testDeskConfigDecoding()
    testMixedCornerKeepsOldLayouts()
    testSystemInfo()
    testResetProgress()
    testWeatherReadings()
    testDeskSpans()
    testRetier()
    MainActor.assumeIsolated { testTimerPick(); testWeatherDue(); testWeatherStore(); testUpdateChecker() }
    print("DeskWidgetTests passed")
}

private func testSystemMath() {
    expectEqual(SystemMath.load(busy: 150, idle: 350, lastBusy: 100, lastIdle: 200), 0.25, "load is the busy share of the change")
    expectEqual(SystemMath.load(busy: 5, idle: 5, lastBusy: 5, lastIdle: 5), nil, "no ticks, no load")
    expectEqual(SystemMath.load(busy: 10, idle: 30, lastBusy: UInt32.max - 9, lastIdle: 0), 0.4, "a wrapped counter still subtracts")
    expectEqual(SystemMath.rate(3000, last: 1000, seconds: 2), 1000, "rate per second")
    expectEqual(SystemMath.rate(10, last: 1000, seconds: 2), nil, "a counter that went back gives no rate")
    expectEqual(SystemMath.rate(10, last: 1, seconds: 0), nil, "two reads at once give no rate")
    expectEqual(SystemMath.bytes(1_240_000), "1.2\u{00A0}MB", "megabytes keep one decimal")
    expectEqual(SystemMath.bytes(86_000), "86\u{00A0}KB", "kilobytes are whole")
    expectEqual(SystemMath.bytes(999_600), "1.0\u{00A0}MB", "rounding never shows 1000 KB")
    expectEqual(SystemMath.bytes(418_000_000_000), "418\u{00A0}GB", "large sizes are whole")
    expectEqual(SystemMath.bytes(.nan), "0\u{00A0}KB", "bad numbers do not crash")
}

private func testFocusClock() {
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    var c = FocusClock(minutes: 25)
    expectEqual(c.phase(t0), .ready, "starts ready")
    c.press(t0)
    expectEqual(c.phase(t0.addingTimeInterval(60)), .running, "pressing starts it")
    expectEqual(FocusClock.text(c.remaining(t0.addingTimeInterval(60))), "24:00", "one minute later")
    c.press(t0.addingTimeInterval(60))
    expectEqual(c.phase(t0.addingTimeInterval(9999)), .paused, "a paused timer does not run out")
    c.use(minutes: 5, now: t0.addingTimeInterval(70))
    expectEqual(c.total, 1500, "changing the length leaves a paused round alone")
    c.press(t0.addingTimeInterval(100))
    expectEqual(c.phase(t0.addingTimeInterval(100 + 1440)), .done, "it ends exactly on time")
    c.use(minutes: 5, now: t0.addingTimeInterval(9999))
    expectEqual(c.total, 300, "a finished round picks up the new length")
    c.press(t0.addingTimeInterval(9999))
    c.reset()
    expectEqual(c.phase(t0), .ready, "reset goes back to ready")
    expectEqual(c.fraction(t0), 1, "a reset timer is full")
    expectEqual(FocusClock(minutes: 0).total, 60, "length has a floor")
    expectEqual(FocusClock(minutes: 999).total, 180 * 60, "length has a ceiling")
    expectEqual(FocusClock.text(3900), "1:05:00", "hours")
    expectEqual(FocusClock.text(0.2), "0:01", "zero only shows at the end")
}

private let place = WeatherPlace(name: "上海", region: "中国", latitude: 31.22222, longitude: 121.45806)!
private func forecast(_ temperature: String = "8.6") -> Data {
    Data("""
    {"utc_offset_seconds":28800,"current":{"temperature_2m":\(temperature),"weather_code":61,"is_day":0},
     "daily":{"time":["2026-12-23","2026-12-24","2026-12-25"],"weather_code":[61,3,null],
              "temperature_2m_max":[10.2,1e300,9],"temperature_2m_min":[5.1,4,3]}}
    """.utf8)
}

private func testWeatherParsing() {
    expectEqual([place.latitude, place.longitude], [31.22, 121.46], "coordinates are kept to about a kilometre")
    expectTrue(WeatherPlace(name: "x", region: "", latitude: 95, longitude: 0) == nil, "bad coordinates are refused")
    let now = Date(timeIntervalSince1970: 1_797_955_200)      // 2026-12-22 16:00 UTC = 上海 12-23 00:00
    guard let r = try? WeatherAPI.report(from: forecast(), place: place, now: now) else { return expectTrue(false, "forecast parses") }
    expectEqual(r.days.count, 1, "days with missing or absurd numbers are dropped")
    expectEqual(r.sky, .rain, "code 61 is rain")
    expectFalse(r.isDay, "night flag")
    expectEqual(r.upcoming(now).first?.date, "2026-12-23", "today follows the city's time zone")
    expectEqual(r.upcoming(now.addingTimeInterval(86_400)).count, 0, "yesterday is dropped")
    let gap = WeatherReport(place: place, fetchedAt: now, temperature: 8, code: 0, isDay: true,
                            days: [.init(date: "2026-12-24", code: 0, high: 9, low: 2)], utcOffset: 28800)
    expectEqual(gap.upcoming(now).map { $0.label(today: gap.today(now)) }, [L("周四", "Thu")], "tomorrow is never labelled today")
    expectTrue((try? JSONDecoder().decode(WeatherPlace.self, from: Data(#"{"name":"x","region":"","latitude":999,"longitude":0}"#.utf8))) == nil,
               "a stored place outside the globe is refused")
    let exact = try? JSONDecoder().decode(WeatherPlace.self, from: Data(#"{"name":"x","region":"","latitude":31.23456,"longitude":0}"#.utf8))
    expectEqual(exact?.latitude, 31.23, "stored coordinates are rounded again")
    expectEqual(WeatherText.degrees(1e300, fahrenheit: false), "–", "an absurd temperature does not crash")
    expectTrue((try? WeatherAPI.report(from: forecast("400"), place: place, now: now)) == nil, "an absurd temperature is refused")
    expectTrue((try? WeatherAPI.report(from: Data("{}".utf8), place: place, now: now)) == nil, "an unexpected answer is refused")
    let found = try? WeatherAPI.places(from: Data(#"{"results":[{"name":"上海","latitude":31.2,"longitude":121.4,"admin1":"上海","country":"中国"}]}"#.utf8))
    expectEqual(found?.first?.region, "中国", "the region does not repeat the city")
    let ranked = try? WeatherAPI.places(from: Data(#"{"results":[{"name":"村","latitude":1,"longitude":1},{"name":"县","latitude":2,"longitude":2,"feature_code":"PPLA3"},{"name":"市","latitude":3,"longitude":3,"population":900000}]}"#.utf8))
    expectEqual(ranked?.map(\.name), ["市", "县", "村"], "cities come before villages of the same name")
    expectEqual((try? WeatherAPI.places(from: Data("{}".utf8)))?.count, 0, "no results is an empty list")
    let query = WeatherAPI.forecastURL(place).query ?? ""
    expectTrue(query.contains("latitude=31.22&") && !query.contains("name"), "only the rounded coordinates are sent")
    expectEqual(WeatherText.degrees(-0.4, fahrenheit: false), "0°", "no minus zero")
    expectEqual(WeatherText.degrees(20, fahrenheit: true), "68°", "fahrenheit")
}

private func testPlaceMerge() {
    func p(_ name: String, _ lat: Double, _ lon: Double) -> WeatherPlace { WeatherPlace(name: name, region: "", latitude: lat, longitude: lon)! }
    let tokyo = p("东京", 35.69, 139.69), jiangsu = p("东京", 33.1, 120.2)
    expectEqual(WeatherAPI.merge(system: tokyo, hits: [jiangsu], query: "东京"), [tokyo, jiangsu], "the well-known city comes first")
    let kunming = p("昆明", 25.04, 102.72), kunshan = p("昆山", 31.38, 120.95)
    expectEqual(WeatherAPI.merge(system: kunming, hits: [kunshan], query: "昆山"), [kunshan, kunming], "a near miss goes last")
    expectEqual(WeatherAPI.merge(system: p("上海", 31.22, 121.46), hits: [p("上海", 31.23, 121.47)], query: "上海").count, 1, "one place, one row")
    expectEqual(WeatherAPI.merge(system: nil, hits: Array(repeating: kunshan, count: 9), query: "昆山").count, 5, "five rows at most")
}

@MainActor private func testWeatherDue() {
    let now = Date(timeIntervalSince1970: 2_000_000)
    var r = WeatherReport.example
    r = WeatherReport(place: r.place, fetchedAt: now.addingTimeInterval(-600), temperature: 1, code: 0, isDay: true, days: r.days)
    let earlier = now.addingTimeInterval(-600)
    expectTrue(WeatherStore.due(report: nil, triedAt: .distantPast, now: now), "nothing yet: fetch")
    expectFalse(WeatherStore.due(report: nil, triedAt: now.addingTimeInterval(-60), now: now), "a failure waits five minutes")
    expectFalse(WeatherStore.due(report: r, triedAt: earlier, now: now), "a fresh report is kept")
    expectTrue(WeatherStore.due(report: r, triedAt: earlier, now: now.addingTimeInterval(1800)), "half an hour later: fetch")
    expectTrue(WeatherStore.due(report: r, triedAt: now.addingTimeInterval(3600), now: now), "a clock set back does not stop updates")
}

private func testMonthGrid() {
    let utc = TimeZone(identifier: "UTC")!
    let sep = Date(timeIntervalSince1970: 1_790_298_000)      // 2026-09-25，9 月 1 日是周二
    let sunday = MonthGrid(now: sep, firstWeekday: 1, timeZone: utc), monday = MonthGrid(now: sep, firstWeekday: 2, timeZone: utc)
    expectEqual(sunday.weeks[0], [nil, nil, 1, 2, 3, 4, 5], "a week that starts on Sunday")
    expectEqual(monday.weeks[0], [nil, 1, 2, 3, 4, 5, 6], "a week that starts on Monday")
    expectEqual(monday.weekdays, [2, 3, 4, 5, 6, 7, 1], "weekday order follows the first day")
    expectEqual(sunday.today, 25, "today")
    expectEqual(sunday.weeks.flatMap { $0 }.compactMap { $0 }, Array(1...30), "every day appears once")
    expectTrue(sunday.weeks.allSatisfy { $0.count == 7 }, "every row has seven cells")
}

private func testResetRows() {
    let now = Date(timeIntervalSince1970: 1_790_298_000)
    func card(_ id: String, _ provider: String, _ hours: Double?) -> QuotaCard {
        QuotaCard(id: id, provider: provider, title: id,
                  value: .percent(used: 50, windowMinutes: nil, resetsAt: hours.map { now.addingTimeInterval($0 * 3600) }))
    }
    let rows = ResetRow.rows([card("weekly", "Claude", 50), card("fable", "Claude", 50.01), card("codex", "Codex", 5),
                              card("past", "Codex", -1), card("credits", "Codex", nil), card("same", "Antigravity", 50)], now: now)
    expectEqual(rows.map(\.id), ["codex", "weekly", "same"], "soonest first, one row per provider and moment, past resets dropped")
}

private func testReleaseVersion() {
    expectTrue(ReleaseVersion.isNewer("v0.10.0", than: "0.9.9"), "numbers compare as numbers")
    expectTrue(ReleaseVersion.isNewer("0.3", than: "0.2.9"), "two parts are fine")
    expectFalse(ReleaseVersion.isNewer("0.2.0", than: "0.2.0"), "the same version is not newer")
    expectFalse(ReleaseVersion.isNewer("0.1.9", than: "0.2.0"), "an older release is not newer")
    expectFalse(ReleaseVersion.isNewer("0.3.0-beta", than: "0.2.0"), "a pre-release name is ignored")
    expectFalse(ReleaseVersion.isNewer("nightly", than: "0.2.0"), "anything else is ignored")
}

private func testCoverFit() {
    expectEqual(CoverFit.of(width: 528, height: 528, bleeds: true), .flush, "a square cell is filled")
    expectEqual(CoverFit.of(width: 490, height: 528, bleeds: true), .crop, "a slightly narrow cell trims the sides")
    expectEqual(CoverFit.of(width: 400, height: 528, bleeds: true), .inset, "a much narrower cell keeps a margin")
    expectEqual(CoverFit.of(width: 528, height: 528, bleeds: false), .none, "a framed cover is left alone")
}

private func testDeskConfigDecoding() {
    let old = Data(#"{"id":"a","kind":"focusTimer","slot":{"col":0,"row":0,"colSpan":1,"rowSpan":1},"config":{"timerMinutes":5000,"systemItems":["cpu","gpu"]}}"#.utf8)
    guard let w = try? JSONDecoder().decode(BoardWidget.self, from: old) else { return expectTrue(false, "a widget with odd settings still loads") }
    expectEqual(w.config.timerMinutes, 180, "an absurd length is clamped")
    expectTrue(w.config.timerSound, "the sound is on by default")
    expectEqual(w.config.systemItems, nil, "an unknown reading falls back to the standard set")
    var kept = WidgetConfig(); kept.systemItems = [.disk]; kept.timerMinutes = 45; kept.timerSound = false
    let backend = MemoryBackend(), store = SettingsStore(backend: backend)
    expectTrue(store.weatherPlace == nil && store.autoCheckUpdates && !store.loginNoticeSeen, "defaults for a new install")
    store.weatherPlace = place; store.autoCheckUpdates = false; store.loginNoticeSeen = true
    let again = SettingsStore(backend: backend)
    expectTrue(again.weatherPlace == place && !again.autoCheckUpdates && again.loginNoticeSeen, "city, update check and notice survive a restart")
    again.weatherPlace = nil
    expectTrue(SettingsStore(backend: backend).weatherPlace == nil, "clearing the city sticks")
    let back = (try? JSONEncoder().encode(kept)).flatMap { try? JSONDecoder().decode(WidgetConfig.self, from: $0) }
    expectEqual(back, kept, "settings survive a round trip")
    expectFalse(String(decoding: (try? JSONEncoder().encode(WidgetConfig())) ?? Data(), as: UTF8.self).contains("weather"),
                "the city never enters a layout")
}

/// 混搭页右下角一直是时钟，0.2 之前留下来的 DeepSeek 版式也一样。
private func testMixedCornerKeepsOldLayouts() {
    for profile in BoardProfile.allCases {
        let kinds = BoardLayout.official(.allInOne, profile: profile).pages.flatMap(\.widgets).map(\.kind)
        expectTrue(kinds.contains(.clock) && !kinds.contains(.resetCountdown), "the mixed page keeps its original clock on \(profile)")
        let old = deepSeekMixed().layout(for: profile).pages.flatMap(\.widgets)
        expectTrue(old.contains { $0.kind == .clock } && !old.contains { $0.kind == .resetCountdown }, "a pinned DeepSeek layout keeps its clock on \(profile)")
        expectTrue(old.contains { $0.config.provider == .deepseek }, "and its DeepSeek card on \(profile)")
    }
}

private func testSystemInfo() {
    expectEqual(SystemInfo.shortChip("Apple M4 Max"), "M4 Max", "Apple chips drop the brand")
    expectEqual(SystemInfo.shortChip("Intel(R) Core(TM) i7-9750H CPU @ 2.60GHz"), "Intel i7", "Intel keeps the family")
    expectEqual(SystemInfo.shortChip("Intel(R) Xeon(R) W-3245 CPU @ 3.20GHz"), "Xeon", "Xeon")
    expectEqual(SystemInfo.shortChip("VirtualApple @ 2.50GHz"), nil, "an unknown chip shows no badge")
}

private func testDeskSpans() {
    let kinds: [WidgetKind] = [.systemStatus, .weather, .resetCountdown, .monthCalendar, .focusTimer]
    for profile in BoardProfile.allCases {
        let grid = MagneticGrid.standard(profile)
        for size in WidgetSize.allCases {
            let spans = kinds.map { grid.span(for: size, kind: $0) }
            expectTrue(spans.allSatisfy { $0 == spans[0] }, "every desk widget shares one \(size) size on \(profile)")
            expectTrue(grid.contains(GridSlot(col: 0, row: 0, colSpan: spans[0].columns, rowSpan: spans[0].rows)), "\(size) fits on \(profile)")
        }
    }
    let wide = MagneticGrid.standard(.ultrawide)
    expectTrue(wide.span(for: .large, kind: .weather) == (5, 2) && wide.span(for: .medium, kind: .weather) == (4, 1)
               && wide.span(for: .small, kind: .weather) == (2, 1), "the three sizes match the cells of the mixed page")
}

private func testRetier() {
    let grid = MagneticGrid.standard(.ultrawide)
    func at(_ c: Int, _ r: Int, _ cs: Int, _ rs: Int) -> BoardWidget {
        BoardWidget(kind: .weather, surface: .card, slot: GridSlot(col: c, row: r, colSpan: cs, rowSpan: rs))
    }
    let a = at(0, 0, 2, 1)
    expectEqual(grid.tier(of: a.slot), .small, "a 2×1 cell is the small size")
    expectEqual(grid.tier(of: at(0, 0, 3, 1).slot), nil, "a dragged odd size is none of the three")
    expectEqual(grid.retiered(a, to: .large, in: [a]), GridSlot(col: 0, row: 0, colSpan: 5, rowSpan: 2), "grows in place when there is room")
    let b = at(3, 0, 5, 2)
    expectEqual(grid.retiered(a, to: .medium, in: [a, b]), GridSlot(col: 8, row: 0, colSpan: 4, rowSpan: 1), "moves to the closest free cells when blocked")
    let full = [a, at(2, 0, 5, 2), at(7, 0, 5, 2), at(12, 0, 5, 2)]
    expectEqual(grid.retiered(a, to: .large, in: full), nil, "a full page says no instead of overlapping")
    expectEqual(grid.retiered(full[1], to: .small, in: full), GridSlot(col: 2, row: 0, colSpan: 2, rowSpan: 1), "shrinking always stays in place")
}

@MainActor private func testTimerPick() {
    let t = FocusTimers.shared, id = "pick-test"
    t.pick(id, 45, minutes: 25)
    expectEqual(t.state(id, minutes: 25).total, 45 * 60, "a length picked on the display is used")
    expectEqual(t.state(id, minutes: 30).total, 30 * 60, "a new length from the studio wins")
    expectEqual(t.state(id, minutes: 25).total, 25 * 60, "and the old pick does not come back when the studio returns to 25")
    t.pick(id, 45, minutes: 25)
    t.press(id, minutes: 25, sound: false)
    t.pick(id, 15, minutes: 25)
    expectEqual(t.state(id, minutes: 25).total, 45 * 60, "a running round keeps its length")
    t.press(id, minutes: 25, sound: false)
    t.pick(id, 15, minutes: 25)
    expectEqual(t.state(id, minutes: 25).total, 45 * 60, "a paused round keeps its length too")
    t.reset(id, minutes: 25)
}

private func testResetProgress() {
    let now = Date(timeIntervalSince1970: 1_790_298_000)
    func row(_ hours: Double, _ minutes: Double?) -> ResetRow {
        ResetRow(id: "a", provider: "Claude", title: "a", at: now.addingTimeInterval(hours * 3600), minutes: minutes)
    }
    expectEqual(row(1, 240).elapsed(now), 0.75, "one hour left of four")
    expectEqual(row(9, 240).elapsed(now), 0, "a reset beyond the window starts at zero")
    expectEqual(row(1, nil).elapsed(now), nil, "no window, no progress")
}

private func testWeatherReadings() {
    let place = WeatherPlace(name: "A", region: "", latitude: 1, longitude: 2)!, now = Date(timeIntervalSince1970: 1_790_298_000)
    func parse(_ current: String, _ daily: String) -> WeatherReport? {
        try? WeatherAPI.report(from: Data(#"{"current":{"temperature_2m":20,"weather_code":1,"is_day":1\#(current)},"daily":{"time":["2026-09-25"],"weather_code":[1],"temperature_2m_max":[25],"temperature_2m_min":[18]\#(daily)}}"#.utf8), place: place, now: now)
    }
    let full = parse(#","apparent_temperature":22.4,"relative_humidity_2m":63.6"#, #","precipitation_probability_max":[35]"#)
    expectEqual(full?.feels, 22.4, "feels like"); expectEqual(full?.humidity, 64, "humidity"); expectEqual(full?.rainChance, 35, "rain chance")
    let bare = parse("", "")
    expectTrue(bare != nil && bare?.feels == nil && bare?.humidity == nil && bare?.rainChance == nil, "missing readings leave the report usable")
    let odd = parse(#","apparent_temperature":9999,"relative_humidity_2m":-4"#, #","precipitation_probability_max":[null]"#)
    expectTrue(odd != nil && odd?.feels == nil && odd?.humidity == nil && odd?.rainChance == nil, "out-of-range readings are dropped")
}

/// 主线程任务要靠运行循环推进：转到条件成立或超时。
@MainActor private func spin(_ message: String, until done: () -> Bool) {
    let limit = Date().addingTimeInterval(5)
    while !done(), Date() < limit { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    expectTrue(done(), message)
}

@MainActor private func testWeatherStore() {
    let suite = "reverie.tests.weather"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    defer { defaults.removePersistentDomain(forName: suite) }
    var calls = 0
    let store = WeatherStore(defaults: defaults) { _ in calls += 1; return forecast() }
    store.use(place)
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    expectEqual(calls, 0, "no request while no weather widget is on screen")
    store.appear()
    spin("the report arrives") { store.report != nil }
    expectEqual(calls, 1, "one request")
    expectTrue(store.isRunning, "updates run while the widget is on screen")
    store.onScreen = false
    expectFalse(store.isRunning, "unplugging the display stops updates")
    store.appear()
    expectFalse(store.isRunning, "a hidden panel does not start them")
    store.onScreen = true
    expectTrue(store.isRunning, "plugging it back in resumes")
    store.disappear(); store.disappear()
    expectFalse(store.isRunning, "leaving the page stops updates")
    let again = WeatherStore(defaults: defaults) { _ in calls += 1; throw WeatherAPI.Failure.badResponse }
    again.use(place)
    expectEqual(again.report?.temperature, 8.6, "the last report is shown after a restart")
    again.use(WeatherPlace(name: "东京", region: "", latitude: 35.7, longitude: 139.7))
    expectTrue(again.report == nil, "another city never shows the old city's weather")
    again.use(nil)
    expectTrue(defaults.data(forKey: "weatherReport") == nil, "clearing the city clears the stored weather")
}

@MainActor private func testUpdateChecker() {
    func checker(_ body: String?) -> UpdateChecker {
        UpdateChecker { _ in if let body { return Data(body.utf8) }; throw WeatherAPI.Failure.badResponse }
    }
    let newer = checker(#"{"tag_name":"v0.3.0"}"#)
    newer.check(local: "0.2.0")
    spin("a newer release is found") { newer.newVersion == "0.3.0" }
    let same = checker(#"{"tag_name":"v0.2.0"}"#)
    same.check(local: "0.2.0")
    spin("the same release is up to date") { same.state == .latest }
    let draft = checker(#"{"tag_name":"v9.0.0","draft":true}"#)
    draft.check(local: "0.2.0")
    spin("a draft never counts") { draft.state == .failed }
    var asked = 0
    let off = UpdateChecker { _ in asked += 1; return Data(#"{"tag_name":"v9.0.0"}"#.utf8) }
    off.check(quiet: true, local: "0.2.0")?.cancel()
    spin("a cancelled check goes back to idle") { off.state == .idle }
    expectEqual(asked, 0, "a check that is switched off right away sends nothing")
    let offline = checker(nil)
    offline.check(quiet: true, local: "0.2.0")
    spin("a quiet failure stays silent") { offline.state == .idle }
}
