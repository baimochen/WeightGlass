import Foundation

/// CSV 导出工具，用于备份体重、体脂率与围度记录
public enum CSVExporter {
    public static func export(entries: [BodyEntry], unit: WeightUnit = .kilograms) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        var lines: [String] = [
            "recorded_at,weight_\(unit == .jin ? "jin" : unit.symbol),weight_kg,body_fat_percent,waist_cm,hip_cm,chest_cm,arm_cm,thigh_cm,tags,note"
        ]

        let sorted = entries.sorted { $0.recordedAt > $1.recordedAt }
        for entry in sorted {
            let timestamp = formatter.string(from: entry.recordedAt)
            let displayWeight = String(format: "%.2f", unit.fromKilograms(entry.weightKg))
            let weightKg = String(format: "%.2f", entry.weightKg)
            let bodyFat = entry.bodyFatPercent.map { String(format: "%.1f", $0) } ?? ""
            let waist = entry.measurements?.waistCm.map { String(format: "%.1f", $0) } ?? ""
            let hip = entry.measurements?.hipCm.map { String(format: "%.1f", $0) } ?? ""
            let chest = entry.measurements?.chestCm.map { String(format: "%.1f", $0) } ?? ""
            let arm = entry.measurements?.armCm.map { String(format: "%.1f", $0) } ?? ""
            let thigh = entry.measurements?.thighCm.map { String(format: "%.1f", $0) } ?? ""
            let tags = escapeCSV(entry.tags.map(\.localizedTitle).joined(separator: "|"))
            let note = escapeCSV(entry.note)

            lines.append("\(timestamp),\(displayWeight),\(weightKg),\(bodyFat),\(waist),\(hip),\(chest),\(arm),\(thigh),\(tags),\(note)")
        }

        return lines.joined(separator: "\n")
    }

    private static func escapeCSV(_ raw: String) -> String {
        guard raw.contains(",") || raw.contains("\"") || raw.contains("\n") else {
            return raw
        }
        let escaped = raw.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
