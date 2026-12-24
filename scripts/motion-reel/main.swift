// 动效录像：把真实页面放进一个藏在桌面底下的窗口，用示例数据驱动，边播边画自己的窗口，存成视频。
// 固定图验的是停下来的样子，动起来的样子只能录。不联网、不读账号和本机记录、不抢焦点。
// 用法见 scripts/motion-reel.sh。
import AppKit
import AVFoundation
import SwiftUI

@MainActor final class Reel: ObservableObject {
    enum Page { case blank, music, quota, cost, board }
    @Published var page = Page.blank
    @Published var music = MusicVM()
    @Published var quota = Fixtures.quota(.quotaDesign)
    @Published var cost = Fixtures.cost(month: false)
    private var anchor = Date(), base = 0.0
    /// 放慢几倍录，成片再按原速排时间：机器忙的时候也能录满帧。
    static var pace = 1.0

    struct Song { let title, artist, album: String; let art: NSImage?; let palette: AlbumPalette; let backdrop: CoverBackdrop?; let duration: Double; let lyrics: [LyricLine] }
    static let gap = 2.4
    static func lines(_ s: [String]) -> [LyricLine] { s.enumerated().map { LyricLine(time: 40 + Double($0.offset) * gap, text: $0.element) } }

    lazy var first = song("海边的第七个夏天", "林间 Lin Jian", "Slow Tide", Fixtures.cover, 246,
                          ["潮水退去的时候", "我还站在原来的地方", "风把第七个夏天吹得很远", "远到听不见你的回答", "只剩下海和灯塔", "灯塔替我数着日子", "一天亮一次"])
    lazy var second = song("没有地图的森林", "麦田 Field Notes", "Green Hours", Self.forest(), 198,
                           ["把指南针留在车里", "我们从雾最浓的地方进去", "树叶一片一片翻过光", "谁也没有问要走多久", "天黑以前总会听见河", "河会告诉我们方向"])

    private func song(_ title: String, _ artist: String, _ album: String, _ art: NSImage?, _ duration: Double, _ lyrics: [String]) -> Song {
        Song(title: title, artist: artist, album: album, art: art, palette: art.flatMap { AlbumPaletteExtractor.extract($0) } ?? Fixtures.palette,
             backdrop: art.flatMap(CoverBackdrop.make), duration: duration, lyrics: Self.lines(lyrics))
    }

    static func forest() -> NSImage? {
        let art = ZStack {
            LinearGradient(colors: [Color(hex: 0xF3E3B4), Color(hex: 0xA9C39A)], startPoint: .top, endPoint: .center)
            Circle().fill(Color(hex: 0xF08A4B)).frame(width: 250).offset(x: 190, y: -210)
            ForEach(0..<4, id: \.self) { i in
                Ellipse().fill([Color(hex: 0x6E9B73), Color(hex: 0x3F7A5C), Color(hex: 0x225946), Color(hex: 0x123A31)][i])
                    .frame(width: 1300, height: 900).offset(x: [-260, 300, -180, 220][i], y: 330 + CGFloat(i) * 120)
            }
            Text("GREEN HOURS").font(.system(size: 46, weight: .semibold, design: .serif)).tracking(12)
                .foregroundStyle(Color(hex: 0x1B3B30)).offset(y: -420)
        }.frame(width: 1024, height: 1024).clipped()
        return ImageRenderer(content: art).nsImage
    }

    func show(_ s: Song, at t: Double) {
        music.phase = .track; music.playing = true
        music.sourceName = L("网易云音乐", "NetEase Cloud Music")
        music.title = s.title; music.artist = s.artist; music.album = s.album; music.duration = s.duration
        music.artwork = s.art; music.palette = s.palette; music.backdrop = s.backdrop; music.lyrics = s.lyrics
        music.identity = TrackIdentity(source: "reel", key: s.title)
        seek(t)
    }
    /// 真换歌时三样东西是先后到的：歌名先到，封面慢一点，歌词最后。
    func change(to s: Song) {
        music.title = s.title; music.artist = s.artist; music.album = s.album; music.duration = s.duration
        music.identity = TrackIdentity(source: "reel", key: s.title)
        music.lyrics = []; music.lyricsPending = true
        seek(38.6)
        after(0.30) { self.music.artwork = s.art; self.music.palette = s.palette; self.music.backdrop = s.backdrop }
        after(0.75) { self.music.lyrics = s.lyrics; self.music.lyricsPending = false; self.tick() }
    }
    func setPlaying(_ on: Bool) { tick(); music.playing = on; base = music.elapsed; anchor = Date() }
    private func seek(_ t: Double) { base = t; anchor = Date(); tick() }
    func tick() {
        guard music.phase == .track else { return }
        if music.playing { music.elapsed = base + Date().timeIntervalSince(anchor) / Self.pace }
        let line = LyricClock.index(in: music.lyrics, elapsed: music.elapsed)
        if line != music.currentLine { music.currentLine = line }
    }
    func after(_ s: Double, _ f: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s * Self.pace) { MainActor.assumeIsolated(f) }
    }
}

struct ReelView: View {
    @ObservedObject var reel: Reel
    let size: CGSize
    let level: MotionLevel
    var body: some View {
        ZStack {
            switch reel.page {
            case .blank: Color.black
            case .music: let _ = (T.palette = Reel.palette.forMusic); MusicPage(vm: reel.music, actions: MusicActions(), onSelectPage: { _ in }, coverStyle: Fixtures.coverStyle)
            case .quota: let _ = (T.palette = Reel.palette); QuotaPage(vm: reel.quota, onSelectPage: { _ in }, todayCost: 54.2)
            case .cost: let _ = (T.palette = Reel.palette); CostPage(vm: reel.cost, style: Fixtures.costStyle, onSelectPage: { _ in })
            case .board: let _ = (T.palette = Reel.palette.forMusic); board
            }
        }
        .frame(width: size.width, height: size.height)
        .environment(\.motion, level)
        .environment(\.chromeVisible, false)
    }

    /// 「一屏混搭」：同一套积木，画布按 `size` 的比例选。
    private var board: some View {
        let canvas = BoardCanvas(screen: size), layout = BoardLayout.official(.allInOne, profile: canvas.profile)
        return GridBoardView(page: layout.pages[0], engine: MagneticGridEngine(grid: layout.grid, canvas: canvas.size),
                             data: BoardRenderData(now: Fixtures.now, music: reel.music, quota: { config in
            var vm = reel.quota
            if let ids = config?.quotaIDs(global: vm.cards.map(\.id)) { vm.cards = ids.compactMap { id in vm.cards.first { $0.id == id } } }
            return vm
        }, cost: { _ in reel.cost }, todayCost: 54.2))
            .frame(width: canvas.size.width, height: canvas.size.height)
            .scaleEffect(min(size.width / canvas.size.width, size.height / canvas.size.height))
    }
}
extension Reel { static var palette = T.palette }

/// 每隔 1/60 秒把窗口的图层画一张，按真实时间写进 ProRes 中间片（脚本再转成 mp4）。
/// 不走系统截图：不要「屏幕录制」权限，锁屏、显示器睡着时也能录。
@MainActor final class Recorder {
    private let writer: AVAssetWriter, input: AVAssetWriterInput, adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let size: CGSize, layer: CALayer
    private var start: Date?, frames = 0, timer: Timer?

    init(to path: String, layer: CALayer, size: CGSize) throws {
        try? FileManager.default.removeItem(atPath: path)
        self.layer = layer; self.size = size
        writer = try AVAssetWriter(outputURL: URL(fileURLWithPath: path), fileType: .mov)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.proRes422, AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height)])
        input.expectsMediaDataInRealTime = true
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width), kCVPixelBufferHeightKey as String: Int(size.height)])
        writer.add(input)
    }

    func run() {
        writer.startWriting(); writer.startSession(atSourceTime: .zero)
        start = Date()
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.shoot() } }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func shoot() {
        guard let start, let pool = adaptor.pixelBufferPool, input.isReadyForMoreMediaData else { return }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let buffer = made else { return }
        let at = Date().timeIntervalSince(start) / Reel.pace
        CVPixelBufferLockBaseAddress(buffer, [])
        if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                               bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
            // 图层是从上往下排的，画布是从下往上。
            ctx.translateBy(x: 0, y: size.height); ctx.scaleBy(x: 1, y: -1)
            (layer.presentation() ?? layer).render(in: ctx)
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        if adaptor.append(buffer, withPresentationTime: CMTime(seconds: at, preferredTimescale: 6000)) { frames += 1 }
    }

    func finish() async {
        timer?.invalidate(); input.markAsFinished()
        await writer.finishWriting()
        print("抓到 \(frames) 帧，平均 \(Int(Double(frames) / Date().timeIntervalSince(start ?? Date()) * Reel.pace)) 帧 / 秒")
    }
}

@MainActor func run() {
    let env = ProcessInfo.processInfo.environment
    let scene = env["REEL"] ?? "music", out = env["REEL_OUT"] ?? "/tmp/reel.mov"
    if let t = env["REVERIE_THEME"].flatMap(Backdrop.init(rawValue:)) { T.palette = t.resolved(systemIsDark: true); Reel.palette = T.palette }
    if let l = env["REVERIE_LANG"].flatMap(Lang.init(rawValue:)) { Lang.current = l }
    CostParse.timeZone = CostParse.tokyo; TimeText.timeZone = TimeText.tokyo
    Reel.pace = env["REEL_PACE"].flatMap(Double.init) ?? 4; Motion.pace = Reel.pace
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let reel = Reel(), size = BoardCanvas.snapshotSize(env["REEL_SIZE"])
    let level: MotionLevel = env["REEL_MOTION"] == "gentle" ? .gentle : .full
    let host = NSHostingView(rootView: ReelView(reel: reel, size: size, level: level))
    let frame = NSRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)     // 在壁纸下面，看不见
    window.ignoresMouseEvents = true
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    window.orderFrontRegardless()
    let recorder = try! Recorder(to: out, layer: host.layer!, size: size)
    let clock = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in MainActor.assumeIsolated { reel.tick() } }

    var length = 6.0
    switch scene {
    case "music":
        length = ProcessInfo.processInfo.environment["REEL_SECONDS"].flatMap(Double.init) ?? 17
        reel.show(reel.first, at: 38.5); reel.page = .music
        _ = reel.second
        reel.after(7.0) { reel.change(to: reel.second) }
        reel.after(13.4) { reel.setPlaying(false) }
        reel.after(14.8) { reel.setPlaying(true) }
    case "quota":
        length = 6.5
        reel.after(1.0) { reel.page = .quota }
        reel.after(4.0) { reel.quota = Reel.used(reel.quota) }
    case "board":
        length = 10
        reel.show(reel.first, at: 40.5)
        _ = reel.second
        reel.after(0.8) { reel.page = .board }
        reel.after(5.5) { reel.change(to: reel.second) }
    case "cost":
        length = 8
        reel.after(1.0) { reel.page = .cost }
        reel.after(3.6) { reel.cost = Fixtures.cost(month: true) }
        reel.after(6.0) { reel.cost = Fixtures.cost(month: false) }
    default: print("REEL=music|quota|cost|board"); exit(2)
    }
    reel.after(0.3) { recorder.run() }
    reel.after(length) { Task { await recorder.finish(); exit(0) } }
    withExtendedLifetime((clock, window)) { app.run() }
}

extension Reel {
    /// 又用掉一些额度：每张百分比卡多用 9 个点。
    static func used(_ vm: QuotaVM) -> QuotaVM {
        var vm = vm
        vm.cards = vm.cards.map { card in
            guard case let .percent(used, window, reset) = card.value else { return card }
            return QuotaCard(id: card.id, provider: card.provider, title: card.title, value: .percent(used: min(100, used + 9), windowMinutes: window, resetsAt: reset))
        }
        return vm
    }
}
MainActor.assumeIsolated { run() }
