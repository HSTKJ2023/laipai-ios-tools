import Foundation
import Combine

struct SavedDimension: Codable, Identifiable, Equatable {
    var id: UUID
    var tag: String
    var meters: Double
    var createdAt: Date

    init(id: UUID = UUID(), tag: String, meters: Double, createdAt: Date = Date()) {
        self.id = id
        self.tag = tag
        self.meters = meters
        self.createdAt = createdAt
    }

    var centimeters: Double { meters * 100 }
    var millimeters: Double { meters * 1000 }
    var inches: Double { meters / 0.0254 }
    var feet: Double { meters / 0.3048 }

    var summaryLine: String {
        String(
            format: "%@  %.1f cm / %.0f mm / %.3f m / %.2f in / %.3f ft",
            tag, centimeters, millimeters, meters, inches, feet
        )
    }
}

final class MeasurementStore: ObservableObject {
    @Published private(set) var records: [SavedDimension] = []

    private let key = "laipai.ruler.records"

    init() {
        load()
    }

    func add(tag: String, meters: Double) {
        let item = SavedDimension(tag: tag, meters: meters)
        records.insert(item, at: 0)
        persist()
    }

    func delete(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        persist()
    }

    func delete(_ item: SavedDimension) {
        records.removeAll { $0.id == item.id }
        persist()
    }

    func clear() {
        records.removeAll()
        persist()
    }

    var clipboardText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        var lines = ["莱派家私订造 · 量尺记录"]
        for item in records {
            lines.append("[\(formatter.string(from: item.createdAt))] \(item.summaryLine)")
        }
        return lines.joined(separator: "\n")
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([SavedDimension].self, from: data) else {
            records = []
            return
        }
        records = decoded
    }
}
