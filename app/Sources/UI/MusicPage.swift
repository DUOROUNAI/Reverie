import SwiftUI
import AppKit

/// 音乐页（2304×528）：左大封面，中间歌名信息与控制，右边五行歌词（没有歌词换成律动条）。
struct MusicPage: View {
    let vm: MusicVM
    let actions: MusicActions
    let onSelectPage: (Int) -> Void
    var showTranslation = false
    var coverStyle: CoverStyle = .fullBleed
    /// 右边放律动条而不是歌词（设置里选；没歌词时总是律动条）。
    var showBeat = false
    /// 真实频谱（每根条 0…1）；nil = 出图用的示意律动。
    /// 实机传正在听的频谱；出图时为 nil，律动条按时间画示意。
    var spectrum: AudioSpectrum? = nil
    @Environment(\.motion) private var motion

    var body: some View {
        switch vm.phase {
        case .track:
            trackBody
        case .idle:
            idleBody(hint: nil)
        case .otherApp(let name):
            idleBody(hint: L("\(name) 正在播放 · 副屏只显示允许的播放来源", "\(name) is playing · only allowed sources show here"))
        }
    }

    // MARK: 播放中

    private var trackBody: some View {
        ZStack(alignment: .topLeading) {
            CoverBackground(backdrop: vm.backdrop, palette: vm.palette, center: UnitPoint(x: 0.12, y: 0.5))
            // 贴边：封面贴满左侧整列（528×528），左边两个角是屏幕自己的圆角，右上、右下画 32 圆角。
            // 留边：改版前的样子，四周留 20、四角都圆。右边几列位置两种一样。
            if coverStyle == .fullBleed {
                CoverView(art: vm.artwork, side: Stage.canvas.height, radius: 32, squareLeading: true, glow: vm.palette.glow, dimmed: !vm.playing)
            } else {
                CoverView(art: vm.artwork, side: Stage.canvas.height - 40, radius: 32, glow: vm.palette.glow, dimmed: !vm.playing)
                    .padding(.leading, 20).padding(.top, 20)
            }
            MusicInfoColumn(vm: vm, actions: actions, showTranslation: showTranslation)
                .frame(width: 640, height: 528 - 44 - 40, alignment: .topLeading)
                .padding(.leading, 584).padding(.top, 44)
            Swap(key: MusicRightContent(vm, beat: showBeat), alignment: .leading) {
                switch MusicRightContent(vm, beat: showBeat) {
                case .waiting:
                    Color.clear
                case .beat:
                    if let spectrum {
                        LiveBeat(vm: vm, spectrum: spectrum)
                    } else {
                        MiddleBeat(vm: vm, height: 220, bars: 44)
                    }
                case .lyrics:
                    MusicLyricColumn(vm: vm, showTranslation: showTranslation)
                }
            }
            .frame(width: 960, height: 528, alignment: .leading)
            .padding(.leading, 1304)
            .opacity(vm.playing ? 1 : 0.6)
            .animation(motion == .still ? nil : Motion.toggle, value: vm.playing)
            HoverNav(active: 0, onSelect: onSelectPage)
        }
        .frame(width: Stage.canvas.width, height: Stage.canvas.height)
    }

    // MARK: 未播放 / 其它应用在播放

    private func idleBody(hint: String?) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack {
                T.bg
                RadialGradient(colors: [Color(hex: 0xFF6A3D, T.palette.glowWarm), .clear], center: UnitPoint(x: 0.3, y: 1.0), startRadius: 0, endRadius: 720)
                RadialGradient(colors: [Color(hex: 0x2F7BFF, T.palette.glowCool), .clear], center: UnitPoint(x: 0.7, y: 0.0), startRadius: 0, endRadius: 720)
            }
            IdleMusicClock(now: vm.now, hint: hint)
            .frame(width: Stage.canvas.width, height: Stage.canvas.height)
            HoverNav(active: 0, onSelect: onSelectPage)
        }
        .frame(width: Stage.canvas.width, height: Stage.canvas.height)
    }
}

/// 音乐页右边现在放什么。刚换歌、歌词还没查回来时先空着，不让律动条闪一下又换成歌词。
enum MusicRightContent: Hashable {
    case waiting, beat, lyrics(TrackIdentity?)

    init(_ vm: MusicVM, beat: Bool) {
        self = beat ? .beat : !vm.lyrics.isEmpty ? .lyrics(vm.identity) : vm.lyricsPending ? .waiting : .beat
    }
}

struct IdleMusicClock: View {
    let now: Date
    let hint: String?
    var scale: CGFloat = 1

    var body: some View {
        VStack(spacing: 18 * scale) {
            HStack(alignment: .center, spacing: 40 * scale) {
                num(TimeText.clock(now), T.Size.idleClock * scale, weight: .heavy).foregroundStyle(T.text)
                Rectangle().fill(T.ink(0.14)).frame(width: 2, height: 150 * scale)
                VStack(alignment: .leading, spacing: 4) {
                    tx(TimeText.monthDay(now), T.Size.idleDate * scale).foregroundStyle(T.text)
                    tx(TimeText.weekday(now), T.Size.idleWeekday * scale, bold: false).foregroundStyle(T.text2)
                }
            }
            if let hint { tx(hint, T.Size.meta, bold: false).foregroundStyle(T.text2).multilineTextAlignment(.center) }
        }
    }
}

/// 只有这一小块订阅频谱：频谱每秒更新 30 次，只重画律动条，不让整个音乐页跟着重算。
struct LiveBeat: View {
    let vm: MusicVM
    @ObservedObject var spectrum: AudioSpectrum
    var height: CGFloat = 220
    var bars = 44
    var body: some View { MiddleBeat(vm: vm, height: height, bars: bars, levels: spectrum.levels) }
}

/// 律动条：实机用正在放歌那个程序的真实频谱（`AudioSpectrum`）；出图时没有音频，按时间画示意起伏。暂停时压平。
/// 颜色跟封面走：主色到第二种颜色从左到右渐变（封面只有一种颜色时，从主色到它的浅色）；换歌时颜色慢慢过渡。
struct MiddleBeat: View {
    let vm: MusicVM
    var height: CGFloat = 72
    var bars = 30
    var levels: [Float]? = nil
    var body: some View {
        let light = T.palette.isLight
        let p = vm.palette
        // 颜色和背景拉开（T.accent）；封面只有一种颜色时，浅色底从它渐变到更深，深色底渐变到更浅。
        let c1 = T.accent(p.progressStart)
        let c2 = p.accent2.map(T.accent) ?? Self.mix(c1, light ? .black : .white, 0.3)
        Group {
            if !vm.playing {
                // 暂停 / 没在放：压平，不再按时间重画。
                barRow(c1, c2, light) { _ in 0.06 }
            } else if let lv = levels, !lv.isEmpty {
                // 真实频谱：AudioSpectrum 每秒发 30 次新数据，数据一变这里就重画，不另开计时器。
                barRow(c1, c2, light) { i in i < lv.count ? 0.06 + 0.94 * Double(lv[i]) : 0.06 }
            } else {
                // 没有频谱（出图、旧系统）：按时间画示意起伏，每秒 4 次。
                TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    barRow(c1, c2, light) { i in
                        let d = Double(i)
                        return 0.25 + 0.75 * abs(sin(t * (1.3 + 0.17 * d.truncatingRemainder(dividingBy: 5)) + d * 0.9) * cos(t * 0.7 + d * 0.35))
                    }
                }
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.8), value: vm.palette)
    }

    /// 一次画完整排竖条（Canvas），颜色从左到右渐变；交给显卡画（drawingGroup），不占处理器。
    private func barRow(_ c1: Color, _ c2: Color, _ light: Bool, wave: @escaping (Int) -> Double) -> some View {
        let n = bars, h = height
        return Canvas { ctx, size in
            let gap: CGFloat = 9
            let w = max(1, (size.width - gap * CGFloat(n - 1)) / CGFloat(n))
            let shading = GraphicsContext.Shading.linearGradient(Gradient(colors: [c1, c2]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
            for i in 0..<n {
                let v = min(1, max(0, wave(i)))
                let bh = 8 + (h - 8) * v
                let rect = CGRect(x: CGFloat(i) * (w + gap), y: (size.height - bh) / 2, width: w, height: bh)
                var c = ctx
                c.opacity = light ? 0.6 + 0.4 * v : 0.4 + 0.55 * v     // 浅色底上竖条更实，不发虚
                c.fill(Capsule().path(in: rect), with: shading)
            }
        }
        .drawingGroup()
    }

    private static func mix(_ a: Color, _ b: Color, _ k: Double) -> Color {
        guard let x = NSColor(a).usingColorSpace(.sRGB), let y = NSColor(b).usingColorSpace(.sRGB) else { return a }
        return Color(nsColor: x.blended(withFraction: k, of: y) ?? x)
    }
}

/// 音乐页中间一列：时钟、歌名、歌手、专辑、进度条、播放控制。原版页和网格积木（2 行高）共用。
struct MusicInfoColumn: View {
    let vm: MusicVM
    let actions: MusicActions
    var showTranslation = false
    var showClock = true
    var showAlbum = true
    var showTranslationToggle = true

    private var hasTranslation: Bool { vm.lyrics.contains { $0.translation != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showClock { ClockLabel(now: vm.now) }
            Swap(key: vm.title + "\n" + vm.artist, rise: 14) { VStack(alignment: .leading, spacing: 4) {
                // 方圆体的英文偏宽，英文字距收一点；放不下就缩字，不折行。
                tx(vm.title, T.Size.trackTitle, cjkTracking: -2, latinTracking: -1.2)
                    .foregroundStyle(T.text).lineLimit(1).minimumScaleFactor(0.5)
                tx(vm.artist, T.Size.trackArtist, bold: false).foregroundStyle(T.textOnCover).lineLimit(1).minimumScaleFactor(0.7)
                if showAlbum && !vm.album.isEmpty {
                    tx(vm.album, T.Size.album, bold: false).foregroundStyle(T.textOnCover.opacity(0.8)).lineLimit(1)
                }
            } }
            .padding(.top, 16)
            Spacer(minLength: 12)
            ProgressBar(vm: vm, height: 10)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                IconButton(symbol: "backward.fill", size: 88, icon: 38, action: actions.prev)
                Spacer(minLength: 0)
                PlayButton(size: 88, playing: vm.playing, accent: vm.palette.glow, action: actions.playPause)
                Spacer(minLength: 0)
                IconButton(symbol: "forward.fill", size: 88, icon: 38, action: actions.next)
                Spacer(minLength: 0)
            }
            .overlay(alignment: .leading) {
                // 翻译按钮留在左侧，三只播放键独立居中。
                if showTranslationToggle {
                IconButton(symbol: "text.quote", size: 72, icon: 32, enabled: hasTranslation,
                           tint: showTranslation && hasTranslation ? T.onBackground(vm.palette.progressStart) : nil,
                           action: actions.toggleLyrics)
                    .offset(x: -16)
                }
            }
            .padding(.top, 10)
        }
    }
}

/// 音乐页右边五行歌词：每行按「离当前句几行」定位置（不用 ScrollView，离屏快照才画得出来）。原版页和网格积木（2 行高）共用。
/// 换句时整列往上滚一行：下一句放大变亮成当前句，刚唱完的缩回去；下面的行依次晚一点跟上。
struct MusicLyricColumn: View {
    let vm: MusicVM
    var showTranslation = false
    @Environment(\.motion) private var motion

    var body: some View {
        let idx = vm.currentLine ?? 0
        let translated = translation(idx) != nil
        let range = max(0, idx - 3)...max(0, min(vm.lyrics.count - 1, idx + 3))
        ZStack(alignment: .leading) {
            ForEach(Array(range), id: \.self) { i in
                let d = i - idx
                LyricRow(text: vm.lyrics.indices.contains(i) ? vm.lyrics[i].text : "", translation: translation(i),
                         distance: d, reach: translated ? 1 : 2, glow: vm.palette.glow)
                    .offset(y: Self.offset(d, half: translated ? 85 : 63))
                    .animation(motion == .full ? Motion.lyric.lag(Double(max(0, d)) * 0.035) : nil, value: idx)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func translation(_ i: Int) -> String? {
        showTranslation && vm.lyrics.indices.contains(i) ? vm.lyrics[i].translation : nil
    }

    /// 当前句占 126 高（带翻译 170），其余每行 88。
    private static func offset(_ d: Int, half: CGFloat) -> CGFloat {
        d == 0 ? 0 : CGFloat(d.signum()) * (half + 44 + CGFloat(abs(d) - 1) * 88)
    }
}

/// 一行歌词的两种样子叠在一起：当前句（大、粗）和其他句（小、细、淡），换句时一边缩放一边交替，停下来只画一种。
private struct LyricRow: View {
    let text: String
    let translation: String?
    let distance: Int
    let reach: Int
    let glow: Color
    private static let ratio = T.Size.lyricCurrent / T.Size.lyricOther
    /// 大小两份字各自的宽。粗字比细字宽，交替时按宽度对齐，每个字才叠得准、没有重影。
    @SwiftUI.State private var wide: CGFloat = 0
    @SwiftUI.State private var narrow: CGFloat = 0

    var body: some View {
        let current = distance == 0
        let stretch = wide > 0 && narrow > 0 ? wide / narrow : Self.ratio
        // 带翻译时大字那一行比整块的中线高这么多；小字跟着挪，交替时两份字不错位。
        let shift: CGFloat = translation == nil ? 0 : 27
        ZStack(alignment: .leading) {
            if abs(distance) <= 1 {
                VStack(alignment: .leading, spacing: 14) {
                    tx(text, T.Size.lyricCurrent, cjkTracking: -1).foregroundStyle(T.text)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
                        .shadow(color: glow.opacity(0.35), radius: 16)
                    if let translation {
                        tx(translation, T.Size.lyricTranslation, bold: false).foregroundStyle(T.textOnCover).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .frame(height: translation == nil ? 126 : 170, alignment: .leading)
                .scaleEffect(x: current ? 1 : 1 / stretch, y: current ? 1 : 1 / Self.ratio, anchor: .leading)
                .offset(y: current ? 0 : shift / Self.ratio)
                .opacity(current ? 1 : 0)
            }
            tx(text, T.Size.lyricOther, bold: false)
                .foregroundStyle(T.text.opacity(current || abs(distance) > reach ? 0 : abs(distance) == 1 ? 0.45 : 0.22))
                .lineLimit(1).minimumScaleFactor(0.7)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { narrow = $0 }
                .frame(height: 88, alignment: .leading)
                .scaleEffect(x: current ? stretch : 1, y: current ? Self.ratio : 1, anchor: .leading)
                .offset(y: current ? -shift : 0)
        }
    }
}
