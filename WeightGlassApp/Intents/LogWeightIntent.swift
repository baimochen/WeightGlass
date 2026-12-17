import AppIntents
import Foundation
import SwiftData
import WeightCore

/// Siri 与快捷指令：支持语音/自动化记一笔体重与体脂
struct LogWeightIntent: AppIntent {
    static let title: LocalizedStringResource = "记录体重"
    static let description = IntentDescription("向轻玻璃记录当前体重与可选体脂率。")

    @Parameter(title: "数值")
    var value: Double

    @Parameter(title: "使用市斤（500g）", default: false)
    var useJin: Bool

    @Parameter(title: "体脂率（%）")
    var bodyFatPercent: Double?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let unit: WeightUnit = useJin ? .jin : .kilograms
        let weightKg = unit.toKilograms(value)

        let schema = Schema([StoredBodyEntry.self, StoredGoalPlan.self])
        let container = try ModelContainer(for: schema)
        let context = ModelContext(container)

        let domain = BodyEntry(
            recordedAt: Date(),
            weightKg: weightKg,
            bodyFatPercent: bodyFatPercent,
            tags: [.morningFasting]
        )
        context.insert(StoredBodyEntry(from: domain))
        try context.save()

        return .result(dialog: "已记录体重 \(unit.format(weightKg))")
    }
}

struct WeightGlassShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWeightIntent(),
            phrases: [
                "用\(.applicationName)记录体重",
                "在\(.applicationName)记一笔体重"
            ],
            shortTitle: "记录体重",
            systemImageName: "scalemass"
        )
    }
}
