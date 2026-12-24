import Foundation

func runLyricsTests() {
    let lrc = """
    [00:00.000] 作词 : Lucky 小爱
    [00:01.000] 作曲 : Lucky 小爱
    [00:30.542]故事的小黄花
    [00:34.100]时间：它从不等人
    [00:40.000]从出生那年就飘着
    """
    let lines = buildLyrics(lrc: lrc, translation: nil)
    expectEqual(lines.map(\.text), ["故事的小黄花", "时间：它从不等人", "从出生那年就飘着"], "credit lines are dropped, lyrics with colons stay")
    expectTrue(lines.allSatisfy { $0.translation == nil }, "no translation without tlyric")

    let jp = "[00:10.00]夢ならばどれほどよかったでしょう\n[00:16.20]未だにあなたのことを夢にみる\n[00:22.00]忘れた物を取りに帰るように"
    let zh = "[by:译者]\n[00:10.05]如果这一切都是梦境该有多好\n[00:22.00]就像回去取回遗忘的东西一样"
    let merged = buildLyrics(lrc: jp, translation: zh)
    expectEqual(merged.map(\.translation), ["如果这一切都是梦境该有多好", nil, "就像回去取回遗忘的东西一样"],
                "translations attach by timestamp within 0.3 s; missing ones stay nil")
    expectTrue(isCreditLine("Composer: Kenshi Yonezu") && !isCreditLine("我说：再见"), "credit detection")

    // 换句时刻：提前一点开始滚；没到第一句停在第一句；暂停不排时刻。
    let song = [10.0, 14, 20].map { LyricLine(time: $0, text: "\($0)") }
    let lead = LyricClock.lead
    expectEqual(LyricClock.index(in: [], elapsed: 5), nil, "no lyrics, no current line")
    expectEqual([0, 10, 14 - lead - 0.01, 14 - lead, 99].map { LyricClock.index(in: song, elapsed: $0) }, [0, 0, 0, 1, 2], "current line around a switch")
    let start = Date(timeIntervalSince1970: 0)
    let waits = LyricClock.switches(in: song, elapsed: 12, rate: 2, now: start).map { $0.timeIntervalSince(start) }
    expectEqual(waits.count, 2, "only the lines still ahead are scheduled")
    expectTrue(abs(waits[0] - ((14 - lead - 12) / 2 + 0.005)) < 0.001, "playback rate shortens the wait")
    expectEqual(LyricClock.index(in: song, elapsed: 12 + waits[0] * 2), 1, "the scheduled moment is already the next line")
    expectEqual(LyricClock.switches(in: song, elapsed: 12, rate: 0, now: start), [], "nothing is scheduled while paused")
    // 连着换歌，旧封面的期限从第一次换歌算起。
    var hold = CoverHold()
    expectEqual(hold.isOver(at: 99), false, "nothing is held before a song change")
    expectEqual(hold.begin(at: 0), CoverHold.limit, "the first change starts the clock")
    expectEqual(hold.begin(at: 2), CoverHold.limit - 2, "a second change does not restart it")
    expectEqual([2.0, 2.5].map { hold.isOver(at: $0) }, [false, true], "the old cover leaves on time after A, B, C")
    expectEqual(hold.begin(at: 9), 0, "an overdue cover gets no extra time")
    hold.end()
    expectEqual(hold.begin(at: 10), CoverHold.limit, "a new cover starts a fresh hold next time")
    print("LyricsTests passed")
}
