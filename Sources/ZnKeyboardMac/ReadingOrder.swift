import CoreGraphics

/// The order to read recognised lines in. Usually row by row, but text set in columns (a paper, a
/// newspaper, a web page) is read one column at a time. Tables, chats and forms stay row by row, and
/// so does anything that isn't clearly columns of running text.
enum ReadingOrder {
    /// Fewer lines than this say too little to tell a column from a few cells.
    private static let minColumnLines = 3

    /// Indices into [boxes] in reading order. Boxes are in points or pixels with y growing upward.
    static func order(_ boxes: [CGRect]) -> [Int] {
        let all = Array(boxes.indices)
        // A heading, picture caption or paragraph across the gap between columns splits the page into
        // bands: what is above it is read before it, whole columns at a time.
        let spanning = all.filter { spans(boxes[$0], boxes) }.sorted { boxes[$0].midY > boxes[$1].midY }
        var rest = all.filter { !spanning.contains($0) }
        var order: [Int] = [], foundColumns = false
        for limit in spanning.map({ boxes[$0].midY }) + [-.infinity] {
            let band = rest.filter { boxes[$0].midY > limit }
            rest.removeAll(where: band.contains)
            if let columns = columns(band, boxes) {
                foundColumns = true
                order += columns.flatMap { rows($0, boxes) }
            } else {
                order += rows(band, boxes)
            }
            if limit > -.infinity, let line = spanning.first(where: { boxes[$0].midY == limit && !order.contains($0) }) { order.append(line) }
        }
        return foundColumns ? order : rows(all, boxes)
    }

    /// Higher lines first, then left to right.
    private static func rows(_ indices: [Int], _ boxes: [CGRect]) -> [Int] {
        indices.sorted { a, b in
            sameRow(boxes[a], boxes[b]) ? boxes[a].minX < boxes[b].minX : boxes[a].midY > boxes[b].midY
        }
    }

    private static func sameRow(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.midY - b.midY) <= min(a.height, b.height) / 2
    }

    /// Whether [box] runs across the gap between two boxes that sit side by side elsewhere.
    private static func spans(_ box: CGRect, _ boxes: [CGRect]) -> Bool {
        boxes.contains { left in
            left.maxX < box.maxX && left.maxX > box.minX && boxes.contains { right in
                right.minX > left.maxX && right.minX > box.minX && right.minX < box.maxX && sameRow(left, right)
            }
        }
    }

    /// [indices] as columns from left to right, or nil unless every one of them is running text.
    private static func columns(_ indices: [Int], _ boxes: [CGRect]) -> [[Int]]? {
        guard indices.count >= minColumnLines * 2 else { return nil }
        let height = median(indices.map { boxes[$0].height })
        var columns: [[Int]] = [], right = -CGFloat.infinity
        for index in indices.sorted(by: { boxes[$0].minX < boxes[$1].minX }) {
            if boxes[index].minX > right + height * 0.7 { columns.append([index]) } else { columns[columns.count - 1].append(index) }
            right = max(right, boxes[index].maxX)
        }
        guard columns.count > 1, columns.allSatisfy({ isRunningText($0.map { boxes[$0] }, height) }) else { return nil }
        // Side by side, not one after the other as the two sides of a chat are.
        let smallest = columns.min { $0.count < $1.count } ?? []
        let others = indices.filter { !smallest.contains($0) }
        let low = others.map { boxes[$0].minY }.min() ?? 0, high = others.map { boxes[$0].maxY }.max() ?? 0
        guard smallest.filter({ boxes[$0].midY > low && boxes[$0].midY < high }).count * 2 >= smallest.count else { return nil }
        return columns.allSatisfy { isUnbroken($0, others: indices, boxes) } ? columns : nil
    }

    /// Lines long enough for sentences, mostly filling their column and set close together, unlike the
    /// short, uneven and widely spaced cells of a table.
    private static func isRunningText(_ lines: [CGRect], _ height: CGFloat) -> Bool {
        guard lines.count >= minColumnLines else { return false }
        let width = (lines.map(\.maxX).max() ?? 0) - (lines.map(\.minX).min() ?? 0)
        let full = lines.filter { $0.width >= width * 0.7 }.count
        guard width >= height * 7, full * 2 > lines.count else { return false }
        let middles = lines.map(\.midY).sorted()
        return median(zip(middles.dropFirst(), middles).map { $0 - $1 }) <= height * 2
    }

    /// Whether a column's lines mostly follow each other without the other side cutting in: chat
    /// bubbles leave a gap where the other person speaks.
    private static func isUnbroken(_ column: [Int], others: [Int], _ boxes: [CGRect]) -> Bool {
        let own = column.map { boxes[$0] }.sorted { $0.midY > $1.midY }
        let gaps = zip(own, own.dropFirst()).filter { upper, lower in
            others.contains { !column.contains($0) && boxes[$0].midY < lower.midY + (upper.midY - lower.midY) * 0.75
                && boxes[$0].midY > lower.midY + (upper.midY - lower.midY) * 0.25 && upper.midY - lower.midY > upper.height * 2.5 }
        }
        return gaps.count * 4 <= own.count
    }

    private static func median(_ values: [CGFloat]) -> CGFloat {
        values.isEmpty ? 0 : values.sorted()[values.count / 2]
    }
}
