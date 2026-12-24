// reverie:logic
import Foundation

/// 只持有值，不持有设置库；唯一的发布入口由调用方明确传入。
struct StudioDraftModel {
    private(set) var draft: BoardSettings
    private(set) var undoStack: [BoardSettings] = []
    private(set) var redoStack: [BoardSettings] = []
    static let historyLimit = 40

    init(applied: BoardSettings, preview: BoardSettings? = nil) {
        draft = applied
        if let preview { edit(preview) }
    }

    /// 连续改同一处文字（同一个 coalesce 键）只算一步撤销。
    private var lastCoalesce: String?

    mutating func edit(_ next: BoardSettings, coalesce: String? = nil) {
        guard next != draft else { return }
        if coalesce == nil || coalesce != lastCoalesce || undoStack.isEmpty {
            undoStack.append(draft)
            if undoStack.count > Self.historyLimit { undoStack.removeFirst() }
        }
        lastCoalesce = coalesce
        draft = next
        redoStack.removeAll()
    }

    mutating func undo() {
        lastCoalesce = nil
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(draft)
        draft = previous
    }

    mutating func redo() {
        lastCoalesce = nil
        guard let next = redoStack.popLast() else { return }
        undoStack.append(draft)
        draft = next
    }

    /// 放弃也记一步，误点可以撤销回来。
    mutating func discard(to applied: BoardSettings) {
        edit(applied)
    }

    /// 应用成功后，接着打的字另起一步撤销。
    mutating func apply(using publish: (BoardSettings) -> Bool) -> Bool {
        guard publish(draft) else { return false }
        lastCoalesce = nil
        return true
    }

    /// 升级前另存的同比例版式与当前草稿互换，两份都不丢。
    mutating func swapShelved(_ profile: BoardProfile) {
        var next = draft
        guard next.swapShelved(for: profile) else { return }
        edit(next)
    }

    mutating func save(_ layout: BoardLayout, for profile: BoardProfile, coalesce: String? = nil) {
        var next = draft
        next.save(layout, for: profile)
        edit(next, coalesce: coalesce)
    }

    /// 只把当前比例改回这套预设的原版。
    mutating func restore(_ profile: BoardProfile) {
        var next = draft
        if next.layout(for: profile) != BoardLayout.official(next.preset, profile: profile) {
            next.save(nil, for: profile)
        }
        edit(next)
    }

    /// 切预设只换用哪一套，各套自己的草稿都留着。
    mutating func selectPreset(_ preset: BoardPreset) {
        var next = draft
        next.preset = preset
        edit(next)
    }

    /// 保住对边与另一轴；沿当前轴寻找不越界、不碰撞的最大尺寸。从左边或上边拉时，右边或下边不动。
    static func resizedSlot(_ widget: BoardWidget, to requested: Int, axis: Axis, fromLeading: Bool = false,
                            grid: MagneticGrid, widgets: [BoardWidget]) -> GridSlot {
        let span = axis == .horizontal ? \GridSlot.colSpan : \GridSlot.rowSpan
        let start = axis == .horizontal ? \GridSlot.col : \GridSlot.row
        let end = widget.slot[keyPath: start] + widget.slot[keyPath: span]
        let limit = fromLeading ? end : (axis == .horizontal ? grid.columns : grid.rows) - widget.slot[keyPath: start]
        var slot = widget.slot
        func set(_ value: Int) {
            slot[keyPath: span] = value
            if fromLeading { slot[keyPath: start] = end - value }
        }
        set(max(1, min(limit, requested)))
        while !grid.canPlace(slot, in: widgets, ignoring: widget.id), slot[keyPath: span] > 1 {
            set(slot[keyPath: span] - 1)
        }
        return grid.canPlace(slot, in: widgets, ignoring: widget.id) ? slot : widget.slot
    }

    /// 从积木盒拖进画面：以指针为中心放中号；放不下就在两格内找位置，再不行放进指针所在的那个空格。
    static func landing(_ kind: WidgetKind, at point: CGPoint, engine: MagneticGridEngine, widgets: [BoardWidget]) -> GridSlot? {
        guard CGRect(origin: .zero, size: engine.canvas).contains(point) else { return nil }
        let grid = engine.grid
        let span = grid.span(for: .medium, kind: kind)
        let size = engine.frame(GridSlot(col: 0, row: 0, colSpan: span.columns, rowSpan: span.rows)).size
        var slot = engine.snap(origin: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2),
                               keeping: GridSlot(col: 0, row: 0, colSpan: span.columns, rowSpan: span.rows))
        slot.col = min(grid.columns - slot.colSpan, max(0, slot.col))
        slot.row = min(grid.rows - slot.rowSpan, max(0, slot.row))
        if let near = grid.nearest(slot, in: widgets) {
            let dx = near.col - slot.col, dy = near.row - slot.row
            if dx * dx + dy * dy <= 4 { return near }
        }
        for row in 0..<grid.rows {
            for col in 0..<grid.columns {
                let unit = GridSlot(col: col, row: row, colSpan: 1, rowSpan: 1)
                if engine.frame(unit).contains(point), grid.canPlace(unit, in: widgets) { return unit }
            }
        }
        return nil
    }

    enum Axis { case horizontal, vertical }
}
